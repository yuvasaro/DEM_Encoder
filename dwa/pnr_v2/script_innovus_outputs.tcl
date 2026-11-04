################################################################################
# Reports, verification and output generation for dwa_encoder.
#
# Split out of script_innovus_pnr.tcl so it can be re-run on its own against a
# saved checkpoint. A report command that errors should never cost you a
# completed place-and-route:
#
#   innovus -no_gui -files script_innovus_resume_outputs.tcl
#
# Sourced at the end of script_innovus_pnr.tcl in a normal run.
################################################################################

# ---- Reports ----
# The flow ends on "optDesign -postRoute -hold", which leaves the session in
# hold analysis mode. Several reports below are setup-mode only: in hold mode
# report_constraint drops -drv_violation_type with TCLCMD-1106 and report_timing
# reports early paths. Switch the check type back before reporting.
setAnalysisMode -checkType setup

set pnr_rpt_dir [reports_dir pnr]
report_area  > [file join $pnr_rpt_dir report_area_pnr.rpt]
report_power > [file join $pnr_rpt_dir report_power_pnr.rpt]
report_timing -max_paths 5 > [file join $pnr_rpt_dir report_timing_pnr.rpt]
summaryReport -nohtml -outfile [file join $pnr_rpt_dir report_summary_pnr.rpt]
catch {report_ccopt_clock_trees -histograms \
	-file [file join $pnr_rpt_dir report_clock_trees_final.rpt]}
catch {report_constraint -all_violators -drv_violation_type max_transition \
	> [file join $pnr_rpt_dir report_max_transition_pnr.rpt]}

# Hold reports, from the other check type.
setAnalysisMode -checkType hold
catch {report_timing -max_paths 5 -early \
	> [file join $pnr_rpt_dir report_timing_hold_pnr.rpt]}
setAnalysisMode -checkType setup

# reportDeCap only works when decap cells were registered with
# addDeCapCellCandidates, which this flow does not do: that command needs a
# per-cell capacitance in pF, and the example's values are SLVT cell values
# that would be wrong for the LVT decaps. Decap usage is visible in the
# summary report instead. Guarded so a missing candidate list cannot kill the
# run before streamOut.
if {[catch {reportDeCap > [file join $pnr_rpt_dir report_decap_pnr.rpt]} msg]} {
	puts "INFO: reportDeCap skipped (no decap candidates registered): $msg"
}

# Verification. Each one is guarded: a report command that errors must not
# throw away a completed place-and-route before the GDS, DEF and netlist are
# written. Read the reports, do not trust the exit status.
foreach {tag cmd} [list \
		drc          {verify_drc -report [file join $pnr_rpt_dir report_drc_pnr.rpt]} \
		antenna      {verify_antenna -report [file join $pnr_rpt_dir report_antenna_pnr.rpt]} \
		connectivity {verifyConnectivity -type all -report [file join $pnr_rpt_dir report_connectivity_pnr.rpt]} \
		power_via    {verify_power_via -report [file join $pnr_rpt_dir verify_power_via_final.rpt]} \
		globalnet    {reportGlobalNetConnect > [file join $pnr_rpt_dir report_globalnet_pnr.rpt]}] {
	clearDrc
	if {[catch {eval $cmd} msg]} {
		puts "WARN: $tag check did not complete: $msg"
	}
}
saveDesign chkpoint_innovus

# ---- Outputs ----
# Colorless layermap, matching the LVS setup that the pnr/ flow uses.
streamOut ${design}.gds2 \
	-mapFile $pdk_path/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_edi2gds_colorless.layermap \
	-merge [list "$logic_lib_path/gds/gf22nsdllogl20hdl116a.gds"]
write_lef_abstract -stripePin -PGPinLayers {4} ${design}.lef
saveNetlist ${design}.pnr.v
saveNetlist ${design}.pnr.phys.v -phys

# DEF feeds extraction/run_quantus.sh; SDF feeds gate_sim/run_xcelium.sh.
defOut -netlist -routing ${design}.def

setAnalysisMode -checkType setup
set_analysis_view -setup view_slow -hold view_slow
write_sdf -view view_slow ${design}_WC.sdf
setAnalysisMode -checkType hold
set_analysis_view -setup view_fast -hold view_fast
write_sdf -view view_fast ${design}_BC.sdf
