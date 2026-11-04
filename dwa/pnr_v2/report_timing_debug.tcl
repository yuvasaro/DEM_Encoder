# Debug timing dumps: all MMMC views × in2reg/reg2reg/reg2out × late/early.
# Sourced by Innovus / Tempus flows. Usage:  source report_timing_debug.tcl
#                                           report_timing_debug <step_tag>
#
# Writes: <reports_root>/timing/<step>/{late,early}_<view>_<group>.rpt

proc ensure_debug_path_groups {} {
	# all_inputs includes clock ports; acceptable for debug grouping.
	catch {group_path -name in2reg  -from [all_inputs] -to [all_registers]}
	catch {group_path -name reg2reg -from [all_registers] -to [all_registers]}
	catch {group_path -name reg2out -from [all_registers] -to [all_outputs]}
}

proc report_timing_debug {step} {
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
	ensure_debug_path_groups
	puts "INFO: report_timing_debug step=$step -> $outdir"
	foreach v {view_slow view_fast view_nominal} {
		foreach g {in2reg reg2reg reg2out} {
			set late_file  [file join $outdir late_${v}_${g}.rpt]
			set early_file [file join $outdir early_${v}_${g}.rpt]
			if {[catch {
				report_timing -view $v -path_group $g -path_type full_clock \
					-late -max_paths 100 -nworst 10 > $late_file
			} err]} {
				puts "WARN: report_timing_debug late $v $g: $err"
			}
			if {[catch {
				report_timing -view $v -path_group $g -path_type full_clock \
					-early -max_paths 100 -nworst 10 > $early_file
			} err]} {
				puts "WARN: report_timing_debug early $v $g: $err"
			}
		}
	}
}
