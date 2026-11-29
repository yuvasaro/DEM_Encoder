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
SAMPLE_MARGIN_NS = 0.5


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


def read_nutascii(path):
    """-> (names, [[v0, v1, ...] per point]) with names[0] the sweep variable."""
    text = open(path, errors="replace").read()
    head, _, body = text.partition("Values:")
    if not body:
        sys.exit(f"{path}: no 'Values:' section -- not a Nutmeg-ASCII raw file")

    nvars = int(re.search(r'No\.\s*Variables:\s*(\d+)', head).group(1))
    npts = int(re.search(r'No\.\s*Points:\s*(\d+)', head).group(1))
    if "complex" in re.search(r'Flags:\s*(.*)', head).group(1):
        sys.exit(f"{path}: complex data -- this is not a transient result")

    vhead = head.partition("Variables:")[2]
    names = []
    for line in vhead.splitlines():
        m = re.match(r'\s*(\d+)\s+(\S+)', line)
        if m and int(m.group(1)) == len(names):
            names.append(norm(m.group(2)))
    if len(names) != nvars:
        sys.exit(f"{path}: found {len(names)} variable names, header says {nvars}")

    toks = body.split()
    points, i = [], 0
    while i < len(toks) and len(points) < npts:
        i += 1                               # point index
        row = toks[i:i + nvars]
        if len(row) < nvars:
            break
        try:
            points.append([float(v) for v in row])
        except ValueError:
            sys.exit(f"{path}: unparsable value near token {i}: {row}")
        i += nvars
    if not points:
        sys.exit(f"{path}: no data points parsed")
    return names, points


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
def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("raw", help="raw file, or the -raw directory")
    ap.add_argument("--vectors", required=True,
                    help="the slice file run_spectre.sh wrote")
    ap.add_argument("--vdd", type=float, default=0.8)
    ap.add_argument("--cycles-per-vector", type=int, default=2, choices=(1, 2))
    ap.add_argument("--out", default="outputs/dwa_encoder_spectre_outputs.txt")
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
    reset_drop = RESET_NEGEDGES * CLK_PERIOD_NS
    t_end = points[-1][0] * 1e9

    os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
    errors, checked = 0, 0
    with open(a.out, "w") as f:
        f.write("# cycle input_level therm_in therm_out\n")
        for k, lvl in enumerate(levels):
            vec_start = reset_drop + CLK_PERIOD_NS * (1 + k * cpv)
            t_ns = vec_start + CLK_PERIOD_NS - SAMPLE_MARGIN_NS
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
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
