# Tree Quantus RC Extraction

This directory is only for Quantus RC extraction. The goal is to generate the
DSPF parasitic netlist used by Spectre simulation.

Quantus only needs the routed DEF from PNR. Run:

```sh
./run_quantus.sh
```

`run_quantus.sh` copies `../pnr/tree_encoder.def` to `tree_encoder.def`, runs
Quantus on it using `quantus.cmd`, and writes `tree_encoder.dspf`. The script
then patches `tree_encoder.dspf` in place so bus delimiters use `<>` instead of
`[]` for Spectre netlist compatibility.

The resulting DSPF is the only handoff from this extraction-only directory to
Spectre simulation.
