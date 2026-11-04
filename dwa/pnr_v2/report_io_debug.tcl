# Per-step interface (IO) timing: all MMMC views × in2reg/reg2out × late/early.
# Sourced by Innovus / Tempus flows. Usage:  source report_io_debug.tcl
#                                           report_io_debug <step_tag>
#
# Writes under <reports_root>/timing/<step>/io/:
#   late_<view>_in2reg.rpt, early_<view>_in2reg.rpt,
#   late_<view>_reg2out.rpt, early_<view>_reg2out.rpt,
#   io_per_view.csv
#
# Port selection comes from setup.tcl (clock_port, sync_input_globs + helpers).

proc report_io_debug_outdir {step} {
	if {[info exists ::reports_root] && $::reports_root ne ""} {
		return [file join $::reports_root timing $step io]
	}
	if {[info exists reports_root] && $reports_root ne ""} {
		return [file join $reports_root timing $step io]
	}
	set root .
	if {[info exists ::flow_root] && $::flow_root ne ""} {
		set root $::flow_root
	} elseif {[info exists flow_root] && $flow_root ne ""} {
		set root $flow_root
	}
	return [file join $root reports timing $step io]
}

proc report_io_debug_ports {} {
	if {[info procs get_sync_input_names] eq ""} {
		error "report_io_debug: setup.tcl helpers missing (source setup.tcl first)"
	}
	set sync_names [get_sync_input_names]
	set out_names  [get_output_port_names]
	if {$sync_names eq ""} {
		error "report_io_debug: no $::sync_input_globs ports found"
	}
	if {$out_names eq ""} {
		error "report_io_debug: no output ports found"
	}
	return [list [get_ports $sync_names] [get_ports $out_names]]
}

proc report_io_debug_worst_slack {mode direction endpoints view} {
	if {$direction eq "from"} {
		set paths [report_timing -collection -view $view -$mode \
			-from $endpoints -max_paths 1]
	} else {
		set paths [report_timing -collection -view $view -$mode \
			-to $endpoints -max_paths 1]
	}
	if {[sizeof_collection $paths] == 0} {
		return "NA"
	}
	return [get_property [index_collection $paths 0] slack]
}

proc report_io_debug {step {zero_src_latency 1}} {
	global clock_port
	set outdir [report_io_debug_outdir $step]
	file mkdir $outdir

	set port_pair [report_io_debug_ports]
	set sync_inputs [lindex $port_pair 0]
	set outputs     [lindex $port_pair 1]

	if {$zero_src_latency} {
		catch {set_interactive_constraint_modes [all_constraint_modes -active]}
		catch {reset_clock_latency -source [get_ports $clock_port]}
		catch {set_clock_latency -source 0 -clock core_clk [get_ports $clock_port]}
	}

	puts "INFO: report_io_debug step=$step -> $outdir"
	set csv [open [file join $outdir io_per_view.csv] w]
	puts $csv "view,in2reg_setup_slack,in2reg_hold_slack,reg2out_late_slack,reg2out_early_slack"

	foreach v {view_slow view_fast view_nominal} {
		foreach mode {late early} {
			set in_rpt  [file join $outdir ${mode}_${v}_in2reg.rpt]
			set out_rpt [file join $outdir ${mode}_${v}_reg2out.rpt]
			if {[catch {
				report_timing -view $v -$mode -from $sync_inputs \
					-path_type full_clock -max_paths 1000 -nworst 10 \
					> $in_rpt
			} err]} {
				puts "WARN: report_io_debug $mode $v in2reg: $err"
			}
			if {[catch {
				report_timing -view $v -$mode -to $outputs \
					-path_type full_clock -max_paths 1000 -nworst 10 \
					> $out_rpt
			} err]} {
				puts "WARN: report_io_debug $mode $v reg2out: $err"
			}
		}
		set s1 [report_io_debug_worst_slack late  from $sync_inputs $v]
		set s2 [report_io_debug_worst_slack early from $sync_inputs $v]
		set s3 [report_io_debug_worst_slack late  to   $outputs $v]
		set s4 [report_io_debug_worst_slack early to   $outputs $v]
		puts $csv "$v,$s1,$s2,$s3,$s4"
		flush $csv
	}
	close $csv
	puts "INFO: wrote [file join $outdir io_per_view.csv]"
}
