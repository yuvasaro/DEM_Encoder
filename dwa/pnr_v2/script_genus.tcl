source setup.tcl
set_multi_cpu_usage -local_cpu $cpu_usage_num
set_db init_hdl_search_path [list $rtl_root]

read_mmmc mmmc_setup.tcl
read_physical -lefs $init_lef_file
read_hdl -sv $rtl_list
elaborate $rtl_top
delete_unloaded_undriven -all [get_db designs]
init_design

# Refuse to synthesize if any SDC command was dropped (Genus logs SDC-202 and
# continues otherwise, which previously produced a silently unconstrained
# interface; see pnr_v10_io_window_test/genus.log2).
if {[info exists ::dc::sdc_failed_commands] && [llength $::dc::sdc_failed_commands] > 0} {
	puts "ERROR: read_sdc dropped commands: $::dc::sdc_failed_commands"
	exit 1
}
if {[llength [get_db ports i_FDF_inputs*]] == 0 && [llength [get_db ports i_input*]] == 0} {
	puts "ERROR: no input ports matching i_FDF_inputs* or i_input* after elaboration"
	exit 1
}

set_db [get_db designs] .max_fanout 15
set_db [get_db designs] .max_transition 0.040
set_db syn_global_effort high

# AG2 aging derates (SSG/FFG); TT/dc_nominal skipped — not in AG2 CSV.
if {[file readable apply_timing_derates.tcl]} {
	source apply_timing_derates.tcl
}

# No DFT: ban scan-capable FSD*/SYNC* (see ban_scan_flops_genus.tcl).
source ban_scan_flops_genus.tcl

# Preserve synchronizer and output buffer instances from optimization
set sync_insts [get_db insts *u_sync*]
if {[llength $sync_insts] > 0} {
	set_db $sync_insts .preserve true
	set_db $sync_insts .dont_touch true
	puts "INFO: Preserved [llength $sync_insts] synchronizer instance(s)"
}
set buf_insts [get_db insts *u_out_buf*]
if {[llength $buf_insts] > 0} {
	set_db $buf_insts .preserve true
	set_db $buf_insts .dont_touch true
	puts "INFO: Preserved [llength $buf_insts] output buffer instance(s)"
}

source no_merge_reset_tree.tcl

syn_generic
syn_map
syn_opt

source report_timing_debug_genus.tcl
report_timing_debug_genus genus
source report_io_debug_genus.tcl
report_io_debug_genus genus
set genus_rpt_dir [reports_dir genus]
report_area   > [file join $genus_rpt_dir report_area_syn.rpt]
report_power  > [file join $genus_rpt_dir report_power_syn.rpt]

write_hdl > netlist_genus.v
write_db chkpoint_genus
exit
