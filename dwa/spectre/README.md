# DWA Spectre Simulation

Simple server flow:

```sh
./run_extract.sh
./run_spectre.sh
```

`run_extract.sh` restores `../pnr/route.enc.dat` in Innovus and writes
`extracted/dwa_encoder.spef`, `extracted/dwa_encoder.pnr.v`,
`extracted/dwa_encoder.def`, and `extracted/dwa_encoder.gds2`. It then runs
`spefIn` to convert the SPEF and structural netlist into
`extracted/dwa_encoder.spf`.

The Spectre deck uses `dspf_include "extracted/dwa_encoder.spf"`. If `spefIn`
rejects `extracted/dwa_encoder.pnr.v` as the `-cdl` input, replace that argument
in `run_extract.sh` with the CDL/SPICE structural netlist for the routed design.

`run_spectre.sh` runs `spectre.scs`. The smoke stimulus is in `stimulus.scs`,
and sampled outputs/current are written to `outputs/`.

Put the GF22 device and standard-cell Spectre/CDL includes in `models.scs`
before running Spectre.
