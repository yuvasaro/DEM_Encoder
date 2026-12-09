#!/usr/bin/env python3
"""Measure rotator_hs / splitter_hs delay, levels and energy from raw data.

    ./py measure_block.py psf/rotator_hs.raw [--vdd 0.8] [--bits 8]

Reports, per load point, the WORST of the eight output bits. All eight paths
are three cells deep by construction, so a spread between them means a wiring
error, not a real effect -- the bit index of the worst path is printed so you
can go and look.

Reuses crossings/delays/energy from measure_tg.py so the two benches are
measured by identical code.
"""
import argparse
import os
import sys

_HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, _HERE)
sys.path.insert(0, os.path.join(_HERE, "..", "..", "dwa", "spectre"))
from sample_outputs import read_nutascii, norm                 # noqa: E402
from measure_tg import crossings, delays, energy, column       # noqa: E402

LOADS = [1, 2, 4, 8, 16]


def worst(names, pts, t, tag, bits, level, max_delay, src):
    """(tpLH, tpHL, bit_of_worst) over every output bit of one copy."""
    vin = column(names, pts, src)
    if vin is None:
        return None
    best = []
    for i in range(bits):
        vo = column(names, pts, f"{tag}_o{i}")
        if vo is None:
            continue
        lh, hl = delays(t, vin, vo, level, max_delay)
        best.append((lh, hl, i))
    if not best:
        return None
    lh = max(best, key=lambda r: (r[0] if r[0] == r[0] else -1))
    hl = max(best, key=lambda r: (r[1] if r[1] == r[1] else -1))
    return lh[0], hl[1], lh[2], hl[2]


def levels(names, pts, tag):
    v = column(names, pts, f"{tag}_o0")
    return (max(v), min(v)) if v else (float("nan"), float("nan"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("raw")
    ap.add_argument("--vdd", type=float, default=0.8)
    ap.add_argument("--bits", type=int, default=8)
    ap.add_argument("--max-delay", type=float, default=1000e-12)
    a = ap.parse_args()

    names, pts = read_nutascii(a.raw)
    t = column(names, pts, "time")
    if t is None:
        sys.exit("no time vector in the raw file")
    lvl = a.vdd / 2.0
    md, bits = a.max_delay, a.bits

    # ---- rail check -------------------------------------------------------
    print(f"{'copy':<16} {'Vhigh':>9} {'Vlow':>9}")
    print("-" * 36)
    for tag, label in (("tg2", "TG 4 fF"), ("rf2", "MUX2_2 4 fF"),
                       ("tgb", "TG 4 fF, S=0")):
        hi, lo = levels(names, pts, tag)
        print(f"{label:<16} {hi:9.4f} {lo:9.4f}")
    print(f"\nFull rail is {a.vdd:.3f} / 0.000. A pass gate short of the rail")
    print("by a threshold would be an NMOS-only gate -- the failure the")
    print("complementary cell exists to avoid.\n")

    # ---- delay vs load ----------------------------------------------------
    hdr = (f"{'load':>6} {'TG tpLH':>9} {'TG tpHL':>9} "
           f"{'MUX tpLH':>9} {'MUX tpHL':>9} {'TG/MUX':>8}")
    print(hdr)
    print("-" * len(hdr))
    rows = []
    for k, ld in enumerate(LOADS):
        g = worst(names, pts, t, f"tg{k}", bits, lvl, md, "din")
        r = worst(names, pts, t, f"rf{k}", bits, lvl, md, "din")
        if not g or not r:
            continue
        gw, rw = max(g[0], g[1]), max(r[0], r[1])
        ratio = gw / rw if rw else float("nan")
        rows.append((ld, g, r, ratio))
        print(f"{ld:4d}fF {g[0]*1e12:8.2f}p {g[1]*1e12:8.2f}p "
              f"{r[0]*1e12:8.2f}p {r[1]*1e12:8.2f}p {ratio:8.3f}")
    print("\nWorst of the eight output bits, driver input to block output.")
    print("TG/MUX below 1.0 means the transmission-gate block is faster.")
    if rows:
        bits_lh = {g[2] for _l, g, _r, _x in rows}
        bits_hl = {g[3] for _l, g, _r, _x in rows}
        print(f"Worst TG bit: {sorted(bits_lh)} rising, "
              f"{sorted(bits_hl)} falling.")
        print("All eight paths are three cells deep, so a bit that is")
        print("consistently slower points at a wiring error, not a real effect.")

    # ---- leg symmetry -----------------------------------------------------
    g4 = worst(names, pts, t, "tg2", bits, lvl, md, "din")
    gb = worst(names, pts, t, "tgb", bits, lvl, md, "din")
    if g4 and gb:
        print(f"\nLeg symmetry at 4 fF   S=1: {g4[0]*1e12:6.2f} / "
              f"{g4[1]*1e12:6.2f} ps")
        print(f"                       S=0: {gb[0]*1e12:6.2f} / "
              f"{gb[1]*1e12:6.2f} ps")
        d = max(abs(g4[0] - gb[0]), abs(g4[1] - gb[1]))
        ref = max(g4[0], g4[1])
        print(f"                       spread {d/ref*100:.1f}% "
              f"({'OK' if d / ref < 0.10 else 'CHECK THE CELL'})")

    # ---- energy -----------------------------------------------------------
    t0 = 1e-9
    out = []
    for label, cur, tag in (("TG block", "Vdda:p", "tge"),
                            ("MUX2_2 block", "Vddb:p", "rfe")):
        ci = column(names, pts, cur)
        vo = column(names, pts, f"{tag}_o0")
        if ci is None or vo is None:
            continue
        n = len([c for c in crossings(t, vo, lvl) if c[0] >= t0])
        e = energy(t, ci, a.vdd, t0)
        out.append((label, e, n, e / n if n else float("nan")))
    if out:
        print(f"\n{'block at 4 fF':<16} {'total E':>12} {'edges':>6} "
              f"{'E/edge':>10}")
        print("-" * 48)
        for label, e, n, per in out:
            print(f"{label:<16} {e*1e15:9.2f} fJ {n:6d} {per*1e15:7.2f} fJ")
        if len(out) == 2 and out[1][3]:
            print(f"\nTG block uses {out[1][3]/out[0][3]:.2f}x less energy "
                  f"per edge.")
        print("Identical drivers and identical loads in both branches, so")
        print("those are a common term and the difference is the cells.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
