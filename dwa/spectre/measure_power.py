#!/usr/bin/env python3
"""Average power from a Spectre transient result.

The testbench already saves the supply branch current -- `save Vvdd:p` is the
last line of dwa_encoder_tb.scs -- so every run done so far has the data for
this in its raw file. Nothing read it until now, which is why --sample-only
can produce a power number from a transient you have already paid for:

    ./py measure_power.py ./psf/dwa_encoder.raw --vectors outputs/slice.txt

WHAT IS MEASURED
  Charge out of Vvdd over the vector window, by trapezoidal integration on the
  simulator's own time points. Energy is VDD x charge; average power is energy
  over the window length. The window starts at the first vector and ends at the
  last, so the reset cycles and the operating-point solution are excluded --
  both draw unrepresentative current.

WHAT IS NOT MEASURED, and which way each one biases the number
  - Outputs are unloaded. tout7..tout0 drive nothing in this testbench, so the
    charge that would go into the next stage's input capacitance is missing.
    UNDERSTATES dynamic power, and by an amount set by whatever the encoder
    actually drives -- pass --cload to gen_stimulus' load option to include it.
  - VDD and VSS carry no parasitics. Quantus extracted signal nets only, so
    there is not one R on the supplies and the sources here are ideal.
    EXCLUDES supply-network loss. The Voltus flow in dwa/pnr_v2/em_ir is what
    covers that.
  - Cell-internal parasitics, UNLESS the run passed --extracted. The design
    DSPF holds inter-cell routing only -- Quantus was handed a LEF abstract,
    which has no geometry inside a cell -- so with the ideal .lvs cells there
    is no parasitic R or C inside a cell from either source. --extracted
    swaps in the foundry's per-cell StarRC .spx netlists, which do carry
    them; pass --extracted to this script too and it stops claiming they are
    missing. Without it: UNDERSTATES dynamic power slightly.
  - Corner. Whatever --section the run used; tt_post at 25 C by default, which
    is a far lower leakage condition than the SSG 0.72 V 125 C library the
    Innovus report_power run used. The two numbers are not comparable.

REPORTING RATE
  The stimulus runs the --clk-period-ns clock, 1 ns by default -- `set
  clock_cycle 1` in ../pnr/constraints/dwa_encoder.sdc, the rate the part was
  built for, which it closes with slack to spare. At that default the
  measurement IS at the design clock and --target-clock-ns restates it.

  --clock-ns 10 is still useful as a relaxed run with plenty of settling
  time. There the measured average is at a tenth of the real rate, so this
  script also projects to the design clock (--target-clock-ns, 0 to skip).

  The projection is not a multiplication of the total. Leakage does not scale
  with frequency and dynamic energy does, so the two are separated first:

      P(f) = (E_sample - P_leak * T_sample) * f_sample  +  P_leak

  It assumes dynamic energy per sample is rate independent. That is right for
  charging and discharging capacitance; short-circuit energy is set by input
  slew and glitch energy by path-delay imbalance, so neither depends much on
  the period either. Even so, a measured number beats a projected one, which
  is why 1 ns is now the default.

QUIESCENT CURRENT is a proxy, not a leakage measurement: the mean over clock
periods of the minimum |I| within each period. Between edges the only draw is
leakage plus whatever is still settling, so it is an upper bound on leakage.
"""
import argparse
import os
import sys

from sample_outputs import (CLK_PERIOD_NS, RESET_NEGEDGES, WIDTH, find_raw,
                            read_nutascii)

CURRENT_NAMES = ("Vvdd:p", "Vvdd:1", "I(Vvdd:p)", "Vvdd#p")


def column(names, candidates):
    low = {n.lower(): i for i, n in enumerate(names)}
    for c in candidates:
        if c.lower() in low:
            return low[c.lower()], names[low[c.lower()]]
    return None, None


def interp(times, vals, t):
    """Linear interpolation, clamped at both ends."""
    if t <= times[0]:
        return vals[0]
    if t >= times[-1]:
        return vals[-1]
    lo, hi = 0, len(times) - 1
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if times[mid] <= t:
            lo = mid
        else:
            hi = mid - 1
    if lo + 1 >= len(times) or times[lo + 1] == times[lo]:
        return vals[lo]
    f = (t - times[lo]) / (times[lo + 1] - times[lo])
    return vals[lo] + f * (vals[lo + 1] - vals[lo])


def window_points(times, vals, t0, t1):
    """(t, v) pairs covering [t0, t1], with interpolated endpoints."""
    pts = [(t0, interp(times, vals, t0))]
    pts += [(t, v) for t, v in zip(times, vals) if t0 < t < t1]
    pts.append((t1, interp(times, vals, t1)))
    return pts


def charge(pts):
    """Trapezoidal integral of v dt."""
    q = 0.0
    for (ta, va), (tb, vb) in zip(pts, pts[1:]):
        q += 0.5 * (va + vb) * (tb - ta)
    return q


def quiescent(times, vals, t0, t1, period_s):
    """Mean over periods of the minimum |I| inside each period."""
    mins, t = [], t0
    while t + period_s <= t1 + 1e-18:
        inside = [abs(v) for tt, v in zip(times, vals) if t <= tt < t + period_s]
        if inside:
            mins.append(min(inside))
        t += period_s
    return sum(mins) / len(mins) if mins else None


def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("raw", help="raw file, or the -raw directory")
    ap.add_argument("--vectors", required=True,
                    help="the slice file run_spectre.sh wrote (outputs/slice.txt)")
    ap.add_argument("--vdd", type=float, default=0.8)
    ap.add_argument("--cycles-per-vector", type=int, default=1, choices=(1, 2))
    ap.add_argument("--clk-period-ns", type=float, default=CLK_PERIOD_NS,
                    help="must match gen_stimulus.py (default %(default)s)")
    ap.add_argument("--target-clock-ns", type=float, default=1.0,
                    metavar="NS",
                    help="also report power projected to this clock period, "
                         "the rate the design is actually constrained at "
                         "(default 1.0 ns = 1 GHz, from "
                         "../pnr/constraints/dwa_encoder.sdc). 0 skips it.")
    ap.add_argument("--extracted", action="store_true",
                    help="the run used --extracted, so the cells carry the "
                         "foundry's StarRC interiors. Only changes the "
                         "caveat printed at the end; run_spectre.sh passes "
                         "it for you.")
    ap.add_argument("--per-sample", metavar="FILE",
                    help="write per-sample energy, which is what shows the "
                         "activity dependence the backoff sweep is probing")
    a = ap.parse_args()

    levels = [int(l.split("#", 1)[0]) for l in open(a.vectors)
              if l.split("#", 1)[0].strip()]
    raw = find_raw(a.raw)
    names, points = read_nutascii(raw)

    col, found = column(names, CURRENT_NAMES)
    if col is None:
        sys.exit(f"{raw}: no supply current saved (looked for "
                 f"{', '.join(CURRENT_NAMES)}).\nSaved: {', '.join(names)}\n"
                 f"Add `save Vvdd:p` to dwa_encoder_tb.scs and re-run.")

    times = [p[0] for p in points]
    cur = [p[col] for p in points]

    cpv = a.cycles_per_vector
    clk = a.clk_period_ns
    reset_drop = RESET_NEGEDGES * clk
    t_end_ns = times[-1] * 1e9

    # Same windowing the sampler uses: vector k starts at
    # reset_drop + clk * (1 + k*cpv).
    nvec = len(levels)
    while nvec and reset_drop + clk * (1 + nvec * cpv) > t_end_ns + 1e-9:
        nvec -= 1
    if nvec == 0:
        sys.exit(f"{raw}: transient ends at {t_end_ns:g} ns, before the first "
                 f"vector completes. Nothing to integrate.")
    if nvec < len(levels):
        print(f"note: transient covers {nvec} of {len(levels)} vectors",
              file=sys.stderr)

    t0 = (reset_drop + clk) * 1e-9
    t1 = (reset_drop + clk * (1 + nvec * cpv)) * 1e-9

    pts = window_points(times, cur, t0, t1)
    q = abs(charge(pts))
    span = t1 - t0
    e = a.vdd * q
    p = e / span
    peak = max(abs(v) for _, v in pts)
    iq = quiescent(times, cur, t0, t1, clk * 1e-9)

    print(f"raw file       : {raw}  ({len(points)} points)")
    print(f"current signal : {found}")
    print(f"window         : {t0*1e9:.1f} .. {t1*1e9:.1f} ns "
          f"({span*1e9:.1f} ns, {nvec} samples, {nvec*cpv} clocks)")
    print(f"supply         : {a.vdd} V,  clock {clk:g} ns "
          f"({1e3/clk:.1f} MHz), {cpv} clock(s)/sample")
    print()
    print(f"charge drawn   : {q*1e12:.4f} pC")
    print(f"energy         : {e*1e15:.2f} fJ   over the window")
    print(f"AVERAGE POWER  : {p*1e6:.3f} uW   at {1e3/clk:.1f} MHz")
    print()
    print(f"energy/sample  : {e/nvec*1e15:.3f} fJ")
    print(f"energy/clock   : {e/(nvec*cpv)*1e15:.3f} fJ")
    print(f"mean current   : {q/span*1e6:.3f} uA")
    print(f"peak current   : {peak*1e3:.4f} mA")
    if iq is not None:
        print(f"quiescent      : {iq*1e6:.4f} uA  -> {a.vdd*iq*1e6:.4f} uW "
              f"({100.0*a.vdd*iq/p:.1f}% of average) -- upper bound on leakage")
    # Project to the clock the design is constrained at. Leakage is a
    # current and does not care about the rate; dynamic energy per sample is
    # what scales. Mixing the two -- multiplying the total by 10 -- would
    # inflate the leakage term by the same factor.
    tgt = a.target_clock_ns
    if tgt and tgt > 0:
        p_leak = a.vdd * iq if iq is not None else 0.0
        t_sample_meas = clk * cpv * 1e-9
        e_sample = e / nvec
        e_dyn = e_sample - p_leak * t_sample_meas
        if e_dyn < 0:
            e_dyn = 0.0
        t_sample_tgt = tgt * cpv * 1e-9
        p_tgt = e_dyn / t_sample_tgt + p_leak
        print()
        print(f"AT THE DESIGN CLOCK ({tgt:g} ns, {1e3/tgt:.1f} MHz, "
              f"{cpv} clock(s)/sample)")
        print(f"  dynamic energy/sample : {e_dyn*1e15:.3f} fJ   "
              f"(measured, less leakage over the sample window)")
        if iq is not None:
            print(f"  leakage power         : {p_leak*1e6:.4f} uW   "
                  f"(does not scale with the clock)")
        else:
            print("  leakage power         : not measured, taken as 0")
        print(f"  PROJECTED POWER       : {p_tgt*1e6:.3f} uW   "
              f"({100.0*p_leak/p_tgt:.2f}% leakage)")
        print("  Assumes energy/sample is rate independent -- true for")
        print("  capacitive charge, approximate for short-circuit and glitch")
        print(f"  energy. A measured number needs a run at a {tgt:g} ns clock.")

    print()
    if a.extracted:
        print("Unloaded outputs and ideal supplies; cell interiors carry the")
        print("foundry's extracted parasitics. Still a lower bound on cell")
        print("power -- see the header of this script.")
    else:
        print("Unloaded outputs, ideal supplies, inter-cell parasitics only:")
        print("this understates dynamic power. --extracted adds the cell")
        print("interiors. See the header of this script.")

    if a.per_sample:
        os.makedirs(os.path.dirname(a.per_sample) or ".", exist_ok=True)
        with open(a.per_sample, "w") as f:
            f.write("# cycle input_level charge_pC energy_fJ\n")
            for k in range(nvec):
                s0 = (reset_drop + clk * (1 + k * cpv)) * 1e-9
                s1 = s0 + clk * cpv * 1e-9
                qk = abs(charge(window_points(times, cur, s0, s1)))
                f.write(f"{k} {levels[k]} {qk*1e12:.6f} {a.vdd*qk*1e15:.4f}\n")
        print(f"per-sample     : {a.per_sample}")

        by_level = {}
        for k in range(nvec):
            s0 = (reset_drop + clk * (1 + k * cpv)) * 1e-9
            s1 = s0 + clk * cpv * 1e-9
            qk = abs(charge(window_points(times, cur, s0, s1)))
            by_level.setdefault(levels[k], []).append(a.vdd * qk)
        # The rotation the encoder applies for a level is level mod 8, and it
        # is applied once per clock. With two clocks per sample the pointer
        # therefore moves 2*inc, and any level where that is 0 mod 8 leaves
        # the pointer exactly where it started -- the output returns to
        # (almost) the same code and the sample looks far cheaper than it is
        # in silicon, where one clock per sample moves the pointer by inc and
        # leaves it there. Verified against the 29 Nov 200-sample run: levels
        # 4 and 8 were the only ones with zero net movement and the only two
        # below 55 fJ, against 72-92 fJ for every other level.
        print()
        print("  level  inc  net  n   mean energy (fJ)")
        degenerate = []
        for lvl in sorted(by_level):
            es = by_level[lvl]
            inc = lvl % WIDTH
            net = (cpv * inc) % WIDTH
            flag = ""
            if net == 0:
                degenerate.append(lvl)
                flag = "  <-- pointer does not move"
            print(f"  {lvl:5d} {inc:4d} {net:4d} {len(es):3d}   "
                  f"{sum(es)/len(es)*1e15:12.3f}{flag}")
        if degenerate and cpv == 2:
            print()
            print(f"  Levels {', '.join(str(l) for l in degenerate)} are not "
                  f"representative at --cycles-per-vector 2:")
            print(f"  two rotations of inc bring the pointer back to where it "
                  f"started, so the")
            print(f"  output barely changes. At one clock per sample -- the "
                  f"real DWA rate -- the")
            print(f"  pointer moves by inc and stays there. Re-run with "
                  f"--cycles-per-vector 1")
            print(f"  before reading anything into the energy-vs-level curve.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
