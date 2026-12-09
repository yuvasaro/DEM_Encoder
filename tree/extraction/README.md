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

## What `quantus.cmd` sets

`run_quantus.sh` takes no options; everything is in `quantus.cmd`. The settings
that matter for what comes out:

| setting | value | why it matters |
|---|---|---|
| `extract -type` | `rc_coupled` | full R and coupling C, not just lumped C |
| `-ground_net` | `VSS` | coupling caps referenced here |
| `process_technology -technology_corner` | `nominal` | the RC corner; `-temperature 25.0` |
| `-technology_name` | `9M_2Mx_5Cx_1Jx_1Ox_LBthick` | must match the stack P&R routed in |
| `input_db -lef_file_list` | the cell LEF | **abstracts only** — see below |
| `output_db -busbit_delimiter` | `[]` | patched to `<>` after the run |

**Quantus is handed a LEF abstract, not cell layout.** An abstract has a
boundary, pin shapes and blockages and no geometry inside the cell, so the DSPF
carries interconnect parasitics only — nothing from inside a standard cell. The
Spectre flow fills that gap separately with `run_spectre.sh --extracted`, which
substitutes the foundry's StarRC per-cell netlists. Without that flag the cell
interiors are ideal and dynamic power is understated.

## After a re-extraction

`../spectre/inspect_dspf.sh` summarises what a DSPF contains — net count,
element count, the `.SUBCKT` port order — which is worth a look whenever the
floorplan changed:

```sh
../spectre/inspect_dspf.sh tree_encoder.dspf
```

The `.SUBCKT` port order matters because the Spectre testbench binds the DUT
positionally. `../spectre/check_port_order.py` compares each cell's pin order
against the library's, and `run_spectre.sh` re-checks it on every run.
