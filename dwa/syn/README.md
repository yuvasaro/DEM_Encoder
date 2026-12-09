# DWA synthesis

RTL, its testbench, the SDC, and the Design Compiler script. Synthesis reads
`verilog/` and writes `dwa_encoder.out.v`, which `../run_flow.sh` then copies into
`../pnr/netlist/` for place and route.

## Run

```sh
dc_shell -f run_dc.tcl
```

No options — everything is set inside the script. It reads the RTL, applies
the SDC, compiles, writes the netlist and four reports, and exits. It prints a
loud banner if anything was left unmapped.

RTL simulation, which needs Icarus Verilog and GTKWave, is separate:

```sh
sh compile_and_run.sh
```

That is `iverilog -o compiled -c filelist`, then `vvp compiled`, then
`gtkwave encoder_tb.vcd encoder_tb.gtkw`.

## Files

| file | role |
|---|---|
| `verilog/dwa_encoder.v` | the whole encoder: balanced popcount, 3-bit pointer, 8-bit barrel rotator |
| `verilog/encoder_tb.v` | RTL testbench |
| `filelist` | source list for `iverilog`, testbench first |
| `constraints/dwa_encoder.sdc` | the timing constraint |
| `run_dc.tcl` | the whole synthesis run |
| `compile_and_run.sh` | RTL simulation and waveform viewer |
| `encoder_tb.gtkw` | saved GTKWave layout |
| `dwa_encoder.out.v` | the synthesised netlist — the input to P&R |
| `log/` | generated reports |

## The constraint

```tcl
set clock_cycle 1
set io_delay 0.2
create_clock -name clk -period $clock_cycle [get_ports clk]
set_false_path -from [get_ports reset]
```

**1 ns, so 1 GHz.** Inputs and outputs carry 200 ps of delay, and reset is a
false path. `constraints/dwa_encoder.sdc` and `../pnr/constraints/dwa_encoder.sdc` are
currently identical copies — change one and you must change the other.

## What `run_dc.tcl` sets

| setting | value |
|---|---|
| target library | `gf22nsdllogl20hdl116a_TT_0P80V_0P00V_0P00V_0P00V_25C.db` |
| analyzed | `dwa_encoder.v` only — the design is a single module. |
| compile | `compile_ultra -no_autoungroup -timing_high_effort_script -exact_map` |
| input drive | `set_driving_cell -lib_cell BUFFD8 -pin Z` on all inputs |
| output load | one `BUFFD8/A` fanout load on all outputs |
| hold | `set_fix_hold [all_clocks]` |
| register merging | disabled (`set_register_merging ... false`) |
| constant propagation | disabled through sequential elements |

`-no_autoungroup` keeps the hierarchy as written. The tree flow omits it, so the two are not synthesised under identical settings — worth remembering when comparing area.

Synthesis targets the **typical** corner at 0.80 V, 25 C. P&R then runs
multi-corner against SSG 0.72 V 125 C and FFG 0.88 V -40 C, so the signoff
numbers come from `../pnr/`, not from here.

## Outputs

| file | what it is |
|---|---|
| `dwa_encoder.out.v` | synthesised netlist |
| `log/dwa_encoder_area.rep` | `report_area` plus `report_reference` |
| `log/dwa_encoder_power.rep` | `report_power` — assumed activity, pre-layout |
| `log/dwa_encoder_timing.rep` | 100 worst paths, with transitions and capacitance |
| `log/dwa_encoder_clock_gating.rep` | `report_clock_gating` |

These are **pre-layout estimates** with no real interconnect. For numbers worth
quoting, use `../pnr/dwa_encoder.post_route.*.rpt`, or the measured Spectre results in
`../spectre/`.
