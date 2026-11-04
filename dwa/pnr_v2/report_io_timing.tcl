# Dedicated interface reports. Source after post-route extraction and after
# forcing core_clk source latency to zero at $clock_port (setup.tcl).
# Writes under <reports_root>/pnr/io/ (merged-view handoff + analytic CSV).

if {[info procs get_sync_input_names] eq ""} {
	source setup.tcl
}
if {[info exists reports_root] && $reports_root ne ""} {
	set io_outdir [file join $reports_root pnr io]
} else {
	set io_outdir [file join $flow_root reports pnr io]
}
file mkdir $io_outdir

set sync_input_names [get_sync_input_names]
set output_names [get_output_port_names]
if {$sync_input_names eq ""} {
	error "No $sync_input_globs ports found for interface reports"
}
if {$output_names eq ""} {
	error "No output ports found for interface reports"
}
set sync_inputs [get_ports $sync_input_names]
set outputs [get_ports $output_names]

report_timing -late -from $sync_inputs -path_type full_clock -max_paths 1000 \
	> [file join $io_outdir report_io_in2reg_setup.rpt]
report_timing -early -from $sync_inputs -path_type full_clock -max_paths 1000 \
	> [file join $io_outdir report_io_in2reg_hold.rpt]
report_timing -late -to $outputs -path_type full_clock -max_paths 1000 \
	> [file join $io_outdir report_io_reg2out_setup.rpt]
report_timing -early -to $outputs -path_type full_clock -max_paths 1000 \
	> [file join $io_outdir report_io_reg2out_hold.rpt]

# -merged_views requires -merged_groups in Innovus 23.11 (TCLCMD-1378 aborted
# the pnr_v10_io_window_test run without it; see TCR report_analysis_summary).
report_analysis_summary -late -merged_views -merged_groups \
	-csv [file join $io_outdir report_analysis_setup.csv] \
	> [file join $io_outdir report_analysis_setup.rpt]
report_analysis_summary -early -merged_views -merged_groups \
	-csv [file join $io_outdir report_analysis_hold.csv] \
	> [file join $io_outdir report_analysis_hold.rpt]
check_timing > [file join $io_outdir report_check_timing.rpt]

# A compact machine-readable baseline used by the sweep script and handoff.
# Seed values match constraints_nS_pF.tcl (production output -0.160).
set fp [open [file join $io_outdir io_constraint_seed.csv] w]
puts $fp "constraint,value_ns,reference"
puts $fp "input_min,0.050,$clock_port"
puts $fp "input_max,0.050,$clock_port"
puts $fp "output_min,-0.160,$clock_port"
puts $fp "output_max,-0.160,$clock_port"
puts $fp "output_load_pf,0.030,all_outputs"
close $fp

# Analytic interface windows from the seed-constraint slacks. For a fixed
# netlist, shifting an IO delay assertion by d shifts every affected path
# slack by exactly d, so window edge = seed value +/- worst slack. The
# sweep in sweep_io_windows.tcl independently verifies these numbers.
proc worst_io_slack {mode direction endpoints} {
	if {$direction eq "from"} {
		set paths [report_timing -collection -$mode -from $endpoints -max_paths 1]
	} else {
		set paths [report_timing -collection -$mode -to $endpoints -max_paths 1]
	}
	if {[sizeof_collection $paths] == 0} {
		return "NA"
	}
	return [get_property [index_collection $paths 0] slack]
}
set in_setup_slack  [worst_io_slack late  from $sync_inputs]
set in_hold_slack   [worst_io_slack early from $sync_inputs]
set out_setup_slack [worst_io_slack late  to   $outputs]
set out_hold_slack  [worst_io_slack early to   $outputs]

set fp [open [file join $io_outdir io_window_analytic.csv] w]
puts $fp "quantity,seed_ns,worst_slack_ns,window_edge_ns,meaning"
foreach {name seed slack sign meaning} [list \
	input_earliest 0.050 $in_hold_slack   -1 "earliest allowed input arrival after $clock_port edge" \
	input_latest   0.050 $in_setup_slack  +1 "latest allowed input arrival after $clock_port edge" \
	output_min_ext -0.160 $out_hold_slack  -1 "max external hold requirement met (reg2out early slack)" \
	output_max_ext -0.160 $out_setup_slack +1 "max external setup delay met (reg2out late slack)"] {
	if {$slack eq "NA"} {
		puts $fp "$name,$seed,NA,NA,$meaning"
	} else {
		puts $fp "$name,$seed,$slack,[format %.4f [expr {$seed + $sign * $slack}]],$meaning"
	}
}
close $fp
puts "Wrote [file join $io_outdir io_window_analytic.csv]"
