# tree encoder synthesis

RTL, its testbench, the SDC, and the Design Compiler script. Synthesis reads
`verilog/` and writes `tree_encoder.out.v`, which `../run_flow.sh` then copies into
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
| `verilog/tree_encoder.v` | the 7 switching blocks, wired into 3 layers |
| `verilog/switching_block.v` | one block: `odd`, the two majority gates, the pass-through bits |
| `verilog/sequencing_logic.v` | the toggle flop, `seq_q <= seq_q ^ odd` |
| `verilog/gen_tree_encoder.py` | regenerates `tree_encoder.v` for a different width |
| `verilog/encoder_tb.v` | RTL testbench |
| `filelist` | source list for `iverilog`, testbench first |
| `constraints/tree_encoder.sdc` | the timing constraint |
| `run_dc.tcl` | the whole synthesis run |
| `compile_and_run.sh` | RTL simulation and waveform viewer |
| `encoder_tb.gtkw` | saved GTKWave layout |
| `tree_encoder.out.v` | the synthesised netlist — the input to P&R |
| `log/` | generated reports |

## The constraint

```tcl
set clock_cycle 1
set io_delay 0.2
create_clock -name clk -period $clock_cycle [get_ports clk]
set_false_path -from [get_ports reset]
```

**1 ns, so 1 GHz.** Inputs and outputs carry 200 ps of delay, and reset is a
false path. `constraints/tree_encoder.sdc` and `../pnr/constraints/tree_encoder.sdc` are
currently identical copies — change one and you must change the other.

## What `run_dc.tcl` sets

| setting | value |
|---|---|
| target library | `gf22nsdllogl20hdl116a_TT_0P80V_0P00V_0P00V_0P00V_25C.db` |
| analyzed | `tree_encoder.v`, `switching_block.v` and `sequencing_logic.v`, in that order. |
| compile | `compile_ultra -timing_high_effort_script -exact_map` |
| input drive | `set_driving_cell -lib_cell BUFFD8 -pin Z` on all inputs |
| output load | one `BUFFD8/A` fanout load on all outputs |
| hold | `set_fix_hold [all_clocks]` |
| register merging | disabled (`set_register_merging ... false`) |
| constant propagation | disabled through sequential elements |

There is no `-no_autoungroup` here, so Design Compiler is free to ungroup the switching blocks and optimise across them. The DWA flow does pass it, so the two are not synthesised under identical settings — worth remembering when comparing area.

Synthesis targets the **typical** corner at 0.80 V, 25 C. P&R then runs
multi-corner against SSG 0.72 V 125 C and FFG 0.88 V -40 C, so the signoff
numbers come from `../pnr/`, not from here.

## Outputs

| file | what it is |
|---|---|
| `tree_encoder.out.v` | synthesised netlist |
| `log/tree_encoder_area.rep` | `report_area` plus `report_reference` |
| `log/tree_encoder_power.rep` | `report_power` — assumed activity, pre-layout |
| `log/tree_encoder_timing.rep` | 100 worst paths, with transitions and capacitance |
| `log/tree_encoder_clock_gating.rep` | `report_clock_gating` |

These are **pre-layout estimates** with no real interconnect. For numbers worth
quoting, use `../pnr/tree_encoder.post_route.*.rpt`, or the measured Spectre results in
`../spectre/`.
