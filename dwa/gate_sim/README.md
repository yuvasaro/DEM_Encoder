# DWA Post-PnR Gate-Level Simulation

This directory runs the checked-in post-route DWA netlist with Xcelium.

```sh
./run_xcelium.sh --vectors vectors_smoke.txt --batch
```

`run_xcelium.sh` elaborates against the GF22 cell library at the hard-coded
PDK path and annotates `../pnr/dwa_encoder_WC.sdf`. `--sdf <file>` picks a
different one and `--no-sdf` gives a zero-delay post-PnR smoke test.

## The netlist it simulates is not the one P&R wrote

`../pnr/dwa_encoder.pnr.v` cannot be elaborated, for two reasons that both
come from it being the **LVS** netlist:

* Innovus writes it with `saveNetlist -phys`, so it instantiates the
  physical-only cells — 7 `HDBLVT20_TAPSS`, 67 FILLs, 43 DCAPs, 156 boundary
  CAPs, 273 instances in all. Their Verilog model in
  `gf22nsdllogl20hdl116a.v` is an empty module with no ports.
* `../run_flow.sh`'s `tie_well_pins_to_vss()` then puts
  `.VNW_N(VSS)`/`.VPW_P(VSS)` on every `HDBLVT20_*` instance, next to the
  `.VDD`/`.VSS` Innovus already wrote, so v2lvs emits the bulk connections
  LVS wants. The simulation models have no supply ports either.

Elaboration therefore dies with one error per pin per physical instance:

```
xmelab: *E,CUVPOM (../pnr/dwa_encoder.pnr.v,2021|4): Port name 'VDD' of
instance 'gate_tb.dut.TAPSS_2' is invalid or has multiple connections ...
```

(This only surfaced once `strip_empty_standard_cell_defs()` started removing
the leaf-cell stubs Innovus writes. That removal is right — the stubs are
empty, and left in place they shadow the real library models and the design
simulates as a bag of unconnected wires — but with the stubs gone the
physical cells resolve against the library, where the port lists do not
match.)

So `run_xcelium.sh` derives a logical netlist first:

```sh
./py make_sim_netlist.py ../pnr/dwa_encoder.pnr.v -o sim_netlist/dwa_encoder.sim.v
```

`make_sim_netlist.py` reads the port list of each cell out of
`gf22nsdllogl20hdl116a.v`, drops every instance whose model has no ports, and
drops every connection naming a port the model does not declare. If the
library is not readable it falls back to a rule: drop `HDBLVT20_FILL*`,
`_DCAP*`, `_TAPSS` and the boundary `_CAP*`, strip `VDD`/`VSS`/`VNW_N`/`VPW_P`
from the rest. On the Nov 23 netlist that leaves 70 logic instances and takes
the two `inout` supply ports off the top-level module. Nothing drives a
functional pin from a supply net, so this loses no behaviour.

The permanent fix is in `../pnr/outputGen.tcl`, which now also runs

```tcl
saveNetlist ${design}.sim.v -excludeLeafCell
```

After the next P&R run, use that directly and skip the script:

```sh
./run_xcelium.sh --netlist ../pnr/dwa_encoder.sim.v --batch
```

Input vector files contain one decimal input level per line, from `0` through
`8`. The testbench converts each level to `therm_in`, compares `therm_out`
against the DWA reference model, and writes sampled vectors to
`outputs/dwa_encoder_gate_outputs.txt`.

## Long runs over the DSM vector files

`../../testvectors/dsm_outvec_test_*.txt` hold 1,000,000 levels each, one per
line, in the format the testbench reads directly:

```sh
./run_all_vectors.sh
```

`run_all_vectors.sh` is a wrapper, and it exists so the loop does not have to
be typed at a shell prompt -- it runs the same whether your login shell is
bash, zsh, csh or tcsh, because the kernel reads its `#!` line. It derives the
simulation netlist once, runs one Xcelium job per vector file with
`--cycles 1000000 --batch --no-waves`, keeps going if one fails, and exits
with the number of files that did. Name specific files to run a subset, and
put run_xcelium.sh options after `--`:

```sh
./run_all_vectors.sh ../../testvectors/dsm_outvec_test_250_1.txt -- --max-errors 0
```

Driving `run_xcelium.sh` directly instead, `--cycles 1000000` is not
optional: `gate_tb.sv` defaults `max_cycles` to 128 even when a vector file is
given, so without it you simulate the first 128 samples and declare PASS.
`--no-waves` likewise -- a 1 M-cycle VCD of this design runs to tens of GB.

Two things exist for runs this long:

* `+max_errors` (`--max-errors N`, default 20, 0 to disable) stops the run
  after N mismatches. Unbounded, a broken netlist prints a million `$display`
  lines, which costs hours and buries the first failure.
* The Xcelium log is named after `--out`, so a run over several vector files
  leaves one log per file in `logs/` instead of overwriting a single one.
  `--log` sets it explicitly.

## Running at the design clock

`--clock-ns` sets the testbench clock, passed through as `+clk_period_ps`.
The default is **1 ns**, the rate the design is constrained at; pass
`--clock-ns 10` for a relaxed run. The sampling margin
is a fraction of the period (`SAMPLE_MARGIN_FRAC`, 5%), the same constant
`../spectre/sample_outputs.py` uses, so the two output files line up at any
clock — but only if both are given the same `--clock-ns`.

```sh
./run_xcelium.sh --batch --no-waves --clock-ns 1 --vectors ../spectre/outputs/slice.txt --cycles 2000
```

Without SDF this changes nothing but the time axis. With it, a 1 ns period is
a real timing check.

## One sample per clock, or two

`+cycles_per_vector` sets how many clock periods each input level is held;
`run_xcelium.sh --cycles-per-vector N` passes it through. It **defaults to 1**,
one modulator sample per clock, which is the DWA algorithm's real rate and the
default in `../spectre` as well, so the two output files diff sample for
sample.

`+cycles_per_vector=2` holds each level across two rising edges, which is what
this testbench did before the plusarg existed. The shift register then advances
`2*inc` per sample, so any level where that is `0 mod 8` — levels 4 and 8 on an
8-wide DWA — lands the pointer back where it started and the output barely
changes. It is self-consistent (`ref_shift` advances twice too) and the
checks still pass, but it is not the real rate. Pass it only to reproduce an
old run.
