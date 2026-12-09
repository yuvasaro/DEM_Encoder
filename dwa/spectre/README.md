# Post-layout Spectre simulation — dwa_encoder

Drives the Quantus-extracted netlist with the same DAC-level vectors the
gate-level flow uses, samples `therm_out` on the same clock edges, and checks it
against the DWA reference model.

## Run

```sh
./run_spectre.sh                                      # 200 samples, 0.8 V,
                                                      # 1 clock per sample
./run_spectre.sh --vectors ../../testvectors/dsm_outvec_test_2500_1.txt
./run_spectre.sh --start 250000 --count 500           # a window further in
./run_spectre.sh --vdd 0.72 --section ssg_post        # SSG corner
./run_spectre.sh --extracted --count 2000             # the measurement run
./run_spectre.sh --sample-only                        # re-read the last raw
                                                      # file: checks AND power
```

`run_spectre.sh` patches the DSPF, generates the stimulus, keeps the transient
stop time in step with it, runs Spectre, and samples the result. Nothing in here
needs to be edited by hand for an ordinary run.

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
| `--dspf PATH` | `../extraction/dwa_encoder.dspf` | a different extracted netlist |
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
./py sample_outputs.py ./psf/dwa_encoder.raw --vectors outputs/slice.txt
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

To redo just the sampling on the raw file from the last run, without
re-simulating:

```sh
./run_spectre.sh --sample-only
```

## Files

| file | role |
|---|---|
| `prep_cell_netlist.py` | strips the device subcircuits the PDK models already define, and reports parameter mismatches |
| `patch_dspf.py` | reorders cell pins into library order, ties the floating well pins to VSS, audits |
| `check_port_order.py` | compares the DSPF's pin order against the library's, cell by cell |
| `gen_stimulus.py` | vector file → `stimulus.scs` PWL sources, plus the matching slice for the gate-level run |
| `dwa_encoder_tb.scs` | the testbench: models, library cells, DSPF, supplies, DUT, `tran` |
| `sample_outputs.py` | raw file → `# cycle input_level therm_in therm_out`, checked against the reference model |
| `measure_power.py` | raw file → charge, energy and average power, from the supply current the testbench already saves |
| `gen_extracted_cells.py` | builds the cell netlist from the library's extracted `.spx` cells, with a port-order guard |
| `run_spectre.sh` | the whole sequence |
| `py` | launches the Python tools with the Cadence library path out of the way |
| `inspect_dspf.sh` | what a DSPF contains; useful after a re-extraction |
| `stimulus.scs`, `outputs/` | generated — not hand-edited |

## The cell netlist needs preparing

`gf22nsdllogl20hdl116a.lvs` is written for Calibre, which wants every device
subcircuit defined in the one file. So it defines `tdndsx` and `reopnpcres` —
which the PDK models define too. Spectre treats a redefinition as fatal:

```
ERROR (SFE-3): Cannot create subcircuit definition `tdndsx' because a
subcircuit with the same name has already been defined in line `110' of
.../Models/Spectre/models/./././tdndsx.scs
```

`prep_cell_netlist.py` writes `cells.prepped.lvs`: the same file with the
colliding definitions removed and every `HDBLVT20_*` cell untouched. The
collisions are *found* by scanning the PDK model tree, not hard-coded, so a PDK
or library update that adds another one is handled without editing anything.
References to the dropped names are kept — the PDK supplies the definitions.

The output is deliberately **not** named `.scs`. Spectre picks a netlist
language per file and treats that extension as "Spectre language" whatever the
including file set `simulator lang` to, so every `.subckt` in it fails with
SFE-679. The generated file keeps the `.lvs` extension and declares
`simulator lang=spice` on its own first line, so neither the name nor the
include context can get it wrong.

It also reports where the `.lvs` passes a device parameter the PDK subcircuit
does not declare:

```
  parameters the PDK does not declare (Spectre will warn SFE-103 ...):
    lvtnfet: passed cpp  | declared l, nf, w
```

That is a **warning, not an error** — Spectre drops the value and uses its own
default. `cpp` is the contacted poly pitch, 116 nm for this library (the
`116a` in its name). If the PDK's `lvtnfet` defaults to a different pitch, the
layout-dependent effects are being modelled for the wrong geometry and the
delays will be off by a systematic amount. Check what the default is:

```sh
grep -rn 'subckt lvtnfet' /tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/Models/Spectre/models/
```

If it isn't 116 nm, the library and the model wrapper are a version mismatch and
that is worth raising before trusting any absolute timing number out of this
flow.

`run_spectre.sh` rebuilds `cells.prepped.lvs` only when the library or the
script is newer, so the scan does not run every time.

## The DSPF needs patching

Two faults, both fatal, both of which let the simulation run to completion and
produce flat outputs rather than erroring.

### 1. Cell pin order

Quantus writes each instance's connections in the order it got the pins from
the **LEF**. Spectre binds a subcircuit call **positionally** against the
`.subckt` line in the library netlist. For this library those orders disagree:

```
DSPF     A1  A2  B1    B2    VNW_N VPW_P VDD VSS X
library  VDD VSS VPW_P VNW_N X     A1    A2  B1  B2
```

Confirmed against the real library on 29 Nov: **all 18 cell types, all 70
instances**. The library puts the supplies first, then the output, then the
inputs; Quantus writes inputs first and the output last. Nothing lines up.

So the cell's `VDD` port receives a logic input, `A1` receives VSS, and the
output port is driven by the well node. The design sits dead at a few hundred
microvolts with ~0.45 mA flowing through the back-gates. Nothing warns you —
the subcircuit call has the right number of arguments, and Spectre has no way
to know the names were meant to line up.

This is not specific to this design. Any DEF-based Quantus DSPF simulated
against this library's `.lvs` has it.

The DSPF names every connection after its pin (`U71:A1`), so the correct order
can be *rebuilt* rather than guessed. `patch_dspf.py --lib <library.lvs>` does
exactly that, and prints the before/after order for every cell type it moved.
`--lib` is required for this reason; `check_port_order.py` reports the
comparison on its own if you want to see it first.

### 2. Floating wells

Quantus writes every cell's `VNW_N` and `VPW_P` as a dangling per-instance
node:

```
XU71 U71:A1 U71:A2 U71:VNW_N U71:VPW_P VDD VSS U71:X HDBLVT20_AOI22_0P5
```

Those nodes appear nowhere else in the file — no net record, no R, no C. The
pins are `physical_connection : device_layer` in the Liberty, so they are never
routed; the `TAPSS` strap makes the connection in silicon, which is also why
Calibre was happy. Handed to Spectre unpatched, all 140 bulk terminals float and
the run either aborts for want of a DC path to ground or returns nonsense.

`patch_dspf.py` rewrites them to VSS — what the silicon does — into a separate
file, leaving the Quantus output untouched. It then re-reads its own output and
reports any instance pin that still connects to nothing, so a future
re-extraction that changes something shows up immediately.

### If the outputs come out flat

`sample_outputs.py` prints a per-node activity summary whenever the comparison
fails (or on `--report`): min, max and transition count for everything saved.
Inputs switching but outputs not means the stimulus is fine and the fault is
inside the DUT — pin order first.

## What the 23 Nov extraction contains

- 20 ports: `clk reset therm_in<7:0> therm_out<7:0> VDD VSS`, MSB first
- `BUSBIT <>`, so the subcircuit's own ports are `therm_in<7>`, not
  `therm_in[7]`

  Those angle brackets stay *inside* the subcircuit. Spectre's native language
  rejects `<` and `>` in an identifier — only the SPICE-mode sections accept
  them, which is why the DSPF parses but a `save therm_out<0>` does not. The
  testbench therefore connects plainly-named nodes, `tin7..tin0` and
  `tout7..tout0`, to those ports. Binding is positional, so the names out here
  are free; the order is what has to be right.
- 70 `X` instances — exactly the 70 logic cells in `dwa_encoder.pnr.v`; the 273
  decap, filler, tap and endcap instances are correctly absent
- 1555 R, 1383 C, **all on signal nets**

That last point is a real limit: there is not one parasitic on VDD or VSS, so
the supplies in the testbench are ideal and this run says nothing about IR drop
or supply-coupled jitter. Use the PGV / EM-IR flow in `dwa/pnr_v2/em_ir` for
that.

## Power

The testbench has saved the supply branch current all along — `save Vvdd:p` is
the last line of `dwa_encoder_tb.scs` — so a transient you have already paid
for holds the data. `measure_power.py` reads it, and `run_spectre.sh` now calls
it at the end of every run. To get a number out of the last run without
re-simulating:

```bash
./run_spectre.sh --sample-only
```

It integrates the current over the vector window with the trapezoid rule on the
simulator's own time points, and reports charge, energy, average power, mean
and peak current, and a quiescent-current floor. The window starts at the first
vector and ends at the last, so the three reset cycles and the operating-point
solution are excluded — both draw current that is not representative.
`--per-sample` additionally writes per-sample energy and a mean-energy-by-input
-level table, which is the thing to look at across the backoff sweep: a DWA
encoder's activity depends on the input level, so the `_100` vectors should
come out markedly cheaper than the `_1` ones.

### Reporting rate

The stimulus clock defaults to **1 ns** — `CLK_PERIOD_NS` in
`gen_stimulus.py`, matching `set clock_cycle 1` in
`../pnr/constraints/dwa_encoder.sdc`, which the design closes post-route with
0.230 ns of slack. At the default the measurement is already at the design
clock, so no projection is involved.

`--clock-ns 10` is still a useful relaxed run. There the testbench exercises
the part at a tenth of its rate, and `measure_power.py` reports twice: as
measured, and projected to the design clock. The projection separates the two
terms first, because only one of them scales:

```
P(f) = (E_sample - P_leak x T_sample) x f_sample + P_leak
```

Multiplying the total by ten instead would inflate the leakage term tenfold.
`--target-clock-ns` changes the target, `0` skips the projection.

The projection assumes dynamic energy per sample does not depend on the rate.
That is exact for charging and discharging capacitance. Short-circuit energy is
set by input slew and glitch energy by path-delay imbalance, so neither depends
much on the period either — but a measured number still beats a projected one,
which is why 1 ns is the default now.

**Quote fJ per sample.** It is the rate-free figure; µW is meaningless without
saying at what clock.

### Running at the design clock

`--clock-ns` sets the stimulus clock, and everything downstream follows it:
the stimulus, the `tran stop`, the sampling instant and the power window. It
**defaults to 1**, so an ordinary run already measures at 1 GHz rather than
projecting to it:

```sh
./run_spectre.sh --extracted --count 2000
```

That is also the *cheaper* run — 2000 samples is 2040 ns of transient instead
of 20040, so roughly an hour against nine. `--clock-ns 10` gives the old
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

If you move off the default, pass the same value to the gate-level run or the
two files will not line up; `run_spectre.sh` prints the matching
`run_xcelium.sh --clock-ns` command at the end of every run.

A 1 ns run is a different claim from a 10 ns one. At 10 ns everything settles
long before it is sampled, so a pass says the logic is right. At 1 ns, with
0.230 ns of post-route slack, a pass says the logic is right *and* the
extracted layout meets timing at the rate it was synthesised for — which STA
asserts from library models but no transistor-level run has yet confirmed.

### Measured at 1 GHz

2000 samples of `dsm_outvec_test_250_1`, extracted cells, `tt_post`, 25 °C,
0.8 V, **1 ns clock**, one clock per sample — so this is measured at the design
rate, not projected to it.

| | |
|---|---|
| **energy per sample** | **44.860 fJ** |
| dynamic energy per sample | 44.645 fJ |
| **average power at 1 GHz** | **44.86 µW** |
| leakage | 0.2149 µW, 0.48 % |

The leakage figure is `quiescent()`'s per-period current minimum, and at a 1 ns
period the current never decays to the leakage floor inside one cycle, so it is
a much looser upper bound here than at 10 ns. At under half a percent of the
total it changes nothing.

44.860 fJ over 70 logic cells is 0.64 fJ per cell per clock.

#### Energy depends on the pointer increment, not the level

| level | `inc` | n | mean energy (fJ) | `shift` flops toggling |
|---|---|---|---|---|
| 1 | 1 | 60 | 56.803 | 1.75 |
| 2 | 2 | 248 | 44.205 | 1.50 |
| 3 | 3 | 421 | 52.984 | 1.75 |
| 4 | 4 | 529 | **28.374** | **1.00** |
| 5 | 5 | 448 | 51.129 | 1.75 |
| 6 | 6 | 234 | 49.688 | 1.50 |
| 7 | 7 | 58 | 58.875 | 1.75 |
| 8 | 0 | 2 | 42.259 | 0 (n=2, meaningless) |

Level 4 costs half what level 7 does while turning on four elements instead of
seven. `shift` is 3 bits and `inc` is the level, so `inc = 4` sets bit 2 and
can never disturb bits 0–1: one flop toggles, no carry propagates into the
adder's low bits. Every odd `inc` averages 1.75 toggling flops. The three
cheapest increments are exactly the even ones and the four dearest exactly the
odd ones, with no crossover — the measured energies track that column and not
the element count.

This holds *because the outputs are unloaded*. With no load on `therm_out`,
flipping output bits is nearly free and the pointer arithmetic dominates. Add
the DAC load and a term proportional to output Hamming distance appears on
top, which would push level 4 back up — consecutive level-4 samples rotate
`00001111` by four and invert all eight outputs.

Against `report_power`'s 21.4 µW at 0.72 V SSG 125 °C with an assumed 0.2
activity: scaling by V² gives 26.4 µW, and the remaining 1.7× is activity. The
DWA's shift register toggles about 0.5 per flop per clock on this stream,
roughly 2.5× what the tool assumed, and the vectorless model sees no glitching
at all. The directions agree, which is as much as that comparison can give.

### Cost of `--extracted`

| | ideal cells | extracted cells |
|---|---|---|
| R + C elements | 2,938 | 117,175 |
| nodes | — | 21,810 |
| 200 samples | 6.9 min | 1 h 51 min |

33 s per sample, 16× the ideal-cell run. 1000 samples is 9.3 h, and all four
vectors at 1000 samples is about 37 h. Spectre suggests `++aps` itself, the run
is single-threaded (CPU ≈ elapsed), and `errpreset=conservative` is flagged as
a slowdown — so `++aps +mt` and `errpreset=moderate` are worth trying before
committing to a long sweep. The full million-sample stream is 385 days and is
the gate-level run's job, not this one.

### What the number does not include

Each of these biases it the same way — downward — so treat the result as a
lower bound on cell power:

- **The outputs are unloaded.** `tout7..tout0` drive nothing here, so the
  charge that would go into the next stage's input capacitance is absent. How
  much this matters depends entirely on what the encoder actually drives.
- **The supplies are ideal.** Quantus extracted signal nets only; there is not
  one R or C on VDD or VSS, and `Vvdd`/`Vvss` are ideal sources. Supply-network
  loss and IR drop are not in here at all — that is what the Voltus flow in
  `dwa/pnr_v2/em_ir` is for.
- **Cell-internal parasitics are missing** unless you pass `--extracted`.
  See *Cell interiors* below — this one is fixable without extracting
  anything.

And the corner matters more for power than for function: the default
`tt_post` at 25 °C is a much lower-leakage condition than the SSG 0.72 V 125 °C
library the Innovus `report_power` run used. Those two numbers are not
comparable. For a worst-case figure, `--section ssg_post --vdd 0.72`.

### Cell interiors

The design DSPF holds inter-cell routing only, and not because of a setting:
`dwa/extraction/quantus.cmd` reads

```
input_db -type def -lef_file_list { ... gf22nsdllogl20hdl116a.lef }
```

A LEF abstract is a cell boundary, pin shapes and routing blockages. It has no
geometry inside a cell, so Quantus could not have extracted intra-cell
parasitics even in principle. The cell interiors then come from
`gf22nsdllogl20hdl116a.lvs`, the LVS reference netlist: ideal transistors
joined by ideal wires. And `_post` tells the models not to add their own
estimates, so inside each cell there is no parasitic R or C from either source
— only what the device model computes for itself.

There is nothing to extract, because the foundry already did it. The library
ships per-cell StarRC netlists, one per cell per corner:

```
.../6.01a/netlists/extracted/{fdsoitt,fdsoiff,fdsoiss}/HDBLVT20_<cell>.spx
```

Each `.spx` is a DSPF 1.3 wrapped in a `.subckt` whose port list is the same as
the `.lvs` one — verified, which is why the patched DSPF stays valid unchanged.
`dwa/virtuoso/hdb_lvt20_fdsoitt_all.scs` is an existing wrapper that includes
all 1463 of them; the flow instead includes only the 18 types this design uses.

```bash
./run_spectre.sh --extracted
```

The RC corner follows `--section`: `tt*` → `fdsoitt`, `ss*` → `fdsoiss`,
`ff*` → `fdsoiff`, so the device and parasitic corners cannot be mixed by
accident. `--extracted-dir` overrides it.

`gen_extracted_cells.py` **refuses to write** if any `.spx` port order differs
from the `.lvs` order that `patch_dspf.py` just bound the instances against. A
positional bind against the wrong order is the failure that made every output
read `00000000`, and it produces no error of its own — so it is checked rather
than assumed, every run.

Expect this to matter more for delay than for power: dynamic power is dominated
by device gate capacitance and inter-cell routing, both of which were already
in there. It is `--extracted` that makes a *timing* claim defensible.

### Cross-check against Innovus

`dwa/pnr/dwa_encoder.post_route.power.rpt` reports 21.4 µW, but read its header
before quoting it:

```
*       User-Defined Activity : N.A.
*       Activity File: N.A.
*       Sequential Element Activity: 0.200000
*       Primary Input Activity: 0.200000
```

No activity file — Innovus assumed 20 % switching on every net. For this design
that assumption is the whole question rather than a detail, since the encoder's
activity is set by the input signal amplitude. The same is true of the
`tree_encoder` report (25.7 µW), so the two cannot be compared with each other
either.

To replace the assumption with measurement, dump a VCD from the gate-level run
and feed it back:

```bash
../gate_sim/run_xcelium.sh --batch --vectors ../../testvectors/dsm_outvec_test_250_1.txt \
    --cycles 100000
```

then in Innovus, against the post-route database:

```tcl
read_activity_file -format VCD -scope gate_tb/dut waves/dwa_gate.vcd
report_power -outfile dwa_encoder.vcd_power.rpt
```

That is the practical way to cover 100 k–1 M samples and to get the per-cell
and leakage breakdown; Spectre is the way to confirm that the number it gives
is right. Use them together rather than choosing.

## Area

Spectre cannot tell you anything about area — it has no geometry. The numbers
come from Innovus `summaryReport`, already in the repo:

| | dwa_encoder | tree_encoder |
|---|---|---|
| logic cells | 70 | 38 |
| **standard-cell area, logic only** | **30.568 µm²** | **25.307 µm²** |
| standard-cell area, incl. physical | 102.061 µm² | 86.193 µm² |
| core area | 102.061 µm² | 86.193 µm² |
| chip area | 231.796 µm² | 207.501 µm² |
| core density, physical cells excluded | 29.95 % | 29.36 % |
| cell rows | 13 | 12 |
| physical instances | 273 | 231 |

From `dwa/pnr/dwa_encoder.post_route.summary.rpt` and
`tree/pnr/tree_encoder.post_route.summary.rpt`.

**Quote the logic-only row.** Both floorplans now carry the same physical
infrastructure — taps, endcaps, fillers and decaps, each filled to 100 %
effective utilisation — so the other rows are comparable too, but they are
dominated by that overhead rather than by the logic.

The tree is the *smaller* design on logic area, 17 % below the DWA, because
each switching block passes its upper bits through as bare wire and only ever
computes the LSB. It is nonetheless the more expensive one to run: see
*Power* above. Seven sequencing flops against the DWA's three is where that
goes.

## Vector length

`testvectors/*.txt` hold 1,000,000 samples each. At 20 ns per sample — the
old `--cycles-per-vector 2` rate — that is 20 ms of transient on a netlist with ~2900 parasitic elements — weeks of CPU,
not hours. So:

- **Spectre** runs a window (`--start` / `--count`). Its job is confirming the
  extracted timing on representative data.

  Measured on this design: **200 samples took 413 s**, about 9.8 ns of
  transient per second of CPU at `errpreset=conservative`, 207 MB peak.

  | window | transient | wall clock |
  |---|---|---|
  | 200 | 4 µs | 7 min |
  | 2,000 | 40 µs | ~1.1 h |
  | 20,000 | 400 µs | ~11 h |
  | 1,000,000 | 20 ms | ~24 days |

  Drop `errpreset` to `moderate` before going past a few thousand.
- **Gate level** runs the whole stream. With the SDF annotated it carries the
  post-layout delays and handles 1,000,000 cycles, which is where spectral
  analysis of the DEM belongs.

`run_spectre.sh` writes the exact window it simulated to `outputs/slice.txt`, so
the gate-level run can be given the identical samples:

```sh
../gate_sim/run_xcelium.sh --batch --no-waves \
    --vectors outputs/slice.txt --cycles 200 \
    --out outputs/slice_gate.txt
diff outputs/slice_gate.txt outputs/dwa_encoder_spectre_outputs.txt
```

`--cycles` is not optional there: `gate_tb.sv` caps `max_cycles` at 128 even
when a vector file is supplied.

## One sample per clock, or two

`--cycles-per-vector` **defaults to 1**: one modulator sample per clock, the
pointer advancing by `inc` and staying there. That is the DWA algorithm's real
rate. `gate_tb.sv` takes `+cycles_per_vector` and defaults to the same, so the
Spectre and gate-level runs stay directly diffable.

`--cycles-per-vector 2` holds each input across **two** rising edges, so the
shift register advances twice per sample. That is what `gate_tb.sv` did before
the plusarg existed, and it is self-consistent — the reference model advances
twice too — but the pointer then moves `2*inc`, and every level where that is
`0 mod 8` lands back where it started. On an 8-wide DWA that is levels 4 and 8,
and it is why the 29 Nov run put them at 44 and 54 fJ against 72–92 fJ for
every other level. Pass it only to reproduce an old run; `measure_power.py`
flags the affected levels when you do.

## Timing contract

```
clock period T (--clk-period-ns, default 1 ns), starting low:
  rising edges at T/2, 3T/2 ...      falling edges at T, 2T, 3T ...
reset high from t=0, released on the 3rd falling edge (3T)
sample k drives therm_in from (4 + k)T, held T      (--cycles-per-vector 1)
therm_out sampled 0.05T before the next falling edge, i.e. at (4.95 + k)T
  at --cycles-per-vector 2 the stride is 2T, the sampling offset unchanged
therm_in[i] = (level > i)
```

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
warns if `--section` is given something without the `_post` suffix.

### A caveat on `_post` here

`_post` assumes the netlist carries *all* the extracted parasitics. This one
does not: Quantus ran on DEF + LEF, so it extracted the **inter-cell routing
only**. The cells themselves come from `gf22nsdllogl20hdl116a.lvs`, which is a
schematic-level LVS netlist with no intra-cell parasitics at all. So cell-
internal delay is optimistic — the routing is modelled, the inside of each gate
is not.

**It does ship them**, under `netlists/extracted/<corner>/`, so this gap is
closed by `--extracted` rather than by a new extraction — see *Cell interiors*
above. Without that flag, treat the Spectre numbers as a check on the routing
RC against the SDF rather than as timing signoff; signoff stays with the
Liberty data, which was characterised from these same extracted cells.
