# DWA place and route

Innovus scripts, the synthesised netlist, and everything P&R produces: the two
post-route netlists, the SDF, the DEF, the GDS, and the reports.

## Run

```sh
innovus -no_gui -files innovus.tcl
```

No options. `innovus.tcl` is nine `source` lines and an `exit`; it expects
`netlist/dwa_encoder.v` to be in place, which `../run_flow.sh` does for you when it
runs synthesis first:

```sh
../run_flow.sh
```

## The flow, in the order `innovus.tcl` sources it

| script | what it does |
|---|---|
| `loadDesignTech.tcl` | libraries, LEF, QRC tech files, MMMC views, `setDesignMode -process 22` |
| `initialFloorplan.tcl` | core area, PG rings and stripes, PG pins, well taps, endcaps |
| `pinPlacement.tcl` | fixed I/O pins: inputs left, outputs right, M3 |
| `placement.tcl` | timing-driven `place_opt_design` |
| `clock.tcl` | CCOpt clock tree, `clock_opt_design`, post-CTS hold fixing |
| `dcap.tcl` | decap cells, then fillers |
| `route.tcl` | NanoRoute with SI and timing driven, then `extractRC -engine postRoute` |
| `reportDesign.tcl` | `verifyGeometry`, `verifyConnectivity`, timing, power, summary |
| `outputGen.tcl` | GDS, LEF abstract, DEF, and the two netlists |

Each stage saves a database — `floorplan.enc`, `placement.enc`, `cts.enc` — so
a failed run can be restarted part way through.

## Corners

| | library | used for |
|---|---|---|
| worst | `SSG_0P72V_..._125C.lib` | setup, and the `WC_VIEW` power report and SDF |
| best | `FFG_0P88V_..._M40C.lib` | hold, and the `BC_VIEW` SDF |
| RC `Cmax` | QRC `FuncCmax`, 125 C | worst-case interconnect |
| RC `Cmin` | QRC `FuncCmin`, -40 C | best-case interconnect |

The timing libraries are read from `/home/ysaravanan/lib`, not from the PDK
tree. The QRC tech files are the same ones `../extraction/quantus.cmd` uses, so
the SDF delays and the DSPF come from a consistent RC model.

## This is a flip-well library

NMOS bulk is `VNW_N` and PMOS bulk is `VPW_P`, and both sit at VSS.
`HDBLVT20_TAPSS` straps them in silicon; the pins are
`physical_connection : device_layer` with nothing routable, so no amount of
`globalNetConnect` will tie them. `initialFloorplan.tcl` places the taps with
`addWellTap -cellInterval 30 -checkerBoard`. A floorplan without TAPSS has
nothing biasing the wells at all — nothing in `reportDesign.tcl` checks for
this, so look at the cell census if a run looks wrong.

## Two post-route netlists, and they are not interchangeable

`outputGen.tcl` writes both:

| file | written by | use it for |
|---|---|---|
| `dwa_encoder.pnr.v` | `saveNetlist -phys` | **LVS only** |
| `dwa_encoder.sim.v` | `saveNetlist -excludeLeafCell` | **simulation only** |

The `-phys` netlist instantiates the physical-only cells — TAPSS, FILLs, DCAPs,
boundary CAPs — whose Verilog model is an empty module with no ports, and
`../run_flow.sh` then adds `VDD`/`VSS`/`VNW_N`/`VPW_P` to every instance so
v2lvs emits the bulk connections LVS wants. Elaborating it gives one
`*E,CUVPOM` error per pin per physical instance. `../gate_sim/` derives a
logical netlist for itself if `dwa_encoder.sim.v` is not there yet.

## Outputs

| file | what it is |
|---|---|
| `dwa_encoder.pnr.v` | post-route LVS netlist |
| `dwa_encoder.sim.v` | post-route logical netlist, after a run that included the current `outputGen.tcl` |
| `dwa_encoder_WC.sdf`, `dwa_encoder_BC.sdf` | post-route delays, worst and best view |
| `dwa_encoder_WC.lib`, `dwa_encoder_BC.lib` | extracted timing models |
| `dwa_encoder.def` | routed DEF — the input to `../extraction/` |
| `dwa_encoder.gds2` | layout, merged with the cell GDS |
| `dwa_encoder.lef` | LEF abstract |
| `dwa_encoder.post_route.summary.rpt` | area and cell census |
| `dwa_encoder.post_route.timing.rpt` | 5 worst paths — currently **0.230 ns** of slack at 1 ns |
| `dwa_encoder.post_route.power.rpt` | `report_power` at SSG 0.72 V 125 C, assumed 0.2 activity |
| `dwa_encoder.drc.rpt` | from an earlier run — `reportDesign.tcl` calls bare `verifyGeometry`, so the current script writes DRC to the log, not to a file |

Current area: **30.57 um2 of logic, 102.06 um2 of standard cells**.

## Design-specific details

Input pins are `therm_in[7:0]`, placed on the left edge; `therm_out[7:0]` on the right.
The design has 3 (`HDBLVT20_FDPHQ_1`, with an EN pin) sequencing flops. Floorplan offsets, PG pin coordinates
and the decap cell list differ from `../../tree/pnr/` — they were tuned per
design, so do not copy one over the other wholesale.

## A note on the power report

`report_power` here is **vectorless**, with `Sequential Element Activity: 0.2`
assumed and no activity file. It sees no glitching. For power on real modulator
vectors, see `../spectre/`.

## `whatIsAt.tcl`

A debugging helper — reports what occupies a given coordinate. Source it inside
an interactive Innovus session with the design loaded.
