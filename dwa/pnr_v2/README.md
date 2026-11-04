# dwa_encoder PnR (pnr_v2)

Adapted from a 3 GHz GF22FDX DSP example flow (`DAC_prdig_top_wrapper`). Run it
with:

```sh
innovus -no_gui -files script_innovus.tcl
```

`script_innovus.tcl` sources four scripts in order: init, floorplan, powerplan,
pnr. Everything else in this directory is either a dependency of those four or
unused.

Each file I rewrote has its unmodified example version saved beside it as
`*.example-orig`, so you can diff to see exactly what changed.

## Scripts this flow uses

| File | State | Notes |
|---|---|---|
| `script_innovus.tcl` | unchanged | the driver |
| `setup.tcl` | **rewritten** | LVT library paths, dwa interface, cell-discovery helpers |
| `mmmc_setup_innovus.tcl` | **rewritten** | 2 LVT corners, reads `constraints/dwa_encoder.sdc` |
| `script_innovus_init.tcl` | **rewritten** | SOCV off, aging derates off, both with reasons inline |
| `script_innovus_floorplan.tcl` | **rewritten** | 450 lines of DSP pin/guide logic replaced with ~50 |
| `script_innovus_powerplan.tcl` | **rewritten** | well-bias fix, design-scale stripes, LVT endcap/tap cells |
| `script_innovus_pnr.tcl` | **rewritten** | library-discovered cell lists, DSP IO scripts removed |
| `script_innovus_outputs.tcl` | **new** | reports, verification, GDS/DEF/SDF/netlist — re-runnable on its own |
| `script_innovus_resume_outputs.tcl` | **new** | restores a checkpoint and runs just the outputs stage |
| `constraints/dwa_encoder.sdc` | unchanged | 1 ns period, 0.2 ns IO delay, reset false-pathed |
| `report_timing_debug.tcl` | unchanged | generic, works on any design |
| `netlist/dwa_encoder.v` | unchanged | identical to `../pnr/netlist/dwa_encoder.v` |

## The three things that would have stopped it immediately

1. **Wrong library.** The example read the ULVT library
   (`20hd/hdl/ulvt`, `gf22nsdvlogl20hdl116a`, cells `HDBSLT20_*`). This netlist
   is `HDBLVT20_*`, which is the LVT library (`20hd/hdl/lvt`,
   `gf22nsdllogl20hdl116a`). `init_design` fails on unresolved cells.
2. **A missing LEF.** `setup.tcl` listed
   `9M_2Mx_5Cx_1Jx_1Ox_LB_cts_NDR.lef`, which is not in this directory.
   Dropped, along with the `cts_2w2s` non-default rule and the clock shielding
   that depended on it.
3. **The floorplan aborts.** Every placement guide in the example floorplan
   ends in `exit 1` when its instance pattern matches nothing, and none of
   them (MNC coefficient rows, CC_update, CC_multiplier, DEM in_prev) exist in
   this design.

## The well-bias bug, again

The example powerplan had:

```tcl
globalNetConnect VSS -inst * -override -pin VNW_N -type pgpin
globalNetConnect VSS -inst * -override -pin VPW_P -type pgpin
```

Both FDSOI back-gate wells on VSS. `VNW_N` is the N-well under the NMOS devices
in this flip-well library and must go to **VDD**. This is the same bug that
blocked LVS on the `pnr/` flow, and it is fixed here. If you adapt any other
script from that example project, check this first.

## Cell names are discovered, not hardcoded

The two libraries use different drive-strength suffixes — `HDBSLT20_BUF_S_8`
and `HDBSLT20_FILL128` in the example versus forms like `HDBLVT20_INV_0P75`
and `HDBLVT20_FILL_8` here. Rather than guess, `setup.tcl` provides
`lib_cells_matching`, `lib_cells_required` and `lib_cells_all_exist`, and the
CTS buffer/inverter, hold-delay, fill and decap lists are built from whatever
the loaded library actually contains. A missing cell produces a named error
instead of a confusing downstream failure.

The one list still spelled out by hand is the endcap set in
`script_innovus_powerplan.tcl`, because `setEndCapMode` needs each corner and
edge position assigned individually. It is existence-checked before use. If it
reports a missing cell, list the real names in Innovus with:

```
get_db base_cells HDBLVT20_CAP*
```

and correct `endcap_spec`.

## What this run produces

In this directory:

- `dwa_encoder.gds2`, `dwa_encoder.lef`
- `dwa_encoder.pnr.v`, `dwa_encoder.pnr.phys.v`
- `dwa_encoder.def` — feeds `../extraction/run_quantus.sh`
- `dwa_encoder_WC.sdf`, `dwa_encoder_BC.sdf` — feed `../gate_sim/run_xcelium.sh`
- `chkpoint_innovus*` design checkpoints

Under `reports/`:

- `reports/pnr/` — area, power, timing, summary, DRC, antenna, connectivity,
  power-via, global-net, decap
- `reports/timing/<step>/` — per-view, per-path-group timing at place, postcts,
  postroute and fill

Note the DEF and SDF land here, not in `../pnr/`. `../extraction/run_quantus.sh`
copies from `../pnr/dwa_encoder.def`, so point it at this directory (or copy the
DEF across) when you want to extract this version.

## Resuming after a failed report

Place, CTS, route and fill end with `saveDesign chkpoint_innovus_fill`, and
everything after that lives in `script_innovus_outputs.tcl`. If a report or
verification step fails, you do not need to repeat the run:

```sh
innovus -no_gui -files script_innovus_resume_outputs.tcl
```

That restores `chkpoint_innovus_fill.enc.dat` and runs reports, verification
and output generation only. Point `resume_checkpoint` at
`chkpoint_innovus_postroute.enc.dat` instead if fill is the part you need to
redo.

Every report and verification command in the outputs stage is wrapped so it
cannot abort the run before the GDS, DEF, netlist and SDF are written. Check
the reports themselves rather than the exit status. Two specific traps that
already bit this flow:

- The run ends on `optDesign -postRoute -hold`, which leaves the session in
  **hold** analysis mode. `report_constraint -drv_violation_type` is then
  ignored with TCLCMD-1106, and `report_timing` reports early paths. The
  outputs script sets `setAnalysisMode -checkType setup` first.
- `reportDeCap` errors unless decap cells were registered with
  `addDeCapCellCandidates`. This flow does not register them — that command
  needs a per-cell capacitance in pF and the example's values are SLVT numbers
  that are wrong for the LVT decaps. Decap usage shows up in the summary
  report instead.

## Hard gates

The flow stops rather than carrying a broken database forward:

- unplaced ports after pin assignment
- VSS `CUTSPACING` violations after powerplan (special-route geometry that
  signal `ecoRoute` cannot repair later)
- missing M1-M2 PG vias after powerplan
- missing endcap or tap cells in the library

DRC repair after fill retries `ecoRoute -fix_drc` up to twice per stage, and
hold optimization runs last so that setup opt and fill cannot re-open short
hold paths.

## Unused in this flow

Present in the directory, not sourced by `script_innovus.tcl`, and all written
against the DSP design:

- **Genus synthesis:** `script_genus.tcl`, `constraints_nS_pF_genus.tcl`,
  `ban_scan_flops_genus.tcl`, `report_*_genus.tcl`, `test_merge_attr_genus.tcl`.
  This project synthesizes with Design Compiler in `../syn/`.
- **DSP interface characterization:** `constraints_nS_pF.tcl`,
  `sweep_io_windows.tcl`, `report_io_debug.tcl`, `report_io_per_view.tcl`,
  `report_io_timing.tcl`. All depend on `get_sync_input_names` /
  `get_async_input_names` and the `i_ports_*` / `i_FDF_inputs_*` port contract.
- **Aging derates:** `apply_timing_derates.tcl`,
  `gf22nsdvlogl20hdl116a_AG2_Derate_Values.csv`. ULVT library at 0.9 V nominal;
  this design is LVT at 0.8 V. Every corner lookup would miss silently.
- **Signoff:** `script_innovus_signoff.tcl`, `signoff_setup.tcl`,
  `SIGNOFF_FLOW.md`, `SIGNOFF_RESULTS.md`, `phy_ver/`, `pex_sta/`, `em_ir/`,
  `Makefile`. A full GF reference-flow signoff kit (Calibre DRC/LVS/fill,
  Quantus PEX plus Tempus STA, Voltus EM/IR). Worth coming back to for the
  Calibre LVS runset in `phy_ver/scripts/calibre_lvs.csh` and
  `phy_ver/scripts/v2lvs.tcl`, which are close to what this project needs for
  LVS closure — but they are not part of the PnR run.
- **Other:** `no_merge_reset_tree.tcl`, `report_timing_debug_genus.tcl`,
  `scripts_gen_designrev_layerprops.py`,
  `22FDSOI_..._designrev.layerprops`, `.viaViol.15924.rpt`,
  `constraints/dwa_encoder.ccopt` (written by the `pnr/` flow; names views `WC`
  and `BC` and mode `CON`, which do not exist here — the clock tree spec is
  generated fresh instead).

## Before the first run

Two things I could not verify from outside the EDA environment:

1. **Liberty paths.** `setup.tcl` points `worst_timing_lib` and
   `best_timing_lib` at `/home/ysaravanan/lib/*.lib`, which is where the
   working `pnr/` flow reads them. Confirm those files are there, or switch to
   the PDK's own liberty directory — keeping the SSG 0.72 V / 125 C and
   FFG 0.88 V / -40 C corners.
2. **Floorplan size.** `core_width`/`core_height` are 15 um, matching the
   DRC-clean `pnr/` run, but this power mesh is heavier. If `addRing`,
   `addStripe` or `sroute` complains about room, raise both together.
