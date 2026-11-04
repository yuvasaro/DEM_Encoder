# Signoff flow targets and scripts

This document explains what each post-PnR Makefile target does in
`my_script_3GHz_v19_signoff` (same targets exist under `smoke/`).

For measured DRC/LVS/PEX/STA/IR/EM numbers from completed runs, see
[SIGNOFF_RESULTS.md](SIGNOFF_RESULTS.md).

Environment (csh/tcsh):

```csh
cd <repo>
source ./setup.cshrc
cd my_script_3GHz_v19_signoff
```

```mermaid
flowchart TD
  signoff[signoff Innovus]
  fill[fill Calibre]
  signoff --> fill
  fill --> drc[drc Calibre]
  fill --> lvs[lvs Calibre]
  fill --> final_gds[final_gds lite]
  fill --> pex[pex Quantus]
  pex --> sta[sta Tempus AG2 PBA]
  pex --> ir[ir Voltus]
  ir --> em[em Voltus]
```

Shared config: [`signoff_setup.tcl`](signoff_setup.tcl) (PDK paths, stack
`9M_2Mx_5Cx_1Jx_1Ox_LB`, fill option `OPTION11_…`, filler/decap cells,
`GFVAR_*` including `GFVAR_STA_PBA` and `GFVAR_EMIR_*`). Design name comes
from `setup.tcl` (`rtl_top`). AG2 aging: [`apply_timing_derates.tcl`](apply_timing_derates.tcl).

---

## `make signoff`

**Purpose:** Take a finished Innovus database, refresh decap/filler, run an
in-tool signoff timing report, and **export** physical/logical handoff files
for Calibre and Quantus.

**Does not depend on `make pnr`**, so a completed checkpoint can be restored
without re-running place-and-route.

| | |
|--|--|
| **Tool** | Innovus (`innovus -files script_innovus_signoff.tcl`) |
| **Driver** | [`script_innovus_signoff.tcl`](script_innovus_signoff.tcl) |
| **Config** | `setup.tcl` + `signoff_setup.tcl` |

### What the script does

1. Resolve restore DB: `$signoff_restore_db` → prefer `$signoff_restore_db.dat`.
   - Production default: `chkpoint_innovus_ecofix` (DRC-clean eco4).
   - Smoke default: `chkpoint_innovus`.
2. `restoreDesign`, then clean empty modules / dangling ports.
3. Delete existing fillers; re-insert decap (`addDeCap`) and fillers
   (`HDBSLT20_FILL*` / `HDBSLT20_DCAP_V4_*` from `signoff_setup.tcl`).
4. Optional Pegasus in-design metal fill — **off** by default
   (`GFVAR_PEGASUS_FILL false`); Calibre fill is the intended path.
5. `timeDesign -signoff` (setup + hold) into `reports/signoff/`.
6. Export under `export2signoff/`:
   - `def/<design>.routed.def.gz`
   - `gds/<design>.routed.gds.gz` (merged with stdcell GDS)
   - `verilog/<design>.routed.v`
   - `lvs/<design>.routed.lvs.v` (physical netlist for LVS)
7. Copy GDS/Verilog/LVS netlist into `phy_ver/design_data/` for Calibre.
8. Quick Innovus checks: power via, PG short, `verify_drc`.
9. `saveDesign chkpoint_innovus_signoff`.

### Key outputs

- `export2signoff/{def,gds,verilog,lvs}/`
- `reports/signoff/`
- `chkpoint_innovus_signoff(.dat)`

---

## `make fill`

**Purpose:** Insert **foundry metal fill** (density) with Calibre FILLGEN so
downstream DRC/LVS/PEX see a filled layout.

Depends on `signoff` (needs exported GDS).

| | |
|--|--|
| **Tool** | Calibre FILLGEN |
| **Driver** | [`phy_ver/scripts/run_fill.csh`](phy_ver/scripts/run_fill.csh) |
| **Makefile** | `phy_ver/scripts/Makefile_signoff` target `fill` |

### What the scripts do

`run_fill.csh` → `make -f Makefile_signoff fill`, which:

1. **`calibre_stdcell_merge`** — merge design GDS with stdcell GDS
   ([`calibre_stdcell_merge.tcl`](phy_ver/scripts/calibre_stdcell_merge.tcl)).
2. **`calibre_fill`** — generate env via
   [`gen_calibre_fillenv.tcl`](phy_ver/scripts/gen_calibre_fillenv.tcl), then
   run [`calibre_fill.csh`](phy_ver/scripts/calibre_fill.csh) with fill option
   `OPTION11_9M_2Mx_5Cx_1Jx_1Ox_LB_SELECT`.

### Key outputs

- `phy_ver/run_stdcell_merge/<design>_stdcell_merged.gds.gz`
- `phy_ver/run_fill/<design>.fill.gds` (and merged fill GDS)
- Path also referenced as `GFVAR_METAL_FILL_FILE` for Quantus

---

## `make drc`

**Purpose:** Run **foundry Calibre DRC** on the DP-colored, filled layout
(geometry vs GF rule deck).

Depends on `fill`.

| | |
|--|--|
| **Tool** | Calibre DRC |
| **Driver** | [`phy_ver/scripts/run_drc.csh`](phy_ver/scripts/run_drc.csh) |
| **Deck** | `$PDK/DRC/Calibre/cmos22fdsoi.drc.cal` |

### What the scripts do

`Makefile_signoff` target `drc` chain:

1. Stdcell merge + fill (if not already present after clean).
2. **`calibre_decomp_dp_merge`** — double-patterning color / decomp, then merge
   colored layers into filled GDS ([`calibre_decomp.csh`](phy_ver/scripts/calibre_decomp.csh),
   [`merge_dp_gds.tcl`](phy_ver/scripts/merge_dp_gds.tcl)).
3. **`calibre_drc`** — env from [`gen_calibre_drcenv.tcl`](phy_ver/scripts/gen_calibre_drcenv.tcl),
   run [`calibre_drc.csh`](phy_ver/scripts/calibre_drc.csh).

`GFVAR_CALIBRE_AUTO_RULES` is `NO` (consumer-style; not automotive G1/G2).

### Key outputs

- `phy_ver/run_decomp_dp_merge/<design>.final.gds.gz`
- `phy_ver/run_drc/<design>.drc.report`
- `phy_ver/run_drc/<design>.drc.ascii` and `results/*.rdb`

A non-zero result count means rule hits to triage; the scripts still exit 0 if
Calibre completed.

---

## `make lvs`

**Purpose:** Compare **layout vs schematic** (extracted devices vs LVS netlist
+ stdcell SPICE).

Depends on `fill` (same filled / DP-merged database path as DRC).

| | |
|--|--|
| **Tool** | Calibre LVS (+ v2lvs) |
| **Driver** | [`phy_ver/scripts/run_lvs.csh`](phy_ver/scripts/run_lvs.csh) |
| **Deck** | `$PDK/LVS/Calibre/cmos22fdsoi.lvs.cal` |

### What the scripts do

1. Stdcell merge + fill + DP merge (as needed).
2. **`calibre_v2lvs`** — convert Innovus LVS Verilog to SPICE with stdcell
   `.lvs` includes ([`v2lvs.tcl`](phy_ver/scripts/v2lvs.tcl)).
3. **`calibre_lvs`** — env from [`gen_calibre_lvsenv.tcl`](phy_ver/scripts/gen_calibre_lvsenv.tcl),
   run [`calibre_lvs.csh`](phy_ver/scripts/calibre_lvs.csh).

Source netlist: `phy_ver/design_data/verilog/<design>.routed.lvs.v`
(staged at signoff).

### Key outputs

- `phy_ver/run_v2lvs/<design>.v2lvs.net`
- `phy_ver/run_lvs/<design>.lvs.report` — look for `CORRECT` / `INCORRECT`
  on top cell `DAC_prdig_top`

---

## `make pex`

**Purpose:** **Parasitic extraction** (R/C) with Quantus for STA corners,
including metal-fill geometries when fill GDS exists.

Depends on `fill`.

| | |
|--|--|
| **Tool** | Cadence Quantus |
| **Driver** | [`pex_sta/run_pex.csh`](pex_sta/run_pex.csh) |
| **Cmd gen** | [`pex_sta/scripts/gen_quantus_cmd.tcl`](pex_sta/scripts/gen_quantus_cmd.tcl) |

### What the scripts do

1. Stage DEF (and Verilog) from `../export2signoff/` into `pex_sta/design_data/`.
2. `gen_quantus_cmd.tcl` builds `FF/QUANTUS/quantus.cmd` with:
   - LEFs from `setup.tcl` `init_lef_file`
   - QRC tech: `FuncRCmax` / `FuncRCmin` / `nominal` under
     `$PDK/PEX/QRC/9M_…_LBthick`
   - Optional fill GDS + gdsfill layer map
   - SPEF output subtype **extended** (PLUS-style)
3. Run `quantus -lic_queue 3600 -cmd FF/QUANTUS/quantus.cmd`.

### Key outputs

- `pex_sta/design_data/spef/<design>_FuncRCmax_125.spef`
- `pex_sta/design_data/spef/<design>_FuncRCmin_-40.spef`
- `pex_sta/design_data/spef/<design>_nominal_25.spef`

---

## `make sta`

**Purpose:** **Signoff-style static timing** in Tempus using the Innovus
signoff session plus Quantus SPEF (SI on).

Depends on `pex`.

| | |
|--|--|
| **Tool** | Cadence Tempus |
| **Driver** | [`pex_sta/run_sta.csh`](pex_sta/run_sta.csh) |
| **Tcl** | [`pex_sta/scripts/run_tempus.tcl`](pex_sta/scripts/run_tempus.tcl) |

### What the scripts do

1. Stage routed Verilog if needed.
2. Tempus `read_design` of `chkpoint_innovus_signoff.dat` (fallback:
   ecofix / innovus DB).
3. `read_spef -extended` onto `rc_slow` / `rc_fast` / `rc_nominal`
   (mapped from FuncRCmax / FuncRCmin / nominal).
4. Source `apply_timing_derates.tcl` (AG2 aging on SSG/FFG).
5. `update_timing -full`, then **GBA** setup/hold reports + analysis summary.
6. If `GFVAR_STA_PBA` is `true`, write PBA reports via
   `report_timing -retime path_slew_propagation -retime_mode path`
   (SSV231; not `timing_analysis_type path_based`).

MMMC views are the **implementation** three-view set (same family as
`mmmc_setup_innovus.tcl`), not the full GF automotive signoff view matrix.

### Key outputs

- `reports/pex_sta/<design>_setup.rpt` (GBA)
- `reports/pex_sta/<design>_hold.rpt`
- `reports/pex_sta/<design>_summary.rpt`
- `reports/pex_sta/<design>_pba_setup.rpt` (PBA, when enabled)
- `reports/pex_sta/<design>_pba_hold.rpt`
- `reports/pex_sta/<design>_pba_summary.rpt`

---

## `make pgv`

**Purpose:** Build a **design-scoped stdcell Power Grid Library** for Voltus
(SSV231 requires `-power_grid_library`).

Depends on `signoff` (uses `output_innovus_phys.v` / export netlist for masters).

| | |
|--|--|
| **Tool** | Cadence Voltus |
| **Driver** | [`em_ir/run_pgv.csh`](em_ir/run_pgv.csh) |
| **Tcl** | [`em_ir/scripts/gen_pgv.tcl`](em_ir/scripts/gen_pgv.tcl) |

### Key outputs

- `em_ir/pgv_ssg_0p81_125/`
- `em_ir/pgv_ready.tcl`

---

## `make ir`

**Purpose:** **Static IR (voltage drop)** via Cadence Voltus using the Innovus
signoff DB, default static activity, Quantus SPEF, and PGV from `make pgv`.
Report-only (no PG ECO).

Depends on `signoff`, `pex`, and `pgv`.

| | |
|--|--|
| **Tool** | Cadence Voltus (`SSV231`) |
| **Driver** | [`em_ir/run_ir.csh`](em_ir/run_ir.csh) |
| **Tcl** | [`em_ir/scripts/run_voltus_ir.tcl`](em_ir/scripts/run_voltus_ir.tcl) |

### What the scripts do

1. `read_design` signoff (or ecofix / innovus) checkpoint.
2. `read_spef -rc_corner rc_slow` for FuncRCmax SPEF when present.
3. Default switching activity (`-input_activity` / `-seq_activity` / `-period 0.330`) + static `report_power`.
4. `set_rail_analysis_mode -method static -accuracy xd -lef_map … -power_grid_library …`.
5. `analyze_rail VDD -type net -output em_ir/results_ir/`.
6. `report_power_rail_results -plot ir` into `reports/em_ir/`.

### Key outputs

- `reports/em_ir/<design>_static_power.rpt`
- `reports/em_ir/<design>_ir_voltage_summary.rpt`
- `em_ir/results_ir/` (raw Voltus rail results)

---

## `make em`

**Purpose:** **Power EM + signal AC-limit EM** via Voltus, report-only
(`GFVAR_PNR_EM_FIX` remains false — no auto route fix).

Depends on `ir` (shared PGV / activity assumptions).

| | |
|--|--|
| **Tool** | Cadence Voltus |
| **Driver** | [`em_ir/run_em.csh`](em_ir/run_em.csh) |
| **Tcl** | [`em_ir/scripts/run_voltus_em.tcl`](em_ir/scripts/run_voltus_em.tcl) |

### What the scripts do

1. Same DB / SPEF / activity / PGV setup as IR.
2. Rail mode with avg/peak/rms EM + ICT models; `analyze_rail VDD -type net`.
3. `report_power_rail_results` jrms/jpeak plots; `verify_AC_limit`.
4. Reports under `reports/em_ir/` and `em_ir/results_em/`.

### Key outputs

- `reports/em_ir/<design>_power_em_*.rpt`
- `reports/em_ir/<design>_signal_em_aclimit.rpt`
- `em_ir/results_em/`

---

## `make final_gds`

**Purpose:** Rebuild the **physical-verification package** in one shot:
stdcell merge → fill → DP merge → v2lvs → DRC → LVS (no MAS/PM).

Depends on `fill` at the Makefile level, but
[`run_final_gds_lite.csh`](phy_ver/scripts/run_final_gds_lite.csh) runs
`clean_all` then the full Calibre chain again.

| | |
|--|--|
| **Tool** | Calibre (same as fill/drc/lvs) |
| **Driver** | `phy_ver/scripts/run_final_gds_lite.csh` |

Skips `calibre_mas` / `calibre_pm` (present in GF `signoff_gds` but not used
here). Full GF `run_final_gds.csh` would add those.

### Key outputs

Same as fill + drc + lvs under `phy_ver/run_*`.

---

## Related targets

| Target | Role |
|--------|------|
| `make syn` / `make pnr` | Genus + Innovus implementation (AG2 aging applied) |
| `make pgv` | Design-scoped Voltus PGV for IR/EM |
| `make ir` / `make em` | Voltus static IR + EM report-only |
| `make all` | syn → pnr → signoff → fill → drc → lvs → pex → sta → ir → em → final_gds |
| `make clean` | Remove checkpoints, exports, phy_ver `run_*`, pex SPEF/reports, em_ir results/PGV |

---

## Limits and caveats

- Not tape-out-ready: MMMC libs/views are implementation corners, not the
  full GF 116cpp automotive signoff template.
- AG2 aging applies to SSG/FFG only; TT/`dc_nominal` skipped.
- Tempus PBA enabled (`GFVAR_STA_PBA true`); GBA reports still written first.
- In-design Pegasus fill/DRC disabled; metal fill is Calibre-only.
- Voltus IR/EM are report-only (no `GFVAR_PNR_EM_FIX`); FuSa not included.
- A green script exit means the tool chain ran; still inspect DRC result
  counts and LVS `CORRECT`/`INCORRECT` on the top cell.
- Large SPEF/GDS/fill/Voltus run directories are local artifacts; git tracks scripts
  and selected Tempus reports.
