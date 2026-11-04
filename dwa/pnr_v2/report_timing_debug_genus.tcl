# Genus debug timing dumps (views × path groups × setup/hold).
# Usage after syn_opt:  source report_timing_debug_genus.tcl
#                       report_timing_debug_genus genus
#
# Writes: <reports_root>/timing/<step>/{late,early}_<view>_<group>.rpt
#
# Genus report_timing has no -path_group / -late / -early (TUI-204). Setup is
# the default; hold path dumps are not available here — early_* files get a
# stub note (hold is covered in Innovus report_timing_debug).

proc ensure_debug_path_groups_genus {} {
	catch {group_path -name in2reg  -from [all_inputs] -to [all_registers]}
	catch {group_path -name reg2reg -from [all_registers] -to [all_registers]}
	catch {group_path -name reg2out -from [all_registers] -to [all_outputs]}
}

proc report_timing_debug_genus {step} {
	if {[info exists ::reports_root] && $::reports_root ne ""} {
		set outdir [file join $::reports_root timing $step]
	} elseif {[info exists reports_root] && $reports_root ne ""} {
		set outdir [file join $reports_root timing $step]
	} else {
		set root .
		if {[info exists ::flow_root] && $::flow_root ne ""} {
			set root $::flow_root
		} elseif {[info exists flow_root] && $flow_root ne ""} {
			set root $flow_root
		}
		set outdir [file join $root reports timing $step]
	}
	file mkdir $outdir
	ensure_debug_path_groups_genus
	puts "INFO: report_timing_debug_genus step=$step -> $outdir"

	foreach g {in2reg reg2reg reg2out} {
		switch $g {
			in2reg  { set from [all_inputs];    set to [all_registers] }
			reg2reg { set from [all_registers]; set to [all_registers] }
			reg2out { set from [all_registers]; set to [all_outputs] }
		}
		foreach v {view_slow view_fast view_nominal} {
			catch {set_analysis_view -setup [list $v] -hold [list $v]}
			set late_file  [file join $outdir late_${v}_${g}.rpt]
			set early_file [file join $outdir early_${v}_${g}.rpt]
			if {[catch {
				report_timing -from $from -to $to -max_paths 100 \
					> $late_file
			} err]} {
				puts "WARN: report_timing_debug_genus late $v $g: $err"
			}
			set ef [open $early_file w]
			puts $ef "INFO: Genus report_timing is setup-only (no -early/-hold)."
			puts $ef "INFO: Hold path dumps are produced by Innovus report_timing_debug."
			puts $ef "INFO: step=$step view=$v group=$g"
			close $ef
		}
	}
	catch {set_analysis_view -setup {view_slow view_fast view_nominal} \
		-hold {view_slow view_fast view_nominal}}
}
