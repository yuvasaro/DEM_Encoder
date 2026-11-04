################################################################################
# Golden 3 GHz GF22FDX place/CTS/route flow.
# Combines the i_sclk-at-port interface model with selected pnr_v9 RFL practices.
################################################################################

setDesignMode -process 22 -flowEffort standard

source report_timing_debug.tcl
source report_io_debug.tcl

# SOCV/LVF + AG2 aging (SSG/FFG from gf22nsdvlogl20hdl116a_AG2_Derate_Values.csv).
setAnalysisMode -analysisType onChipVariation -socv true -cppr both
setDelayCalMode -socv_lvf_mode early_late
setDelayCalMode -socv_use_lvf_tables all
catch {setDelayCalMode -equivalent_waveform_model propagation}
catch {setDelayCalMode -ewm_type moments}
if {[file readable apply_timing_derates.tcl]} {
	source apply_timing_derates.tcl
}

# Prefer stronger CTS drives (v7-style) for a shallower tree; keep clock-special
# _S_ cells for leaf flexibility. Drop INV_S_4/_5/_6 to raise the min drive.
set cts_buf_cells {
	HDBSLT20_BUF_S_8 HDBSLT20_BUF_S_10 HDBSLT20_BUF_S_12
	HDBSLT20_BUF_8 HDBSLT20_BUF_10 HDBSLT20_BUF_12
	HDBSLT20_BUF_16 HDBSLT20_BUF_16P5 HDBSLT20_BUF_24
}
set cts_inv_cells {
	HDBSLT20_INV_S_8 HDBSLT20_INV_S_10 HDBSLT20_INV_S_12
}
set hold_delay_cells {
	HDBSLT20_DEL_L4D50_1 HDBSLT20_DEL_L4D50_2 HDBSLT20_DEL_L4D50_4 HDBSLT20_DEL_L4D50_8
	HDBSLT20_DEL_L4D75_1 HDBSLT20_DEL_L4D75_2 HDBSLT20_DEL_L4D75_4 HDBSLT20_DEL_L4D75_8
	HDBSLT20_DEL_L4D100_1 HDBSLT20_DEL_L4D100_2 HDBSLT20_DEL_L4D100_4 HDBSLT20_DEL_L4D100_8
	HDBSLT20_DEL_L6D125_1 HDBSLT20_DEL_L6D125_2 HDBSLT20_DEL_L6D125_4 HDBSLT20_DEL_L6D125_8
	HDBSLT20_DEL_L6D150_1 HDBSLT20_DEL_L6D150_2 HDBSLT20_DEL_L6D150_4 HDBSLT20_DEL_L6D150_8
}

# Placement: retain the 0.4 density setting from the clean v7 baseline.
setPlaceMode -place_global_cong_effort high
setPlaceMode -place_global_max_density 0.3
setPlaceMode -place_global_uniform_density true
place_opt_design
saveDesign chkpoint_innovus_place
report_timing_debug place
report_io_debug place

# Clock tree.
setAnalysisMode -cppr both
# Keep CTS preferred layers within the NanoRoute limit of layer 6 (C4).
# The previous 6/7 preference triggered IMPCCOPT-5067/1361 correlation warnings
# because routing is capped at C4 (setDesignMode -topRoutingLayer C4).
create_route_type -name cts_trunk_type \
	-top_preferred_layer 6 -bottom_preferred_layer 5 \
	-non_default_rule cts_2w2s -shield_net VSS
create_route_type -name cts_leaf_type \
	-top_preferred_layer 6 -bottom_preferred_layer 5
create_route_type -name cts_top_type \
	-top_preferred_layer 6 -bottom_preferred_layer 5 \
	-non_default_rule cts_2w2s -shield_net VSS

set_ccopt_property -net_type trunk route_type cts_trunk_type
set_ccopt_property -net_type leaf  route_type cts_leaf_type
set_ccopt_property -net_type top   route_type cts_top_type
set_ccopt_mode -route_top_top_preferred_layer 6 -route_top_bottom_preferred_layer 5
set_ccopt_property target_max_trans 0.040
set_ccopt_property target_skew 0.015
set_ccopt_property buffer_cells $cts_buf_cells
set_ccopt_property inverter_cells $cts_inv_cells
set_ccopt_property use_inverters true

# v11 trees were ~27 stages / ~220 ps deep with early launch/capture divergence
# (CPPR reclaimed only ~2 ps); cap latency to shrink uncommon-path skew and OCV.
set_ccopt_property target_insertion_delay 0.150

# Keep all interface assertions referenced to the physical i_sclk port.
set_db cts_update_io_latency false
catch {set_ccopt_property update_io_latency false}
create_ccopt_clock_tree_spec
# Let optimization schedule capture-clock delays intentionally instead of
# relying on accidental tree imbalance (v11 worst setup path got +52 ps of it).
setOptMode -usefulSkew true
catch {setOptMode -usefulSkewCCOpt medium}
clock_opt_design
optDesign -postCTS

set_interactive_constraint_modes [all_constraint_modes -active]
catch {reset_clock_latency -source [get_ports i_sclk]}
set_clock_latency -source 0 -clock core_clk [get_ports i_sclk]

# Unlike pnr_v9, do not ignore in2reg/reg2out: those paths define the contract.
setOptMode -holdFixingCells $hold_delay_cells
setOptMode -fixFanoutLoad true
optDesign -postCTS -hold
catch {report_ccopt_clock_trees -histograms -file report_clock_trees_postcts.rpt}
saveDesign chkpoint_innovus_postcts
report_timing_debug postcts
report_io_debug postcts

# SI-aware routing and post-route optimization.
setAnalysisMode -analysisType onChipVariation -socv true -cppr both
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
# Secondary: improve signal Via1 landings for production Calibre GRVx.EN/EX
# (smoke had none; still cheap insurance vs square-V1 enclosure).
setNanoRouteMode -droutePostRouteSwapVia true
setNanoRouteMode -drouteUseMultiCutViaEffort medium
setNanoRouteMode -routeWithViaInPin 1:1
setNanoRouteMode -routeWithViaOnlyForStandardCellPin 1:1
catch {setNanoRouteMode -routeUseAutoVia true}
# Deferred: completed smoke PnR did not use this; re-enable on next full PnR.
# catch {setNanoRouteMode -route_with_via_in_pin true}
setNanoRouteMode -routeEnforceNdrOnSpecialNetWire true
setNanoRouteMode -drouteFixAntenna true
setOptMode -opt_setup_target_slack 0.05
catch {setOptMode -usefulSkewPostRoute true}

routeDesign -trackOpt
setExtractRCMode -engine postRoute -effortLevel high \
	-total_c_th 0 -relative_c_th 1 -coupling_c_th 0.1 \
	-lefTechFileMap $pdk_path/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_qrc_leftech.map
optDesign -postRoute
setOptMode -opt_hold_cells $hold_delay_cells
# Over-fix hold so post-fill ecoRoute drift stays positive (v12_0p3: +15 ps
# pre-fill -> -9 ps final).
setOptMode -opt_hold_target_slack 0.020
optDesign -postRoute -hold

# One extra guarded post-route pass if setup is still negative (pnr_v9
# plateaued at WNS -36 ps; this is cheap insurance, not a redesign).
set worst_late_paths [report_timing -collection -late -max_paths 1]
if {[sizeof_collection $worst_late_paths] > 0 \
		&& [get_property [index_collection $worst_late_paths 0] slack] < 0} {
	puts "INFO: post-route setup WNS still negative; running one more opt pass"
	optDesign -postRoute
	optDesign -postRoute -hold
}
saveDesign chkpoint_innovus_postroute
report_timing_debug postroute
report_io_debug postroute

# Fixed-layout IO delay sweep after postroute only (plus pex_sta later).
# Restore seed constraints inside sweep_io_windows.tcl.
set_interactive_constraint_modes [all_constraint_modes -active]
catch {reset_clock_latency -source [get_ports $clock_port]}
set_clock_latency -source 0 -clock core_clk [get_ports $clock_port]
set ::io_sweep_outdir [file join $reports_root timing postroute io]
if {[catch {source sweep_io_windows.tcl} sweep_msg]} {
	puts "SWEEP_FAILED (postroute): $sweep_msg"
}

# Fill and final detail-route repair.
set_db add_fillers_prefix FILL
set_db add_fillers_cells {
	HDBSLT20_FILL128 HDBSLT20_FILL64 HDBSLT20_FILL32 HDBSLT20_FILL16
	HDBSLT20_FILL12 HDBSLT20_FILL8 HDBSLT20_FILL6 HDBSLT20_FILL5
	HDBSLT20_FILL4 HDBSLT20_FILL3 HDBSLT20_FILL2 HDBSLT20_FILL1
}
addDeCapCellCandidates HDBSLT20_DCAP_V4_5 2.484859
addDeCapCellCandidates HDBSLT20_DCAP_V4_8 3.320826
addDeCapCellCandidates HDBSLT20_DCAP_V4_16 5.530273
addDeCapCellCandidates HDBSLT20_DCAP_V4_32 9.891576
addDeCapCellCandidates HDBSLT20_DCAP_V4_64 18.65915
addFiller
ecoRoute -target
clearDrc
verify_drc
ecoRoute -fix_drc

# pnr_v9 left residual C3-vs-VDD shorts after a single ecoRoute -fix_drc pass
# (pnr_v9/report_drc_pnr.rpt). Repeat detail-route repair while violations
# remain, up to two extra passes.
proc drc_is_clean {} {
	clearDrc
	verify_drc -report drc_check_tmp.rpt
	set fp [open drc_check_tmp.rpt r]
	set txt [read $fp]
	close $fp
	return [expr {[string first "No DRC violations were found" $txt] >= 0}]
}
for {set drc_pass 0} {$drc_pass < 2} {incr drc_pass} {
	if {[drc_is_clean]} { break }
	puts "INFO: DRC violations remain after pass $drc_pass; rerunning ecoRoute -fix_drc"
	ecoRoute -fix_drc
}

# v11 lost hold after addFiller/ecoRoute because nothing re-optimized post-fill
# (post-route hold WNS -0.000/-0.001 degraded to -0.003/-0.012 in the final
# reports). Re-run hold and setup ECO on the filled, routed database, then
# repair fill/routing again.
optDesign -postRoute -hold
optDesign -postRoute
addFiller
ecoRoute -target
for {set drc_pass 0} {$drc_pass < 2} {incr drc_pass} {
	if {[drc_is_clean]} { break }
	puts "INFO: DRC violations remain after post-fill ECO pass $drc_pass; rerunning ecoRoute -fix_drc"
	ecoRoute -fix_drc
}

# Hold-last: setup opt / fill above can re-open short DEM->RES_EST hold paths.
# Do not run setup opt after this pass.
optDesign -postRoute -hold
ecoRoute -target
for {set drc_pass 0} {$drc_pass < 2} {incr drc_pass} {
	if {[drc_is_clean]} { break }
	puts "INFO: DRC violations remain after hold-last ECO pass $drc_pass; rerunning ecoRoute -fix_drc"
	ecoRoute -fix_drc
}
saveDesign chkpoint_innovus_fill_test
report_timing_debug fill_test
report_io_debug fill_test




# Reassert port-zero source latency before every final timing deliverable.
set_interactive_constraint_modes [all_constraint_modes -active]
catch {reset_clock_latency -source [get_ports $clock_port]}
set_clock_latency -source 0 -clock core_clk [get_ports $clock_port]

source report_io_timing.tcl
set pnr_rpt_dir [reports_dir pnr]
report_area  > [file join $pnr_rpt_dir report_area_pnr.rpt]
report_power > [file join $pnr_rpt_dir report_power_pnr.rpt]
catch {report_ccopt_clock_trees -histograms -file [file join $pnr_rpt_dir report_clock_trees_final.rpt]}
catch {report_constraint -all_violators -drv_violation_type max_transition \
	> [file join $pnr_rpt_dir report_max_transition_pnr.rpt]}

clearDrc
verify_drc -report [file join $pnr_rpt_dir report_drc_pnr.rpt]
verify_antenna -report [file join $pnr_rpt_dir report_antenna_pnr.rpt]
verifyConnectivity -report [file join $pnr_rpt_dir report_connectivity_pnr.rpt]
reportDeCap > [file join $pnr_rpt_dir report_decap_pnr.rpt]
saveDesign chkpoint_innovus

# This is an implementation-candidate GDS. GF signoff DRC/LVS/PEX/STA remains
# mandatory before it may be labelled tape-out-ready.
# IO delay sweep is intentionally not repeated here — only after postroute and pex_sta.
streamOut output_innovus.gds.gz \
	-mapFile $pdk_path/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_edi2gds_colored.layermap \
	-merge [list "$logic_lib_path/gds/gf22nsdvlogl20hdl116a.gds"]
saveNetlist output_innovus.v
saveNetlist -phys output_innovus_phys.v
exit
