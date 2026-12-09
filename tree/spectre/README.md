# Post-layout Spectre simulation — tree_encoder

Drives the Quantus-extracted netlist with the same DAC-level vectors the
gate-level flow uses, samples `therm_out` on the same clock edges, and checks
all eight bits against the tree-encoder reference model.

This is `dwa/spectre` ported to `tree_encoder`. The flow, the corner handling,
the cell-netlist preparation and the DSPF patching are the same code.

It has now been run: see *Power* below. **Treat the first 1 ns results with
care** — they predate the fix to `gen_stimulus.py`, which was placing the
lead-in at a fixed 50 ns instead of scaling it with the clock, so the stimulus
and the sampling window were 45 samples apart. Any 1 ns run from before that
fix needs repeating.

## Upstream prerequisites

Three things have to happen upstream, in order, before a run here.

**1. Re-run P&R.** `tree/pnr` was last run on 16 June, before the DWA flow was
made LVS-clean, and that run placed **no `HDBLVT20_TAPSS` and no endcaps**.
TAPSS is what straps `VNW_N` and `VPW_P` to VSS in this flip-well library, and
it does it in the well region rather than on a routing layer — so a layout
without it has nothing biasing the wells at all. The June floorplan also had no
fillers and no top-level PG pins, and `route.tcl` carried a
`globalNetConnect VDD ... -pin VNW_N` that is backwards for a flip well on top
of being unroutable.

`tree/pnr/initialFloorplan.tcl`, `dcap.tcl`, `route.tcl`, `outputGen.tcl` and
`reportDesign.tcl` have been brought in line with `dwa/pnr`. `reportDesign.tcl`
now *fails* rather than warns if the design has no PG pins or no TAPSS, so a
repeat of the June result cannot slip through.

```sh
cd ../pnr && innovus -no_gui -files innovus.tcl
```

The PG-pin block in `initialFloorplan.tcl` places VDD and VSS on a real C2
stripe via `dbGet` instead of the hard-coded coordinates `dwa/pnr` uses, since
those belong to a different die. If `dbGet`'s attribute path has drifted in
your Innovus version it errors out loudly, and the comment above the block
gives the manual fallback.

**2. Extract.** `tree/extraction` is already set up for `tree_encoder`.

```sh
cd ../extraction && ./run_quantus.sh
```

**3. Check the port order.** The DUT is bound **positionally**, and the
`tree_encoder` DSPF's `.SUBCKT` port order has never been seen. `run_spectre.sh`
runs `check_tb_ports.py` on every run and stops if the order disagrees with the
`XDUT` line, printing the corrected line to paste in. The order the testbench
currently assumes is predicted from `tree/pnr/tree_encoder.pnr.v`:

```
clk reset bin_in<3:0> therm_out<7:0> VDD VSS
```

## Run

```sh
./run_spectre.sh                                      # 200 samples, 0.8 V,
                                                      # 1 clock per sample
./run_spectre.sh --vectors ../../testvectors/dsm_outvec_test_2500_1.txt
./run_spectre.sh --start 250000 --count 500           # a window further in
./run_spectre.sh --vdd 0.72 --section ssg_post        # SSG corner
./run_spectre.sh --extracted --count 2000             # the measurement run
./run_spectre.sh --extracted                          # cell interiors with
                                                      # parasitics too
./run_spectre.sh --sample-only                        # re-read the last raw
                                                      # file: checks AND power
```

`run_spectre.sh` patches the DSPF, checks the port order, generates the
stimulus, keeps the transient stop time in step with it, runs Spectre, samples
the result and measures the power. Nothing in here needs to be edited by hand
for an ordinary run.

## `run_spectre.sh` options

Defaults: `../../testvectors/dsm_outvec_test_250_1.txt`, samples 0–199, 0.8 V,
**1 ns clock**, `tt_post`, ideal cell interiors, DSPF from `../extraction/`.

| flag | default | meaning |
|---|---|---|
| `--vectors PATH` | `dsm_outvec_test_250_1.txt` | source vector file, one level 0–8 per line |
| `--start N` | 0 | skip this many samples |
| `--count M` | 200 | simulate this many |
| `--vdd V` | 0.8 | supply voltage; also sets the stimulus levels |
| `--clock-ns NS` | 1 | stimulus clock; the stop time, sampling instant and power window all follow it |
| `--target-clock-ns NS` | 1.0 | rate to project power to; `0` skips the projection |
| `--cycles-per-vector N` | 1 | clock periods each sample is held; 1 or 2 |
| `--section NAME` | `tt_post` | device corner in the model library |
| `--extracted` | off | foundry StarRC cell interiors instead of ideal cells |
| `--extracted-dir DIR` | from `--section` | a specific extracted-cell directory |
| `--extracted-root DIR` | PDK path | the root the corner directory is chosen from |
| `--dspf PATH` | `../extraction/tree_encoder.dspf` | a different extracted netlist |
| `--lib PATH` | PDK `.lvs` | library used to reorder the DSPF's cell pins |
| `--models-dir DIR` | PDK models | Spectre device models |
| `--sample-only` | off | re-read the last raw file; no re-simulation, so it is free |
| `-h`, `--help` | | print this script's header |

`--extracted` picks its RC corner from `--section`, so the device and
interconnect corners cannot be mixed by accident: `tt*` → `fdsoitt`,
`ss*` → `fdsoiss`, `ff*` → `fdsoiff`.

A 2000-sample run takes roughly an hour and overwrites the previous run's
`outputs/`. Copy them aside first if you want to keep both.

## Running the Python tools directly

Not `./sample_outputs.py ...` — use `./py`:

```sh
./py sample_outputs.py ./psf/tree_encoder.raw --vectors outputs/slice.txt
```

Sourcing the Cadence environment puts its own bundled `libpython` on
`LD_LIBRARY_PATH`, and the system `python3` then links against a mismatched one
and dies before running a line:

```
python3: symbol lookup error: python3: undefined symbol: _Py_LegacyLocaleDetected
```

A shebang cannot avoid this — the dynamic linker has already failed by the time
Python would start. `./py` clears the variable for the Python process only;
Spectre still needs it, so it is not cleared in your shell. `PYTHON=... ./py`
picks a different interpreter. `run_spectre.sh` goes through the same wrapper.

## Files

| file | role | vs `dwa/spectre` |
|---|---|---|
| `prep_cell_netlist.py` | strips the device subcircuits the PDK models already define, and reports parameter mismatches | identical |
| `patch_dspf.py` | reorders cell pins into library order, ties the floating well pins to VSS, audits | identical |
| `check_port_order.py` | compares the DSPF's pin order against the library's, cell by cell | identical |
| `gen_extracted_cells.py` | builds the cell netlist from the library's extracted `.spx` cells, with a port-order guard | identical |
| `py` | runs a Python tool with Cadence's `LD_LIBRARY_PATH` out of the way | identical |
| `inspect_dspf.sh` | quick look at a raw DSPF: ports, instance count, R/C totals | identical |
| `check_tb_ports.py` | DSPF `.SUBCKT` order vs the testbench's positional `XDUT` line | **new here** |
| `gen_stimulus.py` | vector file → `stimulus.scs` PWL sources, plus the matching slice for the gate-level run | `bin_in` extra-LSB code, 4 bits |
| `tree_encoder_tb.scs` | the testbench: models, library cells, DSPF, supplies, DUT, `tran` | 16-port DUT |
| `sample_outputs.py` | raw file → `# cycle input_level bin_in therm_out`, checked against the reference model | switching-block model |
| `measure_power.py` | raw file → charge, energy and average power, from the supply current the testbench already saves | per-level table keyed on flop movement |
| `run_spectre.sh` | the whole sequence | adds the port-order check |

The five "identical" files are byte-for-byte copies of `dwa/spectre`'s with the
design name substituted. A fix to one of them belongs in both.

## The reference model

`sample_outputs.py` implements
`tree/syn/verilog/{tree_encoder,switching_block,sequencing_logic}.v` directly:

```
bin_in[3:0] -> s3_1 -+-> s2_2 -+-> s1_4 -> therm_out[7:6]
                     |         +-> s1_3 -> therm_out[5:4]
                     +-> s2_1 -+-> s1_2 -> therm_out[3:2]
                               +-> s1_1 -> therm_out[1:0]
```

Seven switching blocks in three layers, one sequencing flop each. A block with
`k+1` input bits emits `k` on each output; its two low input bits decide
whether the count is odd, and the flop toggles on every odd count, steering the
odd element to the top half one sample and the bottom half the next.

Two things are easy to get wrong and both are load-bearing:

- **`bin_in` is an extra-LSB code, not plain binary.** The count the encoder
  sees is `a0 + a1 + 2*a2 + 4*a3`. Level 8 is `1111`; every lower level is
  `{level[2:0], 1'b0}`, which parks a 0 on `a0`. That spare LSB is what lets
  the top block split an odd count evenly.
- **All seven flops update on the same posedge**, from `odd` values computed
  *before* that edge. A block's `odd` depends on its input, which depends on an
  upstream flop, so a model that updates block by block as it walks down the
  tree gets a different answer — and still passes a popcount check.

Checked on 20 000 random samples at one clock per sample: popcount always
equals the level, all eight unit elements used within ±0.5 % of each other, and
8 distinct output codes per level. That is the DEM working.

### This is a stricter check than gate_tb's

`../gate_sim/gate_tb.sv` only checks `popcount(therm_out) == input_level` — that
the output is a thermometer code of the right weight. It does not check *which*
elements are selected, which is the half of a DEM encoder that does the work.
This flow compares all eight bits, so a sequencing flop that is stuck, or a
layer whose top/bottom outputs are swapped, is caught here. `sample_outputs.py`
reports both counts separately and says so when the ones-count is right but the
code is not.

## One sample per clock, or two

`--cycles-per-vector` **defaults to 1**: one modulator sample per clock.
`gate_tb.sv` takes `+cycles_per_vector` and defaults to the same, so the
Spectre and gate-level output files are directly diffable.

**`--cycles-per-vector 2` breaks this encoder, and quietly.** It holds each
sample across two rising edges, which is what `gate_tb.sv` did before the
plusarg existed. The top block's `odd` is `bin_in[1] ^ bin_in[0]`, which does
not depend on its own flop — so that flop toggles twice per sample and lands
back where it started. It never alternates. The top/bottom split stops
rotating and only four of the eight unit elements ever carry the odd code:

| | cpv = 1 | cpv = 2 |
|---|---|---|
| element usage over 20 000 random samples | 9966 … 10075 | 8804 … 11200 |
| distinct output codes per level | 8 | 4 |
| samples where `s3_1`'s flop moves | ~46 % | **0** |

A 25 % usage imbalance between the halves of the array is exactly the mismatch
error dynamic element matching exists to shape away. The popcount check passes
either way. `measure_power.py` reports which flops never moved over the window
and says what it means; `gen_stimulus.py` warns at generation time.

Pass `--cycles-per-vector 2` only to reproduce an old run.

## Power

`tree_encoder_tb.scs` ends with `save Vvdd:p`, so the supply branch current is
in every raw file and `measure_power.py` only has to read it. That means
`--sample-only` produces a power number from a transient already paid for, and
re-running the measurement costs nothing.

```sh
./run_spectre.sh --sample-only
```

### Running at the design clock

`--clock-ns` sets the stimulus clock, and everything downstream follows it:
the stimulus, the `tran stop`, the sampling instant and the power window.

It **defaults to 1**, so an ordinary run already measures at 1 GHz rather than
projecting to it:

```sh
./run_spectre.sh --extracted --count 2000
```

That is also the *cheaper* run — 2000 samples is 2060 ns of transient instead
of 20060, so roughly an hour against nine. `--clock-ns 10` gives the old
relaxed rate.

Two things move with the clock and one does not:

- The sampling margin is a fraction of the period (`SAMPLE_MARGIN_FRAC = 0.05`
  in `sample_outputs.py`, and the same constant in `gate_tb.sv`), so it is
  0.5 ns at 10 ns and 50 ps at 1 ns. Both files derive it the same way, which
  is what keeps the two output files diffable at any clock.
- The lead-in is counted in clock edges, so reset releases at `3 x clk` and
  the first vector lands at `4 x clk`.
- Clock rise and fall stay at `TRANS_NS = 0.02` ns. A driver's slew does not
  depend on the period, so this is deliberate — but at 1 ns it is 2% of the
  period rather than 0.2%, and at much shorter periods it would need thought.

Pass the same value to the gate-level run or the two files will not line up;
`run_spectre.sh` prints the matching `run_xcelium.sh --clock-ns` command at
the end of every run.

A 1 ns run is a different claim from a 10 ns one. At 10 ns everything settles
long before it is sampled, so a pass says the logic is right. At 1 ns, a pass says the logic is right *and* the
extracted layout meets timing at the rate it was synthesised for — which STA
asserts from library models but no transistor-level run has yet confirmed.

### Measured at 1 GHz

2000 samples of `dsm_outvec_test_250_1`, extracted cells, `tt_post`, 25 °C,
0.8 V, 1 ns clock, one clock per sample.

| | |
|---|---|
| **energy per sample** | **64.994 fJ** |
| dynamic energy per sample | 64.798 fJ |
| **average power at 1 GHz** | **64.99 µW** |
| leakage | 0.1957 µW, 0.30 % |

Against `dwa_encoder`'s 44.86 µW on the identical slice: the tree is **45 %
more expensive** while being 17 % smaller in logic area. The cost is seven
sequencing flops against the DWA's three — `report_power` puts 67.6 % of this
design's power in the sequential group, against 37.2 % for the DWA, and almost
all of it is flop internal power, which is spent on every clock edge whatever
the data does.

**These particular numbers need re-measuring.** The run that produced them
predates the fix to `gen_stimulus.py`, which was placing the lead-in at a fixed
50 ns rather than scaling it with the clock. At 1 ns that put the first vector
at 51 ns while the sampler and the power window looked at 6 ns — a 45-sample
offset. The average is diluted by about 2 % of dead time and the per-level
energy attribution is shifted by 45 rows, so the headline figure is close but
the breakdown is not usable. The `mean out dH` and `mean flops moved` columns
come from the model rather than the waveform and were never affected.

### Reporting rate

The stimulus clock defaults to **1 ns**, the SDC rate; it is `CLK_PERIOD_NS`
in `gen_stimulus.py` —
a choice, not a spec. The design is constrained at **1 ns**
(`set clock_cycle 1` in `../pnr/constraints/tree_encoder.sdc`), so the
testbench runs it at a tenth of the rate it was built for.

`measure_power.py` reports both: as measured, and projected to the design
clock. Leakage does not scale with frequency and dynamic energy does, so the
two are separated before scaling:

```
P(f) = (E_sample - P_leak x T_sample) x f_sample + P_leak
```

`--target-clock-ns` changes the target and `0` skips the projection. The
projection assumes energy per sample is rate independent — exact for
capacitive charge, approximate for short-circuit and glitch energy. **Quote fJ
per sample**, which carries across rates; µW means nothing without the clock.

`--per-sample` writes per-sample energy and a per-level table. In this encoder
the energy for a level is **not a property of the level alone**: the same level
lands on a different output code depending on which flop state it arrives at.
So the table reports mean output Hamming distance and mean number of flops
moved next to the energy, which is what makes the energy column readable.

### What the number does not include

Each of these biases it downward, so treat the result as a lower bound on cell
power:

- **The outputs are unloaded.** `tout7..tout0` drive nothing here, so the
  charge that would go into the unit-element switches is absent.
- **The supplies are ideal.** Quantus extracts signal nets only; there is not
  one R or C on VDD or VSS.
- **Cell-internal parasitics are missing** unless you pass `--extracted`.

And the corner matters more for power than for function: the default `tt_post`
at 25 °C is a much lower-leakage condition than the SSG 0.72 V 125 °C library
`report_power` uses, so those two numbers are not comparable. For a worst-case
figure, `--section ssg_post --vdd 0.72`.

### Cell interiors

`tree/extraction/quantus.cmd` reads `input_db -type def -lef_file_list { ... }`.
A LEF abstract is a cell boundary, pin shapes and routing blockages — it has no
geometry inside a cell, so Quantus could not extract intra-cell parasitics even
in principle. The interiors then come from the LVS reference netlist: ideal
transistors joined by ideal wires. And `_post` tells the models not to add
their own estimates, so there is no parasitic R or C inside a cell from either
source.

There is nothing to extract, because the foundry already did it:

```
.../6.01a/netlists/extracted/{fdsoitt,fdsoiff,fdsoiss}/HDBLVT20_<cell>.spx
```

```sh
./run_spectre.sh --extracted
```

The RC corner follows `--section`: `tt*` → `fdsoitt`, `ss*` → `fdsoiss`,
`ff*` → `fdsoiff`, so the device and parasitic corners cannot be mixed by
accident. `gen_extracted_cells.py` refuses to write if any `.spx` port order
differs from the `.lvs` order `patch_dspf.py` just bound against.

On `dwa_encoder` this cost 40× the parasitic elements and 16× the runtime
(33 s/sample against 2 s) and did not change the functional result. Expect the
same ratio here on a smaller design, and expect `--extracted` to matter more
for delay than for power.

## Area

Spectre has no geometry; the area numbers come from Innovus `summaryReport`.
**Do not compare `tree/pnr`'s June numbers against `dwa/pnr`'s** — see the Area
section of `dwa/spectre/README.md`. `dwa_encoder` carries 7 TAPSS, a 156-cell
endcap ring, 67 fillers and 43 decaps; the June `tree_encoder` run has 31
decaps and nothing else, so its core looks dense only because the overhead
`dwa_encoder` pays is absent rather than cheaper. The logic cell area —
38 cells, 25.307 µm² — is the one row that does compare. Re-running P&R with
the tap and filler steps will change everything except that row.

## The cell netlist needs preparing

Same as `dwa/spectre`, same code. `gf22nsdllogl20hdl116a.lvs` is written for
Calibre, which wants every device subcircuit in the one file, so it also
defines `tdndsx` and `reopnpcres` — which the PDK models define too, and
Spectre treats a redefinition as fatal `SFE-3`. `prep_cell_netlist.py` writes
`cells.prepped.lvs` with the collisions removed and every `HDBLVT20_*` cell
untouched, finding the collisions by scanning the PDK model tree rather than
from a hard-coded list.

The output is deliberately **not** named `.scs`: Spectre picks a netlist
language per file and treats that extension as Spectre language whatever the
including file set `simulator lang` to, and every `.subckt` then fails with
`SFE-679`.

## The DSPF needs patching

Two faults, both fatal, both of which let the simulation run to completion and
produce flat outputs rather than erroring. Both are properties of DEF-based
Quantus against this library, not of either design.

1. **Cell pin order.** Quantus writes each instance's connections in LEF order;
   Spectre binds positionally against the library's `.subckt` line. For this
   library those orders disagree on every cell type. `patch_dspf.py --lib` uses
   the DSPF's own `U25:A1`-style names to rebuild the right order.
2. **Floating wells.** `VNW_N` and `VPW_P` come out as dangling per-instance
   nodes, because those pins are `physical_connection : device_layer` and never
   get routed. `patch_dspf.py` ties them to VSS — what TAPSS does in silicon —
   and then re-reads its own output to report anything still floating.

If the outputs come out flat, `sample_outputs.py` prints a per-node activity
summary (min, max, transition count for everything saved). Inputs switching but
outputs not means the stimulus is fine and the fault is inside the DUT — pin
order first, then the `XDUT` port order.

## Timing contract

```
clock period T (--clk-period-ns, default 1 ns), starting low:
  rising edges at T/2, 3T/2 ...      falling edges at T, 2T, 3T ...
reset high from t=0, released on the 3rd falling edge (3T)
two idle clock periods follow, matching gate_tb.sv's repeat (2) @(negedge clk)
sample k drives bin_in from (6 + k)T, held T       (--cycles-per-vector 1)
therm_out sampled 0.05T before the next falling edge, i.e. at (6.95 + k)T
  at --cycles-per-vector 2 the stride is 2T, the sampling offset unchanged
bin_in = extra-LSB code of the level: a0 + a1 + 2*a2 + 4*a3
```

Note the 60 ns, not `dwa/spectre`'s 40 ns: `tree/gate_sim/gate_tb.sv` idles two
clock periods after releasing reset and this flow matches it, so the two output
files line up sample for sample.

## Vector length

`testvectors/*.txt` hold 1,000,000 samples each — 10 ms of transient at one
clock per sample, which is not feasible post-layout. Spectre runs a window
(`--start` / `--count`); the gate-level run covers the whole stream with the
SDF annotated, which is where spectral analysis of the DEM belongs.

`run_spectre.sh` writes the exact window it simulated to `outputs/slice.txt`:

```sh
../gate_sim/run_xcelium.sh --batch --no-waves \
    --vectors outputs/slice.txt --cycles 200 --cycles-per-vector 1 \
    --out outputs/slice_gate.txt
diff outputs/slice_gate.txt outputs/tree_encoder_spectre_outputs.txt
```

`--cycles` is not optional there: `gate_tb.sv` caps `max_cycles` at 128 even
when a vector file is supplied.

## Corners

`--vdd` sets both the supplies and the stimulus levels; `--section` sets the
model corner. 0.8 V is nominal, and 0.72 V / 0.88 V match the SSG and FFG
timing libs:

```sh
./run_spectre.sh --section tt_post                 # nominal (default)
./run_spectre.sh --section ssg_post --vdd 0.72     # slow
./run_spectre.sh --section ffg_post --vdd 0.88     # fast
```

### Why the sections end in `_post`

Every corner in `design_wrapper.lib.scs` comes in four flavours, and the suffix
is about **extraction, not process**:

| suffix | meaning |
|---|---|
| `_post` | the netlist already carries extracted parasitics, so the model leaves them out |
| `_pre` | no extraction, so the model adds its own estimates |
| `_preRonly` | extraction gave C but not R — model adds R |
| `_preConly` | extraction gave R but not C — model adds C |

With a DSPF, `_pre` double-counts and `_post` is correct. `run_spectre.sh`
warns if `--section` is given something without the `_post` suffix. The caveat
is the same one `dwa/spectre/README.md` spells out: `_post` assumes the netlist
carries *all* the parasitics, and without `--extracted` the cell interiors have
none from either source.
