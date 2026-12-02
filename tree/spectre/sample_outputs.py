#!/usr/bin/env python3
"""Sample therm_out from a Spectre transient result and check it.

Reads the Nutmeg-ASCII raw file Spectre writes with `-format nutascii`, samples
therm_out once per input sample at the same instant gate_tb.sv does, compares
against the tree-encoder reference model, and writes the result in gate_tb's
own output format so the two files can be diffed directly:

    # cycle input_level bin_in therm_out

SAMPLING INSTANT
  gate_tb applies bin_in on a falling edge and reads therm_out one clock period
  later, after the intervening rising edge has updated the sequencing flops.
  This samples SAMPLE_MARGIN_NS earlier than that edge, which is the same logic
  state with a little settling margin.

  ./sample_outputs.py ./psf --vectors outputs/slice.txt --out out.txt

HOW THIS CHECK DIFFERS FROM gate_tb's
  ../gate_sim/gate_tb.sv only checks that popcount(therm_out) equals the input
  level -- it does not care WHICH unit elements are selected, which is the
  interesting half of a DEM encoder. This script runs the full switching-block
  model and compares all eight bits, so a block whose sequencing flop is stuck
  or mis-wired is caught here even though the ones-count still comes out right.
"""
import argparse
import glob
import os
import re
import sys

WIDTH = 8                 # therm_out bits
BIN_WIDTH = 4             # bin_in bits
MAX_LEVEL = 8
CLK_PERIOD_NS = 10.0
RESET_NEGEDGES = 3        # gate_tb: repeat (3) @(negedge clk); reset = 0
IDLE_NEGEDGES = 2         # gate_tb: repeat (2) @(negedge clk) before vector 0
# Sampling margin as a FRACTION of the clock period, not an absolute time:
# at the 10 ns stimulus clock this is the 0.5 ns it has always been, and it
# stays sane when --clk-period-ns moves to the 1 ns the design is constrained
# at. gate_tb.sv derives its SAMPLE_MARGIN the same way.
SAMPLE_MARGIN_FRAC = 0.05
SAMPLE_MARGIN_NS = CLK_PERIOD_NS * SAMPLE_MARGIN_FRAC

# vector k is applied at this instant
PRE_NS = (RESET_NEGEDGES + IDLE_NEGEDGES) * CLK_PERIOD_NS   # at the default clock


def vec_start_ns(k, cpv, clk=CLK_PERIOD_NS):
    # The lead-in is counted in clock edges, not nanoseconds, so it has to
    # follow clk too -- PRE_NS above is only its value at the default clock.
    return (RESET_NEGEDGES + IDLE_NEGEDGES) * clk + clk * (1 + k * cpv)


# --------------------------------------------------------------------------
# reference model
#
# Mirrors tree/syn/verilog/{tree_encoder,switching_block,sequencing_logic}.v.
# Seven switching blocks in three layers, each holding one sequencing flop:
#
#     bin_in[3:0] -> s3_1 -+-> s2_2 -+-> s1_4 -> therm_out[7:6]
#                          |         +-> s1_3 -> therm_out[5:4]
#                          +-> s2_1 -+-> s1_2 -> therm_out[3:2]
#                                    +-> s1_1 -> therm_out[1:0]
#
# A block with k+1 input bits emits k bits on each of two outputs. Its two low
# input bits decide whether the count is odd; the sequencing flop toggles on
# every odd count and steers the odd element to the top half one sample and the
# bottom half the next, which is where the element rotation comes from.
#
# All seven flops update on the same posedge, from odds computed BEFORE that
# edge, so the model computes every odd first and only then updates the state.
# Getting that order wrong gives a model that still passes a popcount check.
# --------------------------------------------------------------------------
BLOCKS = ("s3_1", "s2_2", "s2_1", "s1_4", "s1_3", "s1_2", "s1_1")


def level_to_bin_in(level):
    """gate_tb.sv level_to_bin_in(). LSB first: [a0, a1, a2, a3].

    Extra-LSB encoding, so the represented count is a0 + a1 + 2*a2 + 4*a3.
    Level 8 is 1111 (= 1+1+2+4); every lower level is {bin[2:0], 1'b0}, which
    puts 0 on a0 and the ordinary binary code on a1..a3.
    """
    if level >= WIDTH:
        return [1, 1, 1, 1]
    return [0, level & 1, (level >> 1) & 1, (level >> 2) & 1]


def sw_block(xin, q):
    """switching_block: (xin LSB-first, flop state) -> (top, bot, odd).

    xin is k+1 bits; top and bot are k bits each.
    """
    odd = xin[1] ^ xin[0]
    qb = 1 - q
    both = xin[1] & xin[0]
    lsb_top = both | (xin[1] & q) | (xin[0] & q)
    lsb_bot = both | (xin[1] & qb) | (xin[0] & qb)
    if len(xin) == 2:                      # k == 1
        return [lsb_top], [lsb_bot], odd
    return [lsb_top] + xin[2:], [lsb_bot] + xin[2:], odd


def tree_comb(bin_in, state):
    """Combinational output and per-block odd for one input and one state.

    -> (therm_out LSB-first, {block: odd})
    """
    odds, leaf = {}, {}
    t3, b3, odds["s3_1"] = sw_block(bin_in, state["s3_1"])
    t22, b22, odds["s2_2"] = sw_block(t3, state["s2_2"])
    t21, b21, odds["s2_1"] = sw_block(b3, state["s2_1"])
    for name, xin in (("s1_4", t22), ("s1_3", b22),
                      ("s1_2", t21), ("s1_1", b21)):
        top, bot, odds[name] = sw_block(xin, state[name])
        leaf[name] = (top[0], bot[0])
    # tree_encoder.v: therm_out[0] = s1_1_bot, [1] = s1_1_top, and so on up
    out = []
    for name in ("s1_1", "s1_2", "s1_3", "s1_4"):
        top, bot = leaf[name]
        out += [bot, top]
    return out, odds


def zero_state():
    return {b: 0 for b in BLOCKS}


def reference_trace(levels, cycles_per_vector):
    """-> [(therm_out, state_before_sample, state_after_sample)] per level.

    state_before is the state the sample's own posedge started from;
    state_after is the state left behind once the sample's clock period(s) are
    done. The two differ by the whole sample, which is what the energy
    diagnostics in measure_power.py compare against.
    """
    state = zero_state()
    trace = []
    for lvl in levels:
        bi = level_to_bin_in(lvl)
        before = dict(state)
        # the rising edge inside the sample, which lands before the sampling
        # instant
        _, odds = tree_comb(bi, state)
        state = {b: state[b] ^ odds[b] for b in BLOCKS}
        out, odds2 = tree_comb(bi, state)
        # at two clock periods per sample a second rising edge follows the
        # sampling instant and sees the same bin_in
        if cycles_per_vector == 2:
            state = {b: state[b] ^ odds2[b] for b in BLOCKS}
        trace.append((out, before, dict(state)))
    return trace


def reference(levels, cycles_per_vector):
    """Expected therm_out at each sampling instant."""
    return [t[0] for t in reference_trace(levels, cycles_per_vector)]


# --------------------------------------------------------------------------
# Nutmeg-ASCII reader
# --------------------------------------------------------------------------
def find_raw(path):
    if os.path.isfile(path):
        return path
    if not os.path.isdir(path):
        sys.exit(f"no such file or directory: {path}")
    cands = [p for p in glob.glob(os.path.join(path, "*"))
             if os.path.isfile(p) and os.path.getsize(p) > 0]
    for p in sorted(cands, key=os.path.getsize, reverse=True):
        with open(p, errors="replace") as fh:
            if "Plotname" in fh.read(4096):
                return p
    sys.exit(f"{path}: no Nutmeg-ASCII raw file found. Was spectre run with "
             f"-format nutascii -raw {path} ?")


def norm(name):
    """'V(therm_out<0>)' / 'therm_out[0]' -> 'therm_out<0>'."""
    n = name.strip()
    m = re.fullmatch(r'[VvIi]\s*\((.*)\)', n)
    if m:
        n = m.group(1).strip()
    return n.replace("[", "<").replace("]", ">")


def _plots(text):
    """Split a Nutmeg-ASCII file into its plots. Spectre writes more than one:
    the operating point is a 1-point plot alongside the transient."""
    marks = [m.start() for m in re.finditer(r'^\s*Plotname:', text, re.M)]
    if not marks:
        return [text]
    marks.append(len(text))
    return [text[marks[i]:marks[i + 1]] for i in range(len(marks) - 1)]


def _header_int(head, key, default=None):
    m = re.search(r'No\.\s*%s:\s*(\d+)' % key, head, re.I)
    if m:
        return int(m.group(1))
    if default is None:
        return None
    return default


def _variable_names(vhead, nvars):
    """Read the Variables block.

    Layouts differ between writers and versions: the index may start at 0 or
    at 1, or be absent; separators may be tabs or spaces; and the block may
    carry blank lines. Take the name positionally rather than trusting the
    index, which is what made an earlier version of this read nothing at all.
    """
    names = []
    for line in vhead.splitlines():
        toks = line.split()
        if not toks:
            continue
        if toks[0].lstrip("-").isdigit() and len(toks) >= 2:
            names.append(norm(toks[1]))       # "0  time  time"
        else:
            names.append(norm(toks[0]))       # "time  time"
        if nvars and len(names) >= nvars:
            break
    return names


def _dump(path, text):
    print(f"\n--- first 40 lines of {path} ---", file=sys.stderr)
    for line in text.splitlines()[:40]:
        print(f"  {line}", file=sys.stderr)
    print("--- end ---\n", file=sys.stderr)


def read_nutascii(path):
    """-> (names, [[v0, v1, ...] per point]) with names[0] the sweep variable.

    Returns the plot with the most points, which is the transient; the
    operating-point plot in the same file has one.
    """
    text = open(path, errors="replace").read()
    best = None

    for chunk in _plots(text):
        head, sep, body = chunk.partition("Values:")
        if not sep:
            continue
        flags = re.search(r'Flags:\s*(.*)', head)
        if flags and "complex" in flags.group(1).lower():
            continue

        nvars = _header_int(head, "Variables")
        npts = _header_int(head, "Points")
        # Anchor on a line STARTING with "Variables:", which keeps it clear of
        # the "No. Variables: 20" count line a few lines above. Do not also
        # require end-of-line: Spectre puts the first variable on the same
        # line, as "Variables:\t0\ttime\ts".
        m = re.search(r'^[ \t]*Variables:[ \t]*', head, re.M)
        if not m:
            continue
        names = _variable_names(head[m.end():], nvars)
        if nvars and len(names) != nvars:
            print(f"warning: plot declares {nvars} variables, "
                  f"{len(names)} names read", file=sys.stderr)
        if not names:
            continue

        toks = body.split()
        points, i = [], 0
        n = len(names)
        while i < len(toks) and (npts is None or len(points) < npts):
            # A leading point index is usual but not universal.
            row = toks[i:i + n + 1]
            if len(row) >= n + 1 and re.fullmatch(r'\d+', row[0]):
                row = row[1:]
                i += n + 1
            else:
                row = toks[i:i + n]
                i += n
            if len(row) < n:
                break
            try:
                points.append([float(v) for v in row])
            except ValueError:
                break
        if points and (best is None or len(points) > len(best[1])):
            best = (names, points)

    if best is None:
        _dump(path, text)
        sys.exit(f"{path}: could not read any plot. The header above shows what "
                 f"the file actually looks like.")
    return best


# The testbench names the outputs tout7..tout0 because Spectre's native
# language rejects < and > in an identifier. Older raw files, and anything
# produced from a SPICE-mode netlist, may use the bus spelling instead.
OUT_NAMES = ("tout{i}", "therm_out<{i}>")
IN_NAMES = ("bin{i}", "bin_in<{i}>")


def sampler(names, points, bit, patterns=OUT_NAMES, what="output"):
    """Return f(t_seconds) -> value, by zero-order hold on the sweep variable."""
    col = None
    for pattern in patterns:
        node = pattern.format(i=bit)
        if node in names:
            col = names.index(node)
            break
    if col is None:
        tried = " or ".join(repr(p.format(i=bit)) for p in patterns)
        sys.exit(f"{what} bit {bit} not saved (looked for {tried}). "
                 f"Saved nodes: {', '.join(names)}")
    times = [p[0] for p in points]
    vals = [p[col] for p in points]

    def at(t):
        lo, hi = 0, len(times) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if times[mid] <= t:
                lo = mid
            else:
                hi = mid - 1
        return vals[lo]
    return at


# --------------------------------------------------------------------------
def activity(names, points, vdd):
    """min / max / transition count for every saved node.

    When therm_out comes out flat this is the first thing to look at: if the
    inputs toggle and the outputs do not, the fault is inside the DUT; if the
    inputs are flat too, the stimulus is not reaching it.
    """
    mid = vdd / 2.0
    rows = []
    for col, name in enumerate(names):
        if col == 0:
            continue
        lo = hi = points[0][col]
        prev = points[0][col] > mid
        edges = 0
        for pt in points:
            v = pt[col]
            if v < lo:
                lo = v
            if v > hi:
                hi = v
            cur = v > mid
            if cur != prev:
                edges += 1
                prev = cur
        rows.append((name, lo, hi, edges))

    print()
    print("  node          min        max     transitions")
    for name, lo, hi, edges in rows:
        flag = "   <-- never switches" if edges == 0 else ""
        print(f"  {name:10s} {lo:9.4f}  {hi:9.4f}  {edges:8d}{flag}")

    ins = [r for r in rows if r[0].startswith("bin")]
    outs = [r for r in rows if r[0].startswith("tout")]
    if ins and outs:
        print()
        if not any(r[3] for r in ins):
            print("  The inputs never switch. The stimulus is not reaching the DUT:")
            print("  check that stimulus.scs drives the same node names the XDUT")
            print("  line connects, and that it is actually included.")
        elif not any(r[3] for r in outs):
            print("  The inputs switch but the outputs do not. The stimulus is")
            print("  fine and the fault is inside the DUT. The usual cause is")
            print("  cell pin order: Quantus writes each instance's pins in LEF")
            print("  order, which need not match the .subckt port order in the")
            print("  library netlist. Run:")
            print("    ./py check_port_order.py <dspf> <library.lvs>")


def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("raw", help="raw file, or the -raw directory")
    ap.add_argument("--vectors", required=True,
                    help="the slice file run_spectre.sh wrote")
    ap.add_argument("--vdd", type=float, default=0.8)
    ap.add_argument("--cycles-per-vector", type=int, default=1, choices=(1, 2))
    ap.add_argument("--clk-period-ns", type=float, default=CLK_PERIOD_NS,
                    metavar="NS",
                    help="clock period the stimulus used; must match what "
                         "gen_stimulus.py was given (default "
                         f"{CLK_PERIOD_NS:g}). The sampling instant and the "
                         "margin both follow it.")
    ap.add_argument("--out", default="outputs/tree_encoder_spectre_outputs.txt")
    ap.add_argument("--report", action="store_true",
                    help="print the per-node activity summary even when the "
                         "comparison passes")
    a = ap.parse_args()

    levels = [int(l.split("#", 1)[0]) for l in open(a.vectors)
              if l.split("#", 1)[0].strip()]
    raw = find_raw(a.raw)
    names, points = read_nutascii(raw)
    print(f"raw file : {raw}  ({len(points)} points, {len(names)} variables)")

    mid = a.vdd / 2.0
    samp = [sampler(names, points, i) for i in range(WIDTH)]
    expected = reference(levels, a.cycles_per_vector)

    cpv = a.cycles_per_vector
    clk = a.clk_period_ns
    t_end = points[-1][0] * 1e9

    os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
    errors, checked, count_errors = 0, 0, 0
    with open(a.out, "w") as f:
        f.write("# cycle input_level bin_in therm_out\n")
        for k, lvl in enumerate(levels):
            t_ns = vec_start_ns(k, cpv, clk) + clk - clk * SAMPLE_MARGIN_FRAC
            if t_ns > t_end:
                print(f"note: transient ended at {t_end:g} ns; "
                      f"samples {k}.. not covered", file=sys.stderr)
                break
            got = [1 if samp[i](t_ns * 1e-9) > mid else 0 for i in range(WIDTH)]
            bi = level_to_bin_in(lvl)
            # gate_tb prints %04b / %08b, so MSB first
            f.write("%d %d %s %s\n" % (
                k, lvl,
                "".join(str(b) for b in reversed(bi)),
                "".join(str(b) for b in reversed(got))))
            checked += 1
            if sum(got) != lvl:
                count_errors += 1
            if got != expected[k]:
                errors += 1
                if errors <= 10:
                    print("MISMATCH cycle=%d t=%.1fns input=%d expected=%s got=%s"
                          % (k, t_ns, lvl,
                             "".join(str(b) for b in reversed(expected[k])),
                             "".join(str(b) for b in reversed(got))))

    print(f"sampled  : {checked} cycles -> {a.out}")
    print(f"mismatches vs reference model: {errors}")
    print(f"wrong ones-count (the DAC-level check gate_tb makes): {count_errors}")
    if errors and not count_errors:
        print("  Every sample has the right NUMBER of elements on, so the")
        print("  encoder is still a valid thermometer -- what differs is WHICH")
        print("  elements. Suspect a sequencing flop or a layer's top/bot")
        print("  wiring rather than the stimulus.")
    if errors or a.report:
        activity(names, points, a.vdd)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
