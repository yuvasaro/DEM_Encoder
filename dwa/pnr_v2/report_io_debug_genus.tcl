# Genus interface (IO) timing dumps (views × in2reg/reg2out × setup).
# Usage after syn_opt:  source report_io_debug_genus.tcl
#                       report_io_debug_genus genus
#
# Writes: <reports_root>/timing/<step>/io/{late,early}_<view>_{in2reg,reg2out}.rpt
#         and io_per_view.csv
#
# Genus report_timing is setup-only (no -late/-early/-path_group). early_* files
# are stubs; hold IO is covered in Innovus report_io_debug.

proc report_io_debug_genus {step} {
	global sync_input_globs
	if {[info procs get_sync_input_names] eq ""} {
		error "report_io_debug_genus: setup.tcl helpers missing"
	}
	set sync_names [get_sync_input_names]
	set out_names  [get_output_port_names]
	if {$sync_names eq ""} {
		error "report_io_debug_genus: no $sync_input_globs ports found"
	}
	if {$out_names eq ""} {
		error "report_io_debug_genus: no output ports found"
	}
	set sync_inputs [get_ports $sync_names]
	set outputs [get_ports $out_names]

	if {[info exists ::reports_root] && $::reports_root ne ""} {
		set outdir [file join $::reports_root timing $step io]
	} elseif {[info exists reports_root] && $reports_root ne ""} {
		set outdir [file join $reports_root timing $step io]
	} else {
		set root .
		if {[info exists ::flow_root] && $::flow_root ne ""} {
			set root $::flow_root
		} elseif {[info exists flow_root] && $flow_root ne ""} {
			set root $flow_root
		}
		set outdir [file join $root reports timing $step io]
	}
	file mkdir $outdir
	puts "INFO: report_io_debug_genus step=$step -> $outdir"

	set csv [open [file join $outdir io_per_view.csv] w]
	puts $csv "view,in2reg_setup_slack,in2reg_hold_slack,reg2out_late_slack,reg2out_early_slack"

	foreach v {view_slow view_fast view_nominal} {
		catch {set_analysis_view -setup [list $v] -hold [list $v]}
		set in_rpt  [file join $outdir late_${v}_in2reg.rpt]
		set out_rpt [file join $outdir late_${v}_reg2out.rpt]
		if {[catch {
			report_timing -from $sync_inputs -max_paths 1000 > $in_rpt
		} err]} {
			puts "WARN: report_io_debug_genus late $v in2reg: $err"
		}
		if {[catch {
			report_timing -to $outputs -max_paths 1000 > $out_rpt
		} err]} {
			puts "WARN: report_io_debug_genus late $v reg2out: $err"
		}
		foreach early_file [list \
			[file join $outdir early_${v}_in2reg.rpt] \
			[file join $outdir early_${v}_reg2out.rpt]] {
			set ef [open $early_file w]
			puts $ef "INFO: Genus report_timing is setup-only (no -early/-hold)."
			puts $ef "INFO: Hold IO dumps are produced by Innovus report_io_debug."
			close $ef
		}
		set s1 NA; set s3 NA
		if {![catch {set p [report_timing -collection -from $sync_inputs -max_paths 1]}] \
				&& [sizeof_collection $p] > 0} {
			set s1 [get_property [index_collection $p 0] slack]
		}
		if {![catch {set p [report_timing -collection -to $outputs -max_paths 1]}] \
				&& [sizeof_collection $p] > 0} {
			set s3 [get_property [index_collection $p 0] slack]
		}
		puts $csv "$v,$s1,NA,$s3,NA"
		flush $csv
	}
	close $csv
	catch {set_analysis_view -setup {view_slow view_fast view_nominal} \
		-hold {view_slow view_fast view_nominal}}
	puts "INFO: wrote [file join $outdir io_per_view.csv]"
}
