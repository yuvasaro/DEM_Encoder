#!/usr/bin/env python3
"""Turn a DAC-level vector file into Spectre PWL stimulus.

Vector file format is the one tree/gate_sim and testvectors/ both use: one
decimal DAC level 0..8 per line, '#' comments and blank lines ignored.

bin_in is the extra-LSB code gate_tb.sv's level_to_bin_in() builds, NOT plain
binary: the represented count is a0 + a1 + 2*a2 + 4*a3, so level 8 is 1111 and
every lower level is {level[2:0], 1'b0}. That spare LSB is what lets the top
switching block split an odd count evenly.

TIMING
  --clk-period-ns clock T (default 1, the SDC rate), starting low:
    rising edges at T/2, 3T/2, 5T/2 ...   falling edges at T, 2T, 3T ...
  reset high from t=0, released on the 3rd falling edge (t = 3T)
  two idle clock periods after that, matching gate_tb.sv's
    repeat (3) @(negedge clk); reset = 0; repeat (2) @(negedge clk);
  so vector 0 is applied at 6T
  bin_in changes on a falling edge, held --cycles-per-vector clock periods

  --cycles-per-vector 1 (default) is one modulator sample per clock, which is
  the rate the encoder is designed for. gate_tb.sv defaults to the same, so a
  Spectre run and an Xcelium run on the same slice are directly comparable.

  --cycles-per-vector 2 holds each sample across TWO rising edges, which is
  what gate_tb.sv did before +cycles_per_vector existed. Do not use it for
  anything but reproducing an old run: the top-layer block's sequencing flop
  toggles twice and lands back where it started, so it never alternates, and
  only four of the eight unit elements ever carry the odd code. Element usage
  comes out 11100 / 8900 over 20000 random samples instead of flat, which is
  precisely the mismatch error the encoder exists to shape away. The ones-count
  check in gate_tb.sv passes anyway, which is why it went unnoticed.

WINDOWING
  testvectors/*.txt hold 1,000,000 samples each -- 10 ms of transient at one
  clock per sample, which is weeks of CPU post-layout, not hours. Take a slice:

    --start N   skip the first N samples (default 0)
    --count M   use M samples (default 200)

  Long streams belong in the gate-level run, which handles all 1,000,000.
  Spectre's job is confirming the extracted timing on a representative window.

USAGE
  ./gen_stimulus.py ../../testvectors/dsm_outvec_test_250_1.txt stimulus.scs \
      --count 200 --vdd 0.8 --emit-vectors slice.txt
"""
import argparse
import itertools
import os
import sys

WIDTH = 8                 # therm_out bits
BIN_WIDTH = 4             # bin_in bits
MAX_LEVEL = 8
CLK_PERIOD_NS = 1.0       # the SDC rate; --clk-period-ns overrides
RESET_NEGEDGES = 3        # gate_tb: repeat (3) @(negedge clk); reset = 0
IDLE_NEGEDGES = 2         # gate_tb: repeat (2) @(negedge clk) before vector 0
TRANS_NS = 0.02           # 20 ps edges
WARN_SAMPLES = 5000       # beyond this, say so

PRE_NS = (RESET_NEGEDGES + IDLE_NEGEDGES) * CLK_PERIOD_NS


def read_levels(path, start, count):
    """Read `count` levels starting at index `start`, streaming the file."""
    levels = []
    with open(path) as fh:
        # Skip comments/blanks while counting only real samples.
        real = (ln for ln in fh if ln.split("#", 1)[0].strip())
        for lineno, raw in enumerate(itertools.islice(real, start, start + count)):
            tok = raw.split("#", 1)[0].strip()
            try:
                lvl = int(tok)
            except ValueError:
                sys.exit(f"{path}: sample {start + lineno}: not an integer: {tok!r}")
            if not 0 <= lvl <= MAX_LEVEL:
                sys.exit(f"{path}: sample {start + lineno}: "
                         f"level {lvl} outside 0..{MAX_LEVEL}")
            levels.append(lvl)
    if not levels:
        sys.exit(f"{path}: no samples at offset {start}")
    return levels


def level_to_bin_in(level):
    """gate_tb.sv level_to_bin_in(). LSB first: [a0, a1, a2, a3]."""
    if level >= WIDTH:
        return [1, 1, 1, 1]
    return [0, level & 1, (level >> 1) & 1, (level >> 2) & 1]


def pwl(points, vdd):
    """points: [(t_ns, logic_level)] -> list of (t_ns, volts) with real edges."""
    wave, prev = [], None
    for t, lvl in points:
        v = vdd if lvl else 0.0
        if prev is None:
            wave.append((t, v))
        elif v != prev:
            # hold the old value until just before t, then transition
            wave.append((max(t - TRANS_NS, wave[-1][0] + TRANS_NS / 10), prev))
            wave.append((t, v))
        prev = v
    return wave


def emit_wave(wave, per_line=6):
    """Format a wave as a bracketed, backslash-continued Spectre list."""
    pts = [f"{t:.4f}n {v:.4f}" for t, v in wave]
    if len(pts) <= per_line:
        return "[" + "  ".join(pts) + "]"
    rows = ["  ".join(pts[i:i + per_line]) for i in range(0, len(pts), per_line)]
    return "[" + (" \\\n    ".join(rows)) + "]"


def main():
    ap = argparse.ArgumentParser(
        formatter_class=argparse.RawDescriptionHelpFormatter,
        description=__doc__)
    ap.add_argument("vectors")
    ap.add_argument("out")
    ap.add_argument("--vdd", type=float, default=0.8)
    ap.add_argument("--start", type=int, default=0,
                    help="skip this many samples (default 0)")
    ap.add_argument("--count", type=int, default=200,
                    help="number of samples to simulate (default 200)")
    ap.add_argument("--clk-period-ns", type=float, default=CLK_PERIOD_NS,
                    metavar="NS",
                    help="clock period to generate (default "
                         f"{CLK_PERIOD_NS:g}), which is the rate the design "
                         "is constrained at -- `set clock_cycle 1` in "
                         "../pnr/constraints/tree_encoder.sdc. 10 is a relaxed "
                         "rate that leaves plenty of settling time. "
                         "sample_outputs.py and measure_power.py must be "
                         "given the same value -- run_spectre.sh does that.")
    ap.add_argument("--cycles-per-vector", type=int, default=1, choices=(1, 2),
                    help="clock periods each sample is held (default 1, the "
                         "rate the encoder is designed for; gate_tb.sv "
                         "defaults to the same)")
    ap.add_argument("--emit-vectors", metavar="PATH",
                    help="also write the slice as a vector file, so the "
                         "gate-level run can use the identical samples")
    a = ap.parse_args()

    if a.count <= 0:
        sys.exit("--count must be positive")

    levels = read_levels(a.vectors, a.start, a.count)
    if len(levels) < a.count:
        print(f"note: only {len(levels)} samples available from offset "
              f"{a.start}", file=sys.stderr)

    cpv = a.cycles_per_vector
    clk = a.clk_period_ns
    reset_drop = RESET_NEGEDGES * clk   # 3rd falling edge
    pre = (RESET_NEGEDGES + IDLE_NEGEDGES) * clk
    vec_start = lambda k: pre + clk * (1 + k * cpv)
    stop_ns = vec_start(len(levels))

    if len(levels) > WARN_SAMPLES:
        print(f"warning: {len(levels)} samples = {stop_ns / 1000:.1f} us of "
              f"transient. Post-layout, expect a very long run.", file=sys.stderr)

    reset_pts = [(0.0, 1), (reset_drop, 0)]
    bit_pts = [[(0.0, 0)] for _ in range(BIN_WIDTH)]
    for k, level in enumerate(levels):
        t0 = vec_start(k)
        for i, b in enumerate(level_to_bin_in(level)):
            bit_pts[i].append((t0, b))

    with open(a.out, "w") as f:
        f.write("// Generated by gen_stimulus.py -- do not edit.\n")
        f.write(f"// vectors  : {a.vectors}\n")
        f.write(f"// slice    : samples {a.start}..{a.start + len(levels) - 1} "
                f"({len(levels)} of them)\n")
        f.write(f"// vdd      : {a.vdd} V\n")
        f.write(f"// timing   : {clk:g} ns clock, reset released at "
                f"{reset_drop:g} ns, first vector at {vec_start(0):g} ns, "
                f"{cpv * clk:g} ns per sample\n")
        f.write(f"// tran stop must be >= {stop_ns:g} ns\n\n")
        f.write("simulator lang=spectre\n\n")
        # The clock is a pulse source, not a PWL: one line instead of thousands
        # of points, and the edges stay exact however long the run is.
        f.write(f"Vclk   (clk   0) vsource type=pulse val0=0 val1={a.vdd} \\\n"
                f"                 delay={clk / 2:g}n "
                f"width={clk / 2:g}n period={clk:g}n \\\n"
                f"                 rise={TRANS_NS:g}n fall={TRANS_NS:g}n\n")
        f.write(f"Vreset (reset 0) vsource type=pwl wave="
                f"{emit_wave(pwl(reset_pts, a.vdd))}\n")
        for i in range(BIN_WIDTH):
            # bin{i}, not bin_in<{i}>: Spectre's native language rejects
            # < and > in an identifier. See the DUT note in tree_encoder_tb.scs.
            f.write(f"Vin{i}  (bin{i} 0) vsource type=pwl wave="
                    f"{emit_wave(pwl(bit_pts[i], a.vdd))}\n")
        f.write(f"\n// stop_ns = {stop_ns:g}\n")

    if a.emit_vectors:
        os.makedirs(os.path.dirname(a.emit_vectors) or ".", exist_ok=True)
        with open(a.emit_vectors, "w") as f:
            f.write(f"# slice of {a.vectors}: samples "
                    f"{a.start}..{a.start + len(levels) - 1}\n")
            f.write("\n".join(str(v) for v in levels) + "\n")

    print(f"{a.out}: {len(levels)} samples, stop time {stop_ns:g} ns "
          f"({stop_ns / 1000:.3f} us)")
    print(f"  source slice    : {a.vectors} [{a.start}:{a.start + len(levels)}]")
    print(f"  reset released  : {reset_drop:g} ns")
    print(f"  first sample at : {vec_start(0):g} ns")
    print(f"  last  sample at : {vec_start(len(levels) - 1):g} ns")
    print(f"  sample period   : {cpv * clk:g} ns "
          f"({cpv} clock period{'s' if cpv > 1 else ''} each)")
    if cpv == 2:
        print("  WARNING: at two clocks per sample the top-layer sequencing")
        print("           flop never alternates and only four unit elements")
        print("           carry the odd code. See this script's header.")
    if a.emit_vectors:
        print(f"  gate-level slice: {a.emit_vectors}")


if __name__ == "__main__":
    main()
