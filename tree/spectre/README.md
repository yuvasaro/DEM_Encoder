# Tree Spectre Simulation

Simple server flow:

```sh
./run_extract.sh
./run_spectre.sh
```

`run_extract.sh` restores `../pnr/route.enc.dat` in Innovus and writes
`extracted/tree_encoder.spf`, `extracted/tree_encoder.spef`,
`extracted/tree_encoder.pnr.v`, `extracted/tree_encoder.def`, and
`extracted/tree_encoder.gds2`.

The Spectre deck uses `dspf_include "extracted/tree_encoder.spf"`. If your
server's Innovus does not support `write_parasitics -format SPF`, generate the
DSPF/SPF with the signoff extractor or update `spectre.scs` to point at the
Spectre-readable extracted netlist you want to simulate.

`run_spectre.sh` runs `spectre.scs`. The smoke stimulus is in `stimulus.scs`,
and sampled outputs/current are written to `outputs/`.

Put the GF22 device and standard-cell Spectre/CDL includes in `models.scs`
before running Spectre.

The current tree encoder has no reset pin, so add initial conditions to
`spectre.scs` if you need a specific starting sequence state.
