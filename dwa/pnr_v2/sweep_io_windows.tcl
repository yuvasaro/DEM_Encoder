# Fixed-layout interface-window characterization.
#
# Usage after restoreDesign of the final routed database:
#   set_interactive_constraint_modes [all_constraint_modes -active]
#   source sweep_io_windows.tcl
#
# The coarse 5 ps sweep identifies each passing interval. Re-run with narrower
# bounds/steps for final resolution, then repeat in the GF signoff STA flow.

# Interface selection from setup.tcl (clock_port, sync_input_globs + resolve procs).
if {[info procs get_sync_input_names] eq ""} {
	source setup.tcl
}
set sync_inputs [get_sync_input_names]
if {$sync_inputs eq ""} {
	error "No $sync_input_globs ports found; sweep aborted"
}
set outputs [get_output_port_names]
if {$outputs eq ""} {
	error "No output ports found; sweep aborted"
}

proc sweep_values {start stop step} {
	set values {}
	set count [expr {int(round(($stop - $start) / $step))}]
	for {set i 0} {$i <= $count} {incr i} {
		lappend values [format %.3f [expr {$start + $i * $step}]]
	}
	return $values
}

proc worst_interface_slack {mode direction endpoints} {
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

proc write_result {fp quantity value slack} {
	if {$slack eq "NA"} {
		set status NO_PATH
	} elseif {$slack >= 0.0} {
		set status MET
	} else {
		set status VIOLATED
	}
	puts $fp "$quantity,$value,$slack,$status"
	flush $fp
}

# Make the clock-at-port reference explicit before every characterization.
catch {reset_clock_latency -source [get_ports $clock_port]}
set_clock_latency -source 0 -clock core_clk [get_ports $clock_port]

# Optional ::io_sweep_outdir redirects CSV under reports/timing/<step>/io/.
set sweep_csv io_window_sweep.csv
if {[info exists ::io_sweep_outdir] && $::io_sweep_outdir ne ""} {
	file mkdir $::io_sweep_outdir
	set sweep_csv [file join $::io_sweep_outdir io_window_sweep.csv]
}
set fp [open $sweep_csv w]
puts $fp "quantity,candidate_ns,worst_slack_ns,status"

# Earliest legal input arrival: lower -min until in2reg hold fails.
# Start below zero so a negative window edge is still captured.
foreach value [sweep_values -0.150 0.050 0.005] {
	reset_input_delay -min -clock core_clk $sync_inputs
	set_input_delay -min $value -clock core_clk -reference_pin $clock_port $sync_inputs
	write_result $fp input_min $value \
		[worst_interface_slack early from $sync_inputs]
}
reset_input_delay -min -clock core_clk $sync_inputs
set_input_delay -min 0.050 -clock core_clk -reference_pin $clock_port $sync_inputs

# Latest legal input arrival: raise -max until in2reg setup fails.
# Sweep up to the full 0.330 ns period so the failing edge is always bracketed.
foreach value [sweep_values 0.050 0.330 0.005] {
	reset_input_delay -max -clock core_clk $sync_inputs
	set_input_delay -max $value -clock core_clk -reference_pin $clock_port $sync_inputs
	write_result $fp input_max $value \
		[worst_interface_slack late from $sync_inputs]
}
reset_input_delay -max -clock core_clk $sync_inputs
set_input_delay -max 0.050 -clock core_clk -reference_pin $clock_port $sync_inputs

# Output -min/-max are external receiver hold/setup assertions. Sweep both
# independently; conversion to capture-clock offset must include the actual
# custom receiver setup and hold requirements.
# Restore seed matches constraints_nS_pF.tcl (production -0.160).
foreach value [sweep_values -0.330 0.100 0.005] {
	reset_output_delay -min -clock core_clk $outputs
	set_output_delay -min $value -clock core_clk -reference_pin $clock_port $outputs
	write_result $fp output_min $value \
		[worst_interface_slack early to $outputs]
}
reset_output_delay -min -clock core_clk $outputs
set_output_delay -min -0.160 -clock core_clk -reference_pin $clock_port $outputs

foreach value [sweep_values 0.000 0.330 0.005] {
	reset_output_delay -max -clock core_clk $outputs
	set_output_delay -max $value -clock core_clk -reference_pin $clock_port $outputs
	write_result $fp output_max $value \
		[worst_interface_slack late to $outputs]
}
reset_output_delay -max -clock core_clk $outputs
set_output_delay -max -0.160 -clock core_clk -reference_pin $clock_port $outputs

close $fp
puts "Wrote $sweep_csv; baseline constraints restored"
