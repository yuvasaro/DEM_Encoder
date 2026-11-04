# Tempus STA: restore Innovus signoff DB + attach Quantus SPEF + AG2 + optional PBA.
# Invoked as: tempus -no_gui -files scripts/run_tempus.tcl
# cwd should be pex_sta/

set pex_root [file normalize [file join [file dirname [info script]] ..]]
cd $pex_root

source ../setup.tcl
source ../signoff_setup.tcl

set design $rtl_top
set_multi_cpu_usage -localCpu $GFVAR_NUM_CPUS(tempus)

file mkdir design_data/spef
# Prefer Innovus signoff session; fall back to final PnR DB.
set restore_db ""
foreach cand [list \
	[file join $flow_root chkpoint_innovus_signoff.dat] \
	[file join $flow_root chkpoint_innovus_ecofix.dat] \
	[file join $flow_root chkpoint_innovus.dat]] {
	if {[file isdirectory $cand]} {
		set restore_db $cand
		break
	}
}
if {$restore_db eq ""} {
	puts "ERROR: no Innovus .dat session found under $flow_root"
	exit 1
}

puts "INFO: read_design $restore_db $design"
read_design $restore_db $design

# Keep SOCV/LVF consistent with Innovus implementation.
catch {set_analysis_mode -analysisType onChipVariation -socv true -cppr both}
catch {setAnalysisMode -analysisType onChipVariation -socv true -cppr both}

# Attach SPEF per RC corner (Quantus names: <design>_<corner>_<temp>.spef)
foreach {rc qname temp} {
	rc_slow    FuncRCmax 125
	rc_fast    FuncRCmin -40
	rc_nominal nominal   25
} {
	set spef ""
	foreach cand [list \
		design_data/spef/${design}_${qname}_${temp}.spef \
		design_data/spef/${design}_${qname}_${temp}.spef.gz] {
		if {[file exists $cand]} { set spef $cand; break }
	}
	if {$spef ne ""} {
		puts "INFO: read_spef -rc_corner $rc -extended $spef"
		read_spef -rc_corner $rc -extended $spef
	} else {
		puts "WARNING: no SPEF for $rc ($qname/$temp)"
	}
}

# AG2 aging on SSG/FFG (script lives in flow_root).
set ag2 [file join $flow_root apply_timing_derates.tcl]
if {[file readable $ag2]} {
	puts "INFO: sourcing $ag2"
	source $ag2
} else {
	puts "WARNING: AG2 script missing: $ag2"
}

update_timing -full

source ../report_timing_debug.tcl
report_timing_debug pex_sta
source ../report_io_debug.tcl
report_io_debug pex_sta

# GBA (graph-based) dumps under reports/pex_sta/.
set pex_rpt_dir [reports_dir pex_sta]
report_timing -max_paths 100 -nworst 10 \
	> [file join $pex_rpt_dir ${design}_setup.rpt]
report_timing -early -max_paths 100 -nworst 10 \
	> [file join $pex_rpt_dir ${design}_hold.rpt]
report_analysis_summary \
	> [file join $pex_rpt_dir ${design}_summary.rpt]

# view_slow reg2reg, one worst path per endpoint, worst slack first.
# No slack filter: this Tempus rejected -slack_lesser_than.
# path_type summary is one line per path. Cap 5000 covers the ~4.5k
# violating endpoints. reg2reg exists because report_timing_debug
# already called group_path.
set reg2reg_5k [file join $reports_root timing pex_sta late_view_slow_reg2reg_5k.rpt]
puts "INFO: report_timing view_slow reg2reg summary max_paths 5000 -> $reg2reg_5k"
if {[catch {
	report_timing -view view_slow -path_group reg2reg -late \
		-path_type summary \
		-max_paths 5000 -nworst 1 \
		> $reg2reg_5k
} reg2reg_5k_msg]} {
	puts "WARN: late_view_slow_reg2reg_5k failed: $reg2reg_5k_msg"
}

# Path-based analysis (less pessimistic, slower) when GFVAR_STA_PBA is true.
# SSV231 Tempus: PBA is via report_timing -retime / graph_pba_mode — not
# timing_analysis_type path_based (illegal enum on this release).
set do_pba 0
if {[info exists GFVAR_STA_PBA] && $GFVAR_STA_PBA eq "true"} {
	set do_pba 1
}
if {$do_pba} {
	puts "INFO: enabling Tempus path-based analysis (PBA via -retime)"
	catch {set_db timing_analysis_graph_pba_mode true}
	catch {set_db timing_path_based_enable_verbose_mode 1}
	if {[catch {
		report_timing -retime path_slew_propagation -retime_mode path \
			-max_paths 100 -nworst 10 \
			> [file join $pex_rpt_dir ${design}_pba_setup.rpt]
		report_timing -early -retime path_slew_propagation -retime_mode path \
			-max_paths 100 -nworst 10 \
			> [file join $pex_rpt_dir ${design}_pba_hold.rpt]
		report_analysis_summary \
			> [file join $pex_rpt_dir ${design}_pba_summary.rpt]
	} pba_msg]} {
		puts "WARNING: PBA report_timing failed: $pba_msg"
		# Exhaustive retime fallback
		catch {
			report_timing -retime path_slew_propagation -retime_mode exhaustive \
				-max_paths 100 -nworst 10 \
				> [file join $pex_rpt_dir ${design}_pba_setup.rpt]
			report_timing -early -retime path_slew_propagation -retime_mode exhaustive \
				-max_paths 100 -nworst 10 \
				> [file join $pex_rpt_dir ${design}_pba_hold.rpt]
		}
	}
	if {[file exists [file join $pex_rpt_dir ${design}_pba_setup.rpt]]} {
		puts "INFO: wrote PBA reports under $pex_rpt_dir"
	} else {
		puts "WARNING: no PBA setup report written"
	}
} else {
	puts "INFO: GFVAR_STA_PBA disabled — GBA-only Tempus reports"
}

# IO delay sweep after extracted STA (second of two sweep points).
catch {set_interactive_constraint_modes [all_constraint_modes -active]}
catch {reset_clock_latency -source [get_ports $clock_port]}
catch {set_clock_latency -source 0 -clock core_clk [get_ports $clock_port]}
set ::io_sweep_outdir [file join $reports_root timing pex_sta io]
# sweep lives in flow_root; Tempus cwd is pex_sta/
if {[catch {source [file join $flow_root sweep_io_windows.tcl]} sweep_msg]} {
	puts "SWEEP_FAILED (pex_sta): $sweep_msg"
}

puts "INFO: Tempus reports under $pex_rpt_dir and [file join $reports_root timing pex_sta]"
exit
