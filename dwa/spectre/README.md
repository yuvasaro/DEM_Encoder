# Post-layout Spectre simulation — dwa_encoder

Drives the Quantus-extracted netlist with the same DAC-level vectors the
gate-level flow uses, samples `therm_out` on the same clock edges, and checks it
against the DWA reference model.

## Run

```sh
./run_spectre.sh                                      # 200 samples, 0.8 V
./run_spectre.sh --vectors ../../testvectors/dsm_outvec_test_2500_1.txt
./run_spectre.sh --start 250000 --count 500           # a window further in
./run_spectre.sh --vdd 0.72                           # SSG corner voltage
```

`run_spectre.sh` patches the DSPF, generates the stimulus, keeps the transient
stop time in step with it, runs Spectre, and samples the result. Nothing in here
needs to be edited by hand for an ordinary run.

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

## Vector length

`testvectors/*.txt` hold 1,000,000 samples each. At 20 ns per sample that is
20 ms of transient on a netlist with ~2900 parasitic elements — weeks of CPU,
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

`gate_tb.sv`'s `apply_and_sample` does `@(negedge)` set, `@(negedge)` sample,
which holds each input across **two** rising edges — so the shift register
advances twice per sample. That is self-consistent, because its reference model
advances the same way, but it is not the DWA algorithm's real behaviour.

`--cycles-per-vector` defaults to 2 so the Spectre and gate-level runs stay
comparable as they are today. For a modulator output stream the correct rate is
`--cycles-per-vector 1`, and `gate_tb.sv` needs the matching change before the
two can be diffed again.

## Timing contract

```
10 ns clock, starting low   rising  edges at 5, 15, 25 ... ns
                            falling edges at 10, 20, 30 ... ns
reset high from t=0, released on the 3rd falling edge (30 ns)
sample k drives therm_in from 40 + 20k ns, held 20 ns
therm_out sampled at 49.5 + 20k ns  (0.5 ns before the next falling edge)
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

If the library ships an extracted cell netlist, including that instead closes
the gap. Worth a look:

```sh
ls /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/netlists/
```

Until then, treat the Spectre numbers as a check on the routing RC against the
SDF, not as an absolute timing signoff — signoff stays with the Liberty data,
which was characterised from the vendor's own extracted cells.
