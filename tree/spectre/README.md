# Tree Spectre Simulation

Simple server flow:

```sh
./run_extract.sh
./run_spectre.sh
```

`run_extract.sh` restores `../pnr/route.enc.dat` in Innovus and writes
`extracted/tree_encoder.spef`, `extracted/tree_encoder.pnr.v`,
`extracted/tree_encoder.def`, and `extracted/tree_encoder.gds2`. It then runs
`spefIn` to convert the SPEF and structural netlist into
`extracted/tree_encoder.spf`.

The Spectre deck uses `dspf_include "extracted/tree_encoder.spf"`. If `spefIn`
rejects `extracted/tree_encoder.pnr.v` as the `-cdl` input, replace that
argument in `run_extract.sh` with the CDL/SPICE structural netlist for the routed
design.

`run_spectre.sh` runs `spectre.scs`. The smoke stimulus is in `stimulus.scs`,
and sampled outputs/current are written to `outputs/`.

Put the GF22 device and standard-cell Spectre/CDL includes in `models.scs`
before running Spectre.

The current tree encoder has no reset pin, so add initial conditions to
`spectre.scs` if you need a specific starting sequence state.
