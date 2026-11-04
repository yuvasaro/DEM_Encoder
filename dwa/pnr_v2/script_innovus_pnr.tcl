################################################################################
# Place / CTS / route / fill for dwa_encoder.
#
# Changes from the example:
#  * Cell lists (CTS buffers and inverters, hold delay cells, fill, decap) are
#    discovered from the loaded library instead of hardcoded as HDBSLT20_*.
#    The LVT library does not use the ULVT library's drive-strength suffixes,
#    so names like HDBSLT20_BUF_S_8 or HDBSLT20_FILL128 do not exist here.
#  * No cts_2w2s non-default rule and no VSS shielding on the clock: both came
#    from 9M_2Mx_5Cx_1Jx_1Ox_LB_cts_NDR.lef, which is not in this directory.
#  * Dropped report_io_debug.tcl, report_io_timing.tcl and sweep_io_windows.tcl.
#    All three characterize the DSP wrapper's async interface contract through
#    get_sync_input_names / get_async_input_names and have nothing to say about
#    a design whose entire interface is clk, reset, therm_in and therm_out.
#    report_timing_debug.tcl is generic and is kept.
#  * Dropped the core_clk source-latency resets: the clock here is named clk by
#    constraints/dwa_encoder.sdc, and that SDC sets no source latency, so the
#    resets were no-ops pointing at a clock that does not exist.
#  * addDeCapCellCandidates replaced with plain addFiller on the DCAP cells.
#    The example's capacitance arguments are SLVT cell values and would be
#    wrong for the LVT decaps.
#  * Added DEF and SDF output at the end, so extraction/ and gate_sim/ can
#    consume this run the same way they consume pnr/.
################################################################################

setDesignMode -process 22 -flowEffort standard

source report_timing_debug.tcl

setAnalysisMode -analysisType onChipVariation -cppr both

# ---- Library cell discovery (needs the design initialized) ----
set cts_buf_cells [lib_cells_required "CTS buffer" [list ${lib_prefix}_BUF_* ${lib_prefix}_BUF*]]
set cts_inv_cells [lib_cells_required "CTS inverter" [list ${lib_prefix}_INV_* ${lib_prefix}_INV*]]

# Hold-fixing delay cells are optional: if the library ships none under this
# name pattern, Innovus will fix hold with ordinary buffers instead.
set hold_delay_cells [lib_cells_matching [list ${lib_prefix}_DEL_* ${lib_prefix}_DEL*]]
if {[llength $hold_delay_cells] > 0} {
	puts "INFO: hold delay cells -> $hold_delay_cells"
} else {
	puts "INFO: no ${lib_prefix}_DEL_* cells; hold fixing will use buffers"
}

# ---- Placement ----
setPlaceMode -place_global_cong_effort high
setPlaceMode -place_global_max_density 0.3
setPlaceMode -place_global_uniform_density true
setOptMode -fixFanoutLoad true
place_opt_design
saveDesign chkpoint_innovus_place
report_timing_debug place

# ---- Clock tree ----
# Three flops on one clock, so the tree is shallow by construction. Layer
# preference stays inside the layer-6 (C4) routing cap to avoid
# IMPCCOPT-5067/1361 correlation warnings.
create_route_type -name cts_trunk_type -top_preferred_layer 6 -bottom_preferred_layer 5
create_route_type -name cts_leaf_type  -top_preferred_layer 6 -bottom_preferred_layer 5
create_route_type -name cts_top_type   -top_preferred_layer 6 -bottom_preferred_layer 5

set_ccopt_property -net_type trunk route_type cts_trunk_type
set_ccopt_property -net_type leaf  route_type cts_leaf_type
set_ccopt_property -net_type top   route_type cts_top_type
set_ccopt_mode -route_top_top_preferred_layer 6 -route_top_bottom_preferred_layer 5
set_ccopt_property target_max_trans 0.040
set_ccopt_property target_skew 0.015
set_ccopt_property buffer_cells $cts_buf_cells
set_ccopt_property inverter_cells $cts_inv_cells
set_ccopt_property use_inverters true
set_ccopt_property target_insertion_delay 0.150

# Keep interface assertions referenced to the physical clk port.
set_db cts_update_io_latency false
catch {set_ccopt_property update_io_latency false}

# Generated fresh rather than read from constraints/dwa_encoder.ccopt: that file
# was written by the pnr/ flow and names its views (WC, BC) and constraint mode
# (CON), which do not exist in this flow's MMMC setup.
create_ccopt_clock_tree_spec

setOptMode -usefulSkew true
catch {setOptMode -usefulSkewCCOpt medium}
clock_opt_design
optDesign -postCTS

set_propagated_clock [all_clocks]

if {[llength $hold_delay_cells] > 0} {
	setOptMode -holdFixingCells $hold_delay_cells
}
setOptMode -fixFanoutLoad true
optDesign -postCTS -hold
catch {report_ccopt_clock_trees -histograms \
	-file [file join [reports_dir pnr] report_clock_trees_postcts.rpt]}
saveDesign chkpoint_innovus_postcts
report_timing_debug postcts

# ---- Route ----
setDelayCalMode -SIAware true
setNanoRouteMode -reset
setNanoRouteMode -routeTopRoutingLayer 6
setNanoRouteMode -routeBottomRoutingLayer 1
setNanoRouteMode -drouteAutoStop false
setNanoRouteMode -droutePostRouteSpreadWire auto
setNanoRouteMode -drouteViaClusterCheckEffort high
setNanoRouteMode -routeConcurrentMinimizeViaCountEffort high
setNanoRouteMode -routeReserveSpaceForMultiCut true
setNanoRouteMode -routeWithSiDriven true
setNanoRouteMode -routeWithTimingDriven true
setNanoRouteMode -droutePostRouteSwapVia true
setNanoRouteMode -drouteUseMultiCutViaEffort medium
setNanoRouteMode -routeWithViaInPin 1:1
setNanoRouteMode -routeWithViaOnlyForStandardCellPin 1:1
catch {setNanoRouteMode -routeUseAutoVia true}
setNanoRouteMode -drouteFixAntenna true
setOptMode -opt_setup_target_slack 0.05
catch {setOptMode -usefulSkewPostRoute true}

routeDesign -trackOpt
setExtractRCMode -engine postRoute -effortLevel high \
	-total_c_th 0 -relative_c_th 1 -coupling_c_th 0.1 \
	-lefTechFileMap $pdk_path/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_qrc_leftech.map
optDesign -postRoute
if {[llength $hold_delay_cells] > 0} {
	setOptMode -opt_hold_cells $hold_delay_cells
}
setOptMode -opt_hold_target_slack 0.020
optDesign -postRoute -hold

# One extra guarded pass if setup is still negative.
set worst_late_paths [report_timing -collection -late -max_paths 1]
if {[sizeof_collection $worst_late_paths] > 0 \
		&& [get_property [index_collection $worst_late_paths 0] slack] < 0} {
	puts "INFO: post-route setup WNS still negative; running one more opt pass"
	optDesign -postRoute
	optDesign -postRoute -hold
}
saveDesign chkpoint_innovus_postroute
report_timing_debug postroute

# ---- Fill and final detail-route repair ----
proc drc_is_clean {} {
	clearDrc
	verify_drc -report drc_check_tmp.rpt
	set fp [open drc_check_tmp.rpt r]
	set txt [read $fp]
	close $fp
	return [expr {[string first "No DRC violations were found" $txt] >= 0}]
}

proc fill_dwa_encoder {} {
	global lib_prefix
	# Decaps first, largest available preferred, then plain fill to close every
	# remaining gap. Gaps break well continuity, which puts floating bodies back
	# into the extracted layout.
	set dcap [lib_cells_matching [list ${lib_prefix}_DCAP_V4_* ${lib_prefix}_DCAP*]]
	if {[llength $dcap] > 0} {
		eval addFiller -cell $dcap -prefix DCAP
	} else {
		puts "WARN: no ${lib_prefix}_DCAP_V4_* cells found; skipping decap fill"
	}
	set fill [lib_cells_matching [list ${lib_prefix}_FILL_* ${lib_prefix}_FILL*]]
	if {[llength $fill] == 0} {
		error "no ${lib_prefix}_FILL* cells found; cannot close row gaps"
	}
	eval addFiller -cell $fill -prefix FILL -fitGap
}

fill_dwa_encoder
ecoRoute -target
clearDrc
verify_drc
ecoRoute -fix_drc
for {set drc_pass 0} {$drc_pass < 2} {incr drc_pass} {
	if {[drc_is_clean]} { break }
	puts "INFO: DRC violations remain after pass $drc_pass; rerunning ecoRoute -fix_drc"
	ecoRoute -fix_drc
}

# Nothing re-optimizes after fill unless we ask, and setup opt plus fill can
# re-open short hold paths. Re-run both on the filled database, then repair.
optDesign -postRoute -hold
optDesign -postRoute
fill_dwa_encoder
ecoRoute -target
for {set drc_pass 0} {$drc_pass < 2} {incr drc_pass} {
	if {[drc_is_clean]} { break }
	puts "INFO: DRC violations remain after post-fill ECO pass $drc_pass; rerunning ecoRoute -fix_drc"
	ecoRoute -fix_drc
}

# Hold last. Do not run setup opt after this.
optDesign -postRoute -hold
ecoRoute -target
for {set drc_pass 0} {$drc_pass < 2} {incr drc_pass} {
	if {[drc_is_clean]} { break }
	puts "INFO: DRC violations remain after hold-last ECO pass $drc_pass; rerunning ecoRoute -fix_drc"
	ecoRoute -fix_drc
}
saveDesign chkpoint_innovus_fill
report_timing_debug fill

# ---- Reports ----
set pnr_rpt_dir [reports_dir pnr]
report_area  > [file join $pnr_rpt_dir report_area_pnr.rpt]
report_power > [file join $pnr_rpt_dir report_power_pnr.rpt]
report_timing -max_paths 5 > [file join $pnr_rpt_dir report_timing_pnr.rpt]
summaryReport -nohtml -outfile [file join $pnr_rpt_dir report_summary_pnr.rpt]
catch {report_ccopt_clock_trees -histograms \
	-file [file join $pnr_rpt_dir report_clock_trees_final.rpt]}
catch {report_constraint -all_violators -drv_violation_type max_transition \
	> [file join $pnr_rpt_dir report_max_transition_pnr.rpt]}
reportDeCap > [file join $pnr_rpt_dir report_decap_pnr.rpt]

clearDrc
verify_drc -report [file join $pnr_rpt_dir report_drc_pnr.rpt]
verify_antenna -report [file join $pnr_rpt_dir report_antenna_pnr.rpt]
verifyConnectivity -type all -report [file join $pnr_rpt_dir report_connectivity_pnr.rpt]
verify_power_via -report [file join $pnr_rpt_dir verify_power_via_final.rpt]
reportGlobalNetConnect > [file join $pnr_rpt_dir report_globalnet_pnr.rpt]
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

setAnalysisMode -setup
set_analysis_view -setup view_slow -hold view_slow
write_sdf -view view_slow ${design}_WC.sdf
setAnalysisMode -hold
set_analysis_view -setup view_fast -hold view_fast
write_sdf -view view_fast ${design}_BC.sdf

exit
