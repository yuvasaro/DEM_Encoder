#!/usr/bin/env python3
"""Sample therm_out from a Spectre transient result and check it.

Reads the Nutmeg-ASCII raw file Spectre writes with `-format nutascii`, samples
therm_out once per input sample at the same instant gate_tb.sv does, compares
against the DWA reference model, and writes the result in gate_tb's own output
format so the two files can be diffed directly:

    # cycle input_level therm_in therm_out

SAMPLING INSTANT
  gate_tb applies therm_in on a falling edge and reads therm_out on the next
  falling edge, one clock period later, after the intervening rising edge has
  updated the shift register. This samples 0.5 ns earlier than that falling
  edge, which is the same logic state with a little settling margin.

  ./sample_outputs.py ./psf --vectors outputs/slice.txt --out out.txt
"""
import argparse
import glob
import os
import re
import sys

WIDTH = 8
CLK_PERIOD_NS = 10.0
RESET_NEGEDGES = 3
# Sampling margin as a FRACTION of the clock period, not an absolute time:
# at the 10 ns stimulus clock this is the 0.5 ns it has always been, and it
# stays sane when --clk-period-ns moves to the 1 ns the design is constrained
# at. gate_tb.sv derives its SAMPLE_MARGIN the same way.
SAMPLE_MARGIN_FRAC = 0.05
SAMPLE_MARGIN_NS = CLK_PERIOD_NS * SAMPLE_MARGIN_FRAC


# --------------------------------------------------------------------------
# reference model -- mirrors gate_tb.sv's ref_shift / rotate_left exactly
# --------------------------------------------------------------------------
def level_to_therm(level):
    return [1 if level > i else 0 for i in range(WIDTH)]


def rotate_left(bits, shift):
    """bits[0] is LSB. gate_tb's rotate_left({value[6:0], value[7]}) for 1."""
    s = shift % WIDTH
    return bits[-s:] + bits[:-s] if s else list(bits)


def reference(levels, cycles_per_vector):
    """Expected therm_out at each sampling instant."""
    out, shift = [], 0
    for lvl in levels:
        tin = level_to_therm(lvl)
        inc = sum(tin) % WIDTH
        # rising edge at vec_start + 5 ns, before the sampling instant
        if inc:
            shift = (shift + inc) % WIDTH
        out.append(rotate_left(tin, shift))
        # with 2 clock periods per sample a second rising edge follows the
        # sampling instant and sees the same therm_in
        if cycles_per_vector == 2 and inc:
            shift = (shift + inc) % WIDTH
    return out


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


def sampler(names, points, bit):
    """Return f(t_seconds) -> value, by zero-order hold on the sweep variable."""
    col = None
    for pattern in OUT_NAMES:
        node = pattern.format(i=bit)
        if node in names:
            col = names.index(node)
            break
    if col is None:
        tried = " or ".join(repr(p.format(i=bit)) for p in OUT_NAMES)
        sys.exit(f"output bit {bit} not saved (looked for {tried}). "
                 f"Saved nodes: {', '.join(names)}")
    times = [p[0] for p in points]
    vals = [p[col] for p in points]

    def at(t):
        # points are monotonic in time; linear scan is fine at these sizes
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

    ins = [r for r in rows if r[0].startswith("tin")]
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
    ap.add_argument("--out", default="outputs/dwa_encoder_spectre_outputs.txt")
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
    margin = clk * SAMPLE_MARGIN_FRAC
    reset_drop = RESET_NEGEDGES * clk
    t_end = points[-1][0] * 1e9

    os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
    errors, checked = 0, 0
    with open(a.out, "w") as f:
        f.write("# cycle input_level therm_in therm_out\n")
        for k, lvl in enumerate(levels):
            vec_start = reset_drop + clk * (1 + k * cpv)
            t_ns = vec_start + clk - margin
            if t_ns > t_end:
                print(f"note: transient ended at {t_end:g} ns; "
                      f"samples {k}.. not covered", file=sys.stderr)
                break
            got = [1 if samp[i](t_ns * 1e-9) > mid else 0 for i in range(WIDTH)]
            tin = level_to_therm(lvl)
            # gate_tb prints %08b, so MSB first
            f.write("%d %d %s %s\n" % (
                k, lvl,
                "".join(str(b) for b in reversed(tin)),
                "".join(str(b) for b in reversed(got))))
            checked += 1
            if got != expected[k]:
                errors += 1
                if errors <= 10:
                    print("MISMATCH cycle=%d t=%.1fns input=%d expected=%s got=%s"
                          % (k, t_ns, lvl,
                             "".join(str(b) for b in reversed(expected[k])),
                             "".join(str(b) for b in reversed(got))))

    print(f"sampled  : {checked} cycles -> {a.out}")
    print(f"mismatches vs reference model: {errors}")
    if errors or a.report:
        activity(names, points, a.vdd)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
