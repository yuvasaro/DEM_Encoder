#!/usr/bin/env python3
"""Measure TG delays and output levels from tmux2_tb.scs raw data.

    python3 measure_tg.py psf/tmux2.raw [--vdd 0.8]

Reports, per measurement point:
  * the settled HIGH and LOW level on the output -- the full-rail check. A
    complementary TG should reach both rails. An NMOS-only pass gate would
    stop a threshold short of VDD, which is the failure this catches.
  * 50% rise and fall delay from the cell's own input to its output (the
    incremental cost of the pass gate), and from the driver input (total).

Reuses the nutascii reader from dwa/spectre/sample_outputs.py.
"""

import argparse
import os
import sys

_HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(_HERE, "..", "..", "dwa", "spectre"))
from sample_outputs import read_nutascii, norm          # noqa: E402


# (label, driver input, cell input, cell output, load)
POINTS = [
    ("A-path  1 fF", "din", "a0", "q0", "1 fF"),
    ("A-path  2 fF", "din", "a1", "q1", "2 fF"),
    ("A-path  4 fF", "din", "a2", "q2", "4 fF"),
    ("A-path  8 fF", "din", "a3", "q3", "8 fF"),
    ("A-path 16 fF", "din", "a4", "q4", "16 fF"),
    ("B-path  4 fF", "din", "ab", "qb", "4 fF"),
    ("MUXI2_V2_2 ref", "din", "ar", "qr", "4 fF"),
    ("MUX2_2 static", "din", "as", "qs", "4 fF"),
    ("3-TG chain", "din", "ac", "c3", "4 fF"),
    ("3x MUXI2_V2_2", "din", "arc", "r3", "4 fF"),
    ("3x MUX2_2", "din", "asc", "s3", "4 fF"),
]


def column(names, points, want):
    want = want.lower()
    for i, nm in enumerate(names):
        if norm(nm).lower() == want:
            return [p[i] for p in points]
    return None


def crossings(t, v, level):
    """50% crossing times as (time, +1 rising / -1 falling), linearly interpolated."""
    out = []
    for i in range(1, len(v)):
        a, b = v[i - 1], v[i]
        if (a < level <= b) or (a > level >= b):
            if b == a:
                continue
            frac = (level - a) / (b - a)
            out.append((t[i - 1] + frac * (t[i] - t[i - 1]), 1 if b > a else -1))
    return out


def delays(t, vin, vout, level, max_delay):
    """Mean 50%-to-50% delay, classified by the OUTPUT edge: (tpLH, tpHL).

    Pairs each input crossing with the next output crossing of EITHER
    direction. Matching same-direction only breaks on an inverting path --
    the driver inverter here, and MUXI2_V2_2 -- where it skips to the
    following edge and reports half a stimulus period.

    max_delay rejects a pair that spans to the next edge anyway, which is what
    a missing or stuck output looks like.
    """
    ci, co = crossings(t, vin, level), crossings(t, vout, level)
    lh, hl = [], []
    for ti, _ in ci:
        nxt = next(((to, do) for to, do in co if to >= ti), None)
        if nxt is None:
            continue
        to, do = nxt
        if to - ti > max_delay:
            continue
        (lh if do > 0 else hl).append(to - ti)
    mean = lambda xs: sum(xs) / len(xs) if xs else float("nan")
    return mean(lh), mean(hl)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("raw")
    ap.add_argument("--vdd", type=float, default=0.8)
    ap.add_argument("--settle-from", type=float, default=2e-9,
                    help="ignore the first N seconds when reading settled levels")
    ap.add_argument("--max-delay", type=float, default=500e-12,
                    help="reject an input/output pair further apart than this")
    a = ap.parse_args()

    names, points = read_nutascii(a.raw)
    t = [p[0] for p in points]
    level = a.vdd / 2.0

    print(f"{'point':<16} {'load':>6} {'Vhigh':>8} {'Vlow':>8} "
          f"{'TG tpLH':>9} {'TG tpHL':>9} {'tot tpLH':>9} {'tot tpHL':>9}")
    print("-" * 82)

    missing = []
    for label, drv, cin, cout, load in POINTS:
        vd, vi, vo = (column(names, points, n) for n in (drv, cin, cout))
        if vo is None or vi is None or vd is None:
            missing.append(label)
            continue

        tail = [v for tt, v in zip(t, vo) if tt >= a.settle_from]
        vhi, vlo = (max(tail), min(tail)) if tail else (float("nan"),) * 2

        tg_r, tg_f = delays(t, vi, vo, level, a.max_delay)
        tt_r, tt_f = delays(t, vd, vo, level, a.max_delay)
        ps = lambda x: f"{x * 1e12:8.2f}" if x == x else "     n/a"
        print(f"{label:<16} {load:>6} {vhi:8.4f} {vlo:8.4f} "
              f"{ps(tg_r)} {ps(tg_f)} {ps(tt_r)} {ps(tt_f)}")

    print()
    print(f"VDD = {a.vdd} V.  Vhigh should reach VDD and Vlow 0 -- a gap of a")
    print("threshold on either means a pass gate is not conducting both ways.")
    print("TG columns are the cell's own input -> output; tot includes the")
    print("driver inverter.  tpLH/tpHL name the OUTPUT edge, so an inverting")
    print("path (the driver, and MUXI2_V2_2) is handled correctly.  Times in ps.")
    if missing:
        print(f"\nnot found in the raw file: {', '.join(missing)}", file=sys.stderr)


if __name__ == "__main__":
    main()
