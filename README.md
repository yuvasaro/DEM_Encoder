# Dynamic Element Matching (DEM) Encoder

Two 8-element DEM encoders built through the same GF22FDX flow so area, power
and timing can be compared on equal terms:

- **`tree/`** — tree-structure DEM. Seven switching blocks in three layers,
  one sequencing flop each.
- **`dwa/`** — data weighted averaging. A 3-bit rotating pointer and an 8-bit
  barrel rotator.

Both are constrained at **1 ns (1 GHz)** and close post-route with slack to
spare. Everything below runs on the EDA server — the PDK is not on a laptop.

---

## Repository layout

| path | what it holds |
|---|---|
| `dwa/`, `tree/` | the two encoders, each a full flow (below) |
| `dwa_hs/`, `tree_hs/` | transmission-gate high-speed variants, RTL and notes only |
| `tg/` | custom transmission-gate cells: schematics, Spectre benches, results |
| `combined_sim/` | RTL bench that runs both encoders on one random sequence |
| `testvectors/` | four ΔΣ modulator output streams, 1,000,000 levels each |
| `lvs/` | Calibre LVS rule decks, hcells and box files |
| `lib/` | local copy of the standard-cell `.lvs` netlist |
| `scripts/` | one-off analysis helpers |

Each encoder directory has the same shape. Below, `<enc>` is the directory
(`dwa` or `tree`) and `<design>` is the design name (`dwa_encoder` or
`tree_encoder`):

| path | what it holds |
|---|---|
| `<enc>/syn/` | RTL, testbench, SDC, Design Compiler script |
| `<enc>/pnr/` | Innovus scripts, post-route netlist, SDF, reports |
| `<enc>/gate_sim/` | Xcelium post-P&R gate-level simulation |
| `<enc>/extraction/` | Quantus RC extraction → DSPF |
| `<enc>/spectre/` | post-layout transistor-level simulation and power |
| `<enc>/virtuoso/` | layout handoff |
| `<enc>/run_flow.sh` | synthesis + P&R in one go |
| `<enc>/flow_results.txt` | summary the wrapper writes |

### Main files

| file | role |
|---|---|
| `<enc>/syn/verilog/*.v` | the RTL — `dwa_encoder.v`, or `tree_encoder.v` + `switching_block.v` + `sequencing_logic.v` |
| `<enc>/pnr/constraints/<design>.sdc` | the timing constraint; `set clock_cycle 1` |
| `<enc>/pnr/innovus.tcl` | sources floorplan → place → CTS → route → report → output |
| `<enc>/pnr/outputGen.tcl` | writes the netlists, the SDF and the DEF |
| `<enc>/pnr/<design>.pnr.v` | post-route **LVS** netlist — physical cells and bulk pins, not simulatable |
| `<enc>/pnr/<design>.sim.v` | post-route **logical** netlist, from `saveNetlist -excludeLeafCell` — appears after the next P&R run |
| `<enc>/pnr/<design>_WC.sdf` | post-route delays, worst-case view |
| `<enc>/gate_sim/gate_tb.sv` | gate-level testbench, with the reference model inside it |
| `<enc>/gate_sim/make_sim_netlist.py` | derives a simulatable netlist from the LVS one |
| `<enc>/extraction/quantus.cmd` | extraction setup; produces `<design>.dspf` |
| `<enc>/spectre/<design>_tb.scs` | Spectre testbench: models, cells, DSPF, supplies, DUT, `tran` |
| `<enc>/spectre/gen_stimulus.py` | vector file → PWL stimulus + the matching gate-level slice |
| `<enc>/spectre/sample_outputs.py` | raw file → sampled outputs, checked against the reference model |
| `<enc>/spectre/measure_power.py` | raw file → charge, energy, average power |
| `<enc>/spectre/py` | runs the Python tools with the Cadence library path out of the way |

---

## Quick reference

Swap `dwa` for `tree` throughout — same scripts, same flags.

```bash
./dwa/run_flow.sh
```

```bash
cd dwa/gate_sim && ./run_xcelium.sh --batch --no-waves --vectors ../spectre/outputs/slice.txt --cycles 2000 --out ./outputs/slice_gate.txt
```

```bash
cd dwa/extraction && ./run_quantus.sh
```

```bash
cd dwa/spectre && ./run_spectre.sh --extracted --count 2000
```

```bash
cd dwa/gate_sim && ./run_all_vectors.sh
```

Every flag, with worked examples for each step, is in that step's own README:
**[syn](dwa/syn/README.md)** · **[pnr](dwa/pnr/README.md)** ·
**[gate_sim](dwa/gate_sim/README.md)** · **[extraction](dwa/extraction/README.md)** ·
**[spectre](dwa/spectre/README.md)** — and the same files under `tree/`.

---

## The flow, step by step

Simulation forks after P&R, and the two branches never read each other's
netlist:

```
syn/ ──► pnr/ ─┬─► gate_sim/     .sim.v  +  library Verilog  +  _WC.sdf
               │                 Xcelium: cells as behavioural models,
               │                 interconnect delay from the SDF
               │
               └─► extraction/ ──► spectre/
                                 .dspf  +  transistor models
                                 cells as transistors, parasitics solved
```

`gate_sim` is **post-P&R** with post-route SDF timing; `spectre` is
**post-extraction** at transistor level.


### 1. RTL simulation

Needs Icarus Verilog and GTKWave. From `dwa/syn/` or `tree/syn/`:

```bash
sh compile_and_run.sh
```

Compiles the sources in `filelist`, runs the testbench, writes
`encoder_tb.vcd` and opens it. The manual equivalent:

```bash
iverilog -o compiled -c filelist && vvp compiled && gtkwave encoder_tb.vcd encoder_tb.gtkw
```

A top-level bench drives both encoders with the same deterministic random
sequence, checks every level 0–8 is covered, checks DWA against an independent
rotate-left model, and checks the tree/DWA output permutation:

```bash
cd combined_sim && ./compile_and_run.sh
```

### 2. Synthesis

Needs Design Compiler. From `dwa/syn/` or `tree/syn/`:

```bash
dc_shell -f run_dc.tcl
```

Writes `<design>.out.v` and area, power, timing and clock-gating reports
under `log/`.

### 3. Place and route

Needs Innovus. From `dwa/pnr/` or `tree/pnr/`:

```bash
innovus -no_gui -files innovus.tcl
```

Writes the post-route netlists, `_WC.sdf` / `_BC.sdf`, the DEF, and the
`<design>.post_route.{summary,power,timing}.rpt` reports.

**Or do synthesis and P&R together** — this copies the synthesis output into
`pnr/netlist/` for you and writes `flow_results.txt`:

```bash
./dwa/run_flow.sh
```

### 4. Gate-level simulation — post-P&R

Needs Xcelium. Elaborates the post-route netlist against the library's Verilog
cell models and back-annotates `../pnr/<design>_WC.sdf`, so interconnect delay is
real and cell behaviour comes from the models.

```bash
cd dwa/gate_sim && ./run_xcelium.sh --batch --no-waves --vectors ../../testvectors/dsm_outvec_test_250_1.txt --cycles 1000000
```

Two things to know before the first run:

- **`--cycles` is effectively required.** `gate_tb.sv` caps `max_cycles` at 128
  even when you give it a million-line vector file, so without it you simulate
  128 samples and get a PASS.
- **The netlist it runs is not `<design>.pnr.v`.** That one is the LVS netlist and
  will not elaborate; the script derives a logical netlist into `sim_netlist/`
  first. See `<enc>/gate_sim/README.md`.

All four vector files, one Xcelium run each, as a single shell-agnostic
command:

```bash
cd dwa/gate_sim && ./run_all_vectors.sh
```

Details and the full option table: **[dwa/gate_sim/README.md](dwa/gate_sim/README.md)**,
**[tree/gate_sim/README.md](tree/gate_sim/README.md)**.

### 5. RC extraction

Needs Quantus. Copies the routed DEF out of `pnr/`, extracts, and patches the
DSPF's bus delimiters from `[]` to `<>` for Spectre:

```bash
cd dwa/extraction && ./run_quantus.sh
```

The DSPF is the only handoff out of this directory. See
**[dwa/extraction/README.md](dwa/extraction/README.md)**.

### 6. Spectre simulation — post-extraction

Needs Spectre. Generates stimulus, patches the DSPF, simulates, samples the
outputs against the reference model, and measures power. `--extracted` swaps in
the foundry's StarRC per-cell netlists so the cell interiors carry parasitics
too — without it the DSPF has none, because Quantus was handed a LEF abstract.

```bash
cd dwa/spectre && ./run_spectre.sh --extracted --count 2000
```

Expect about an hour for 2000 samples. Each run overwrites the last one's
outputs.

Details, the full option table, corners and the power methodology:
**[dwa/spectre/README.md](dwa/spectre/README.md)**,
**[tree/spectre/README.md](tree/spectre/README.md)**.

### 7. Cross-check the two engines

`run_spectre.sh` prints the matching gate-level command when it finishes, with
the clock already filled in. Run it, then:

```bash
diff dwa/gate_sim/outputs/slice_gate.txt dwa/spectre/outputs/dwa_encoder_spectre_outputs.txt
```

Nothing printed means the extracted layout and the gate-level netlist agree
sample for sample. The two only line up if both ran with the same
`--clock-ns` and `--cycles-per-vector`; both default to 1 ns and 1.

---

## A note on power numbers

Three different numbers get called "power" in this repository and they are not
interchangeable:

| source | conditions | what it is |
|---|---|---|
| `syn/log/*_power.rep` | library models, assumed activity | pre-layout estimate |
| `pnr/*.post_route.power.rpt` | 0.72 V SSG 125 °C, 0.2 assumed activity | vectorless post-route estimate |
| `spectre/` + `measure_power.py` | 0.8 V `tt_post`, real vectors | measured from supply charge |

The Innovus reports use default activity unless an activity file is supplied,
and the vectorless model sees no glitching. The Spectre number is measured on
real modulator vectors but has unloaded outputs and ideal supplies, so it is a
lower bound on cell power and excludes whatever the DAC elements cost.

Always state which one you are quoting, at what corner, and at what clock.
