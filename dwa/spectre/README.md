# DWA Spectre Simulation

Simple server flow:

```sh
./run_extract.sh
./run_spectre.sh
```

`run_extract.sh` restores `../pnr/route.enc.dat` in Innovus and writes
`extracted/dwa_encoder.spf`, `extracted/dwa_encoder.spef`,
`extracted/dwa_encoder.pnr.v`, `extracted/dwa_encoder.def`, and
`extracted/dwa_encoder.gds2`.

The Spectre deck uses `dspf_include "extracted/dwa_encoder.spf"`. If your
server's Innovus does not support `write_parasitics -format SPF`, generate the
DSPF/SPF with the signoff extractor or update `spectre.scs` to point at the
Spectre-readable extracted netlist you want to simulate.

`run_spectre.sh` runs `spectre.scs`. The smoke stimulus is in `stimulus.scs`,
and sampled outputs/current are written to `outputs/`.

Put the GF22 device and standard-cell Spectre/CDL includes in `models.scs`
before running Spectre.
