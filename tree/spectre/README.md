# Tree Spectre Simulation

Simple server flow:

```sh
./run_extract.sh
./run_spectre.sh
```

`run_extract.sh` restores `../pnr/route.enc.dat` in Innovus and writes
`extracted/tree_encoder.spf`.

`run_spectre.sh` runs `spectre.scs`. The smoke stimulus is in `stimulus.scs`,
and sampled outputs/current are written to `outputs/`.

Put the GF22 device and standard-cell Spectre/CDL includes in `models.scs`
before running Spectre.

The current tree encoder has no reset pin, so add initial conditions to
`spectre.scs` if you need a specific starting sequence state.
