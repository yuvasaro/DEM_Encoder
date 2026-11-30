# DWA Post-PnR Gate-Level Simulation

This directory runs the checked-in post-route DWA netlist with Xcelium.

The gate netlist instantiates `HDBLVT20_*` GF22 standard cells, so set the
standard-cell Verilog model before running if the script cannot auto-detect it:

```sh
export STD_CELL_VERILOG=/path/to/gf22nsdllogl20hdl116a.v
./run_xcelium.sh --vectors vectors_smoke.txt --waves
```

If `../pnr/dwa_encoder_WC.sdf` exists, the testbench annotates it automatically.
Use `--require-sdf` to make that mandatory, or `--no-sdf` for a zero-delay
post-PnR netlist smoke test.

Input vector files contain one decimal input level per line, from `0` through
`8`. The testbench converts each level to `therm_in`, compares `therm_out`
against the DWA reference model, and writes sampled vectors to
`outputs/dwa_encoder_gate_outputs.txt`.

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
