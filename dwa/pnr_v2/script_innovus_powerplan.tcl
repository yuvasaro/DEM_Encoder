# ---------------------------------------------------------------------------
# Power plan for dwa_encoder.
#
# Changes from the example, all of them necessary:
#
#  * Well bias. The example tied BOTH VNW_N and VPW_P to VSS. VNW_N is the
#    N-well under the NMOS devices in this flip-well library and must go to
#    VDD. With both on VSS every transistor body ends up on the wrong rail and
#    Calibre reports "missing connection ... :b" on VSS for essentially every
#    device in the design. This is the exact bug that blocked LVS on the pnr/
#    flow for six weeks.
#  * Stripe scale. The example put 3 um wide JA and OI stripes on a 12 um pitch
#    across a 1600 x 430 um die. On a 15 um core those are wider than the thing
#    being powered. Replaced with C2 verticals at this design's scale, matching
#    the validated pnr/ flow.
#  * Tap interval. 159.5 um on a 15 um core inserts nothing. Now 6 um.
#  * Cell names. Endcap, tap, fill and decap cells were HDBSLT20_* (ULVT).
#    They are HDBLVT20_* here, and the exact suffixes are discovered from the
#    loaded library rather than hardcoded, because the two libraries do not use
#    the same drive-strength naming.
#  * Dropped: editPowerVia JA->OI (no JA/OI stripes any more) and
#    colorizePowerMesh (this flow streams out with the colorless layermap, the
#    same one the working LVS setup uses).
# ---------------------------------------------------------------------------

clearGlobalNets
globalNetConnect VDD -type pgpin -pin VDD   -inst *
globalNetConnect VSS -type pgpin -pin VSS   -inst *
globalNetConnect VDD -type pgpin -pin VNW_N -inst *
globalNetConnect VSS -type pgpin -pin VPW_P -inst *
globalNetConnect VDD -type tiehi -pin VDD   -inst *
globalNetConnect VSS -type tielo -pin VSS   -inst *
applyGlobalNets

# Prefer square Vx cuts for PG vias. Bar (VxBAR) cuts streamOut as GDS 16:1
# (V1BAR) and fail Calibre GRVxBAR.EN/EX vs M1_U. Do NOT use editPowerVia
# -delete_vias + -add_vias with -skip_via_on_pin standardcell — that deletes
# followpin M1-M2 vias and never restores them (opens PG, breaks LVS).
setViaGenMode -reset
setViaGenMode -accuracy_effort high \
	-cutclass_preference square \
	-ignore_DRC false \
	-ignore_viarule_enclosure false \
	-invoke_verifyGeometry true \
	-optimize_cross_via true \
	-respect_stdcell_geometry true

setAddRingMode -ring_target default -extend_over_row 0 -ignore_rows 0 \
	-avoid_short 1 -skip_crossing_trunks none -stacked_via_top_layer C4 \
	-stacked_via_bottom_layer M1 -via_using_exact_crossover_size 1 \
	-orthogonal_only true -skip_via_on_pin {standardcell} \
	-skip_via_on_wire_shape {noshape}
addRing -nets {VDD VSS} -type core_rings -follow core \
	-layer {top C1 bottom C1 left C2 right C2} \
	-width {top 0.3 bottom 0.3 left 0.3 right 0.3} \
	-spacing {top 0.3 bottom 0.3 left 0.3 right 0.3} \
	-offset {top 1 bottom 0.5 left 0.5 right 0.5} \
	-center 0 -threshold 0 -jog_distance 0 -snap_wire_center_to_grid None

setAddStripeMode -ignore_block_check false -break_at none \
	-route_over_rows_only false -rows_without_stripes_only false \
	-extend_to_closest_target none -stop_at_last_wire_for_area false \
	-partial_set_thru_domain false -ignore_nondefault_domains false \
	-trim_antenna_back_to_shape none -spacing_type edge_to_edge \
	-spacing_from_block 0 -stripe_min_length stripe_width \
	-stacked_via_top_layer C4 -stacked_via_bottom_layer M1 \
	-via_using_exact_crossover_size true -split_vias false \
	-orthogonal_only true -allow_jog {padcore_ring block_ring} \
	-skip_via_on_pin {standardcell} -skip_via_on_wire_shape {noshape}

# C2 verticals, two VDD/VSS pairs across the core. Widen or add sets only if
# IR drop analysis asks for it; on a 78-instance block this is already ample.
addStripe -nets {VDD VSS} -layer C2 -direction vertical -width 0.5 \
	-spacing 1.0 -set_to_set_distance 6 -extend_to design_boundary \
	-create_pins 1 -start_from left -switch_layer_over_obs false \
	-max_same_layer_jog_length 2 -padcore_ring_top_layer_limit C4 \
	-padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit C4 \
	-block_ring_bottom_layer_limit M1 -use_wire_group 0 \
	-snap_wire_center_to_grid None

# ---- Boundary (endcap) cells ----
# Row-end and corner well-boundary cells. These carry the well straps that make
# the wells continuous to the taps, so a design without them has floating
# bodies even when the taps are correct. The LVT set is checked for existence
# first: the example's HDBSLT20 corner cell list is not bit-for-bit the same
# here, and setEndCapMode fails hard on a cell that does not exist.
set endcap_spec [list \
	-bottomEdge         ${lib_prefix}_CAPTM1_1 \
	-topEdge            ${lib_prefix}_CAPBM1_1 \
	-leftEdge           ${lib_prefix}_CAPR9_1 \
	-rightEdge          ${lib_prefix}_CAPL9_1 \
	-leftBottomCorner   ${lib_prefix}_CAPTOUCR9M1_1 \
	-leftTopCorner      ${lib_prefix}_CAPBOUCR9M1_1 \
	-rightBottomCorner  ${lib_prefix}_CAPTOUCL9M1_1 \
	-rightTopCorner     ${lib_prefix}_CAPBOUCL9M1_1]

set endcap_cells {}
foreach {opt cell} $endcap_spec {
	lappend endcap_cells $cell
}
if {[lib_cells_all_exist $endcap_cells]} {
	eval setEndCapMode $endcap_spec
	addEndCap
	puts "INFO: endcap cells inserted"
} else {
	puts "ERROR: one or more ${lib_prefix} endcap cells are missing (see WARN lines above)."
	puts "ERROR: list the real names with:  get_db base_cells ${lib_prefix}_CAP* -if {.name == \"*\"}"
	puts "ERROR: then fix endcap_spec in script_innovus_powerplan.tcl."
	exit 1
}

# ---- Well taps ----
set tap_cells [lib_cells_required "well tap" [list ${lib_prefix}_TAPSS]]
addWellTap -cell [lindex $tap_cells 0] -prefix WELLTAP \
	-cellInterval 6 -checkerBoard -fixedGap

# Re-assert so the endcap and tap cells just added get their rails and wells.
applyGlobalNets

setSrouteMode -viaConnectToShape {stripe}
sroute -connect {corePin} -layerChangeRange {M1(1) C4(6)} \
	-blockPinTarget {nearestTarget} -corePinTarget {firstAfterRowEnd} \
	-allowJogging 1 -crossoverViaLayerRange {M1(1) C4(6)} \
	-nets {VDD VSS} -allowLayerChange 1 -targetViaLayerRange {M1(1) C4(6)}

fixVia -minStep
fixVia -minCut

# ---- Routing limits ----
setRouteMode -earlyGlobalMaxRouteLayer 6
setPinAssignMode -maxLayer 6
setNanoRouteMode -routeTopRoutingLayer 6
setDesignMode -topRoutingLayer C4
setDesignMode -process 22 -flowEffort extreme

# Generic don't-use patterns kept from the example. The example's
# HDBSLT20_SYNC* and FSDPRBQM8SS_DY2_4 lines are dropped: wrong library, and
# this design has no synchronizer or scan cells.
setDontUse *ECO* true
setDontUse *MMCK* true
setDontUse *CLAMP* true
setDontUse *DICE* true

fixVia -short
fixVia -minStep
fixVia -minCut

# ---- Hard gate on PG geometry ----
# CUTSPACING on VSS is special-route power geometry and cannot be repaired
# later by signal ecoRoute, so catch it here rather than at signoff.
set pg_rpt_dir [reports_dir pnr]
set powerplan_drc_rpt [file join $pg_rpt_dir report_drc_powerplan.rpt]
set_verify_drc_mode -check_only default -disable_rules {} -exclude_pg_net false
clearDrc
verify_drc -check_only special -report $powerplan_drc_rpt
set fh [open $powerplan_drc_rpt r]
set powerplan_drc_txt [read $fh]
close $fh
set vss_cutspacing_count 0
foreach line [split $powerplan_drc_txt \n] {
	if {[regexp {^CUTSPACING:.*Special Wire of Net VSS} $line]} {
		incr vss_cutspacing_count
	}
}
if {$vss_cutspacing_count > 0} {
	puts "ERROR: powerplan has $vss_cutspacing_count VSS CUTSPACING violations - see $powerplan_drc_rpt"
	exit 1
}
puts "INFO: powerplan VSS CUTSPACING gate clean ($powerplan_drc_rpt)"

checkDesign -all
check_timing

# Hard gate on missing M1-M2 PG vias. Dangling followpin stubs are expected
# before placement; full PG connectivity is re-checked after route.
set via_rpt [file join $pg_rpt_dir verify_power_via_powerplan.rpt]
verify_power_via -report $via_rpt
set fh [open $via_rpt r]
set txt [read $fh]
close $fh
if {![regexp {Found no problems or warnings} $txt]} {
	puts "ERROR: power via check failed after powerplan - see $via_rpt"
	exit 1
}
puts "INFO: powerplan power-via integrity OK ($via_rpt)"

defOut -floorplan -routing fp.def.gz
saveDesign chkpoint_innovus_powerplan
