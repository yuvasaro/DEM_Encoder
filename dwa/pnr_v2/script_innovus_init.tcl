source setup.tcl
setMultiCpuUsage -localCpu $cpu_usage_num

set init_pwr_net VDD
set init_gnd_net VSS
set init_verilog netlist/dwa_encoder.v
set init_design_netlisttype "Verilog"
set init_design_settop 1
set init_top_cell $design
set init_mmmc_file mmmc_setup_innovus.tcl

init_design

setDesignMode -process 22

# On-chip variation with CPPR, matching the validated pnr/ flow.
#
# The example also enabled -socv true with LVF table lookups. That needs
# LVF/ccs_lvf liberty, which the two .lib files this flow reads are not. Leaving
# SOCV on with plain NLDM liberty gets you a warning and no statistical data, so
# it stays off. Re-enable the three lines below only if you switch
# worst/best_timing_lib to the ccs_lvf liberty variants.
setAnalysisMode -analysisType onChipVariation -cppr both
# setAnalysisMode -analysisType onChipVariation -socv true -cppr both
# setDelayCalMode -socv_lvf_mode early_late
# setDelayCalMode -socv_use_lvf_tables all

set_interactive_constraint_modes {mode_func}

# AG2 aging derates are deliberately NOT sourced.
# apply_timing_derates.tcl reads gf22nsdvlogl20hdl116a_AG2_Derate_Values.csv and
# maps corner names SSG_0P81V.../FFG_0P945V... That CSV is for the ULVT library
# at 0.9 V nominal; this design is LVT at 0.8 V nominal, so every lookup would
# miss and the derates would silently not apply. If you need aging numbers, get
# the LVT AG2 CSV and update GF_AGING_LIB_PREFIX and GF_AGING_DC_TO_PVT first.
