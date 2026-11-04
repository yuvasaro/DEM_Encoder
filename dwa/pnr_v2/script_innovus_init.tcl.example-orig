source setup.tcl
setMultiCpuUsage -localCpu $cpu_usage_num

set init_pwr_net VDD
set init_gnd_net VSS
set init_verilog netlist/dwa_encoder.v
set init_mmmc_file mmmc_setup_innovus.tcl

init_design

# Early SOCV so floorplan checks match PnR analysis mode.
setAnalysisMode -analysisType onChipVariation -socv true -cppr both
setDelayCalMode -socv_lvf_mode early_late
setDelayCalMode -socv_use_lvf_tables all

# AG2 aging (+ optional wire/block) — sourced again in PnR after place.
if {[file readable apply_timing_derates.tcl]} {
	source apply_timing_derates.tcl
}
