# Signoff run results

Measured numbers from verified flows in `my_script_3GHz_v19_signoff`.
See [SIGNOFF_FLOW.md](SIGNOFF_FLOW.md) for target descriptions and
[DRC_AVOIDANCE.md](DRC_AVOIDANCE.md) for the GRVx / LVS root-cause fix.

## v19 delta (scripts)

Copied from v18, then added AG2 / Tempus PBA / Voltus IR+EM. After the first
smoke bring-up, **PBA and Voltus Tcl were corrected for SSV231** (2026-07-29):

- PBA: `report_timing -retime path_slew_propagation` (not illegal
  `timing_analysis_type path_based`)
- Voltus: `-lef_map`, `analyze_rail <net> -type net|domain`, required PGV via
  `make pgv`, activity flags `-seq_activity`
- AG2: tool detect via `syn_generic` so Tempus/Innovus wrappers still apply

## Smoke (`test`, 1-flop) — 2026-07-29

| Step | Result |
|------|--------|
| Genus + AG2 | OK (SSG/FFG applied; TT skipped) |
| Innovus DRC | clean (eco4 skipped) |
| Calibre DRC TOTAL | **0** |
| Calibre LVS | **CORRECT** |
| Quantus SPEF | FuncRCmax/125, FuncRCmin/−40, nominal/25 |
| Tempus GBA | setup slack ≥ ~28 ps; hold positive |
| Tempus PBA | **fixed in scripts** — re-run `make sta` for `*_pba_*.rpt` |
| Voltus IR/EM | **fixed in scripts** — re-run `make pgv ir em` |

Note: an earlier hung `make all` / Innovus PnR was killed before the script fixes;
prefer a clean `make sta` / `make pgv ir em` on the existing signoff DB.

## Production PEX STA (`DAC_prdig_top_wrapper`) — 2026-10-02

Tempus GBA `reports/pex_sta/DAC_prdig_top_wrapper_summary.rpt` (yosemite, 19:27).
Slack is WNS. TNS and violating-endpoint counts are from the same summary.
Clean views are omitted by `report_analysis_summary`; path reports confirm MET.

### view_slow setup (GBA)

| Group | WNS | TNS | #VIO | Worst path |
|-------|-----|-----|------|------------|
| reg2reg | **−50 ps** | −77.625 ns | 4462 | `sreset_pipe_r_reg[1]` → `dds_2_phase_sub_lut2_reg[1][3]` recovery (top 100 paths are recovery) |
| reg2out | **−269 ps** | −32.654 ns | 188 | `MDAC_1b_delay_q_reg[34][0]` → `o_dig_prdig_1b_dac_in_main_msb[29]` |
| in2reg | **+12 ps** | 0 | 0 | recovery on `sreset_pipe_r` |

### view_slow setup (PBA)

| Group | WNS | TNS | #VIO |
|-------|-----|-----|------|
| reg2reg | −50 ps | −76.471 ns | 4351 |
| reg2out | −268 ps | −32.510 ns | 188 |

### Other views (GBA)

| Check | View | reg2reg | reg2out | in2reg |
|-------|------|---------|---------|--------|
| setup | nominal | +50 ps | **−29 ps** (TNS −0.470 ns, 30) | +94 ps |
| setup | fast | +52 ps | +62 ps | +118 ps |
| hold | slow | +24 ps | +274 ps | **−3 ps** (TNS −6 ps, 2; `i_sreset_n` → `DDS_dither_enable`) |
| hold | nominal | +12 ps | +129 ps | +15 ps |
| hold | fast | **−3 ps** (TNS −6 ps, 3; DEM sk chain → `sk_chain_muxed_regs`) | +58 ps | +11 ps |

```csh
source ./setup.cshrc
cd my_script_3GHz_v19_signoff
make sta          # GBA + PBA
make pgv ir em    # Voltus (long)
```

## How to refresh smoke

```csh
source ./setup.cshrc
cd my_script_3GHz_v19_signoff/smoke
make sta
ls reports/pex_sta/*pba*
make pgv ir em
ls reports/em_ir/
```
