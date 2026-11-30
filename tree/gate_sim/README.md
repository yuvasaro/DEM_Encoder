# Tree Post-PnR Gate-Level Simulation

This directory runs the checked-in post-route tree encoder netlist with Xcelium.

The gate netlist instantiates `HDBLVT20_*` GF22 standard cells, so set the
standard-cell Verilog model before running if the script cannot auto-detect it:

```sh
export STD_CELL_VERILOG=/path/to/gf22nsdllogl20hdl116a.v
./run_xcelium.sh --vectors vectors_smoke.txt --waves
```

If `../pnr/tree_encoder_WC.sdf` exists, the testbench annotates it automatically.
Use `--require-sdf` to make that mandatory, or `--no-sdf` for a zero-delay
post-PnR netlist smoke test.

Input vector files contain one decimal input level per line, from `0` through
`8`. The testbench converts each level to the encoded `bin_in`, checks that
`therm_out` has the requested popcount, and writes sampled vectors to
`outputs/tree_encoder_gate_outputs.txt`.

The testbench asserts `reset` before applying vectors, matching the tree RTL and
post-PnR netlist interface.

## One sample per clock, or two

`+cycles_per_vector` sets how many clock periods each input level is held;
`run_xcelium.sh --cycles-per-vector N` passes it through. It **defaults to 1**,
one modulator sample per clock, which is the rate the encoder is designed for
and the default in `../spectre` as well, so the two output files diff sample
for sample.

`+cycles_per_vector=2` holds each level across two rising edges, which is what
this testbench did before the plusarg existed, and it quietly breaks the
encoder's top layer. The top switching block's `odd` is
`bin_in[1] ^ bin_in[0]`, which does not depend on its own sequencing flop, so
that flop toggles twice per sample and lands back where it started. It never
alternates. The top/bottom split stops rotating and only four of the eight unit
elements ever carry the odd code — element usage comes out 11100 / 8900 over
20000 random samples instead of flat, which is precisely the mismatch error
dynamic element matching exists to shape away.

The popcount check in this testbench passes either way, which is why that went
unnoticed. `../spectre/sample_outputs.py` runs the full switching-block model
and compares all eight bits, so it does catch it.

## What this testbench checks, and what it does not

`apply_and_sample` checks that `popcount(therm_out) == input_level` — that the
output is a valid thermometer code of the right weight. It does **not** check
*which* elements are selected, which is the half of a DEM encoder that actually
does the work. For that, diff this directory's output file against
`../spectre/outputs/tree_encoder_spectre_outputs.txt`: the Spectre sampler
compares every bit against the reference model.
