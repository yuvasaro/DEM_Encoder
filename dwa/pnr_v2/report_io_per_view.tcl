# Per-view interface characterization on the final routed database.
# For each MMMC view alone: worst in2reg setup/hold and reg2out late/early
# slacks under the seed assertions (input 50/50 ps, production output -160/-160 ps,
# all referenced to $clock_port with zero source latency; uncertainty 30 ps setup /
# 30 ps hold included in the slacks).
#
# Window reconstruction (period 0.330, seed values as above):
#   input earliest  = 0.050 - hold_slack
#   input latest    = 0.050 + setup_slack
#   output latest arrival  = (0.330 - 0.030) - reg2out_late_slack
#   output earliest arrival = 0.030 + reg2out_early_slack

source setup.tcl
setMultiCpuUsage -localCpu $cpu_usage_num

restoreDesign chkpoint_innovus_final2.dat $rtl_top

setAnalysisMode -analysisType onChipVariation -socv true -cppr both
setDelayCalMode -SIAware true

set_interactive_constraint_modes [all_constraint_modes -active]
catch {reset_clock_latency -source [get_ports $clock_port]}
set_clock_latency -source 0 -clock core_clk [get_ports $clock_port]

set sync_input_names [get_sync_input_names]
set output_names [get_output_port_names]
if {$sync_input_names eq ""} {
	error "No $sync_input_globs ports found for per-view IO reports"
}
if {$output_names eq ""} {
	error "No output ports found for per-view IO reports"
}
set sync_inputs [get_ports $sync_input_names]
set outputs [get_ports $output_names]

proc worst_slack {mode direction endpoints} {
	if {$direction eq "from"} {
		set paths [report_timing -collection -$mode -from $endpoints -max_paths 1]
	} else {
		set paths [report_timing -collection -$mode -to $endpoints -max_paths 1]
	}
	if {[sizeof_collection $paths] == 0} { return "NA" }
	return [get_property [index_collection $paths 0] slack]
}

set io_outdir [reports_dir pnr io]
set fp [open [file join $io_outdir io_per_view.csv] w]
puts $fp "view,in2reg_setup_slack,in2reg_hold_slack,reg2out_late_slack,reg2out_early_slack"
foreach v {view_slow view_fast view_nominal} {
	set_analysis_view -setup [list $v] -hold [list $v]
	set s1 [worst_slack late  from $sync_inputs]
	set s2 [worst_slack early from $sync_inputs]
	set s3 [worst_slack late  to   $outputs]
	set s4 [worst_slack early to   $outputs]
	puts $fp "$v,$s1,$s2,$s3,$s4"
	flush $fp
}
close $fp
set_analysis_view -setup {view_slow view_fast view_nominal} \
	-hold {view_slow view_fast view_nominal}
puts "Wrote [file join $io_outdir io_per_view.csv]"
exit
