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

Important: `tree_encoder` has no reset pin in the current RTL/post-PnR netlist,
so `run_xcelium.sh` passes `-initreg 0` by default through
`TREE_XRUN_INIT_OPTS`. Override that environment variable if your Xcelium setup
uses a different initialization policy.
