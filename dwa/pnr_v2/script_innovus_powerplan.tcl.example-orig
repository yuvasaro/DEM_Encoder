add_tracks -pitch_pattern {{{M2 offset 0.12 {pitch 0.080 repeat 6} pitch 0.24}}}

clearGlobalNets
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
globalNetConnect VDD -type tiehi -pin VDD -inst *
globalNetConnect VSS -type tielo -pin VSS -inst *
applyGlobalNets

# Prefer square Vx cuts for PG vias. Bar (VxBAR) cuts streamOut as GDS 16:1
# (V1BAR) and fail Calibre GRVxBAR.EN/EX vs M1_U. Do NOT use editPowerVia
# -delete_vias + -add_vias with -skip_via_on_pin standardcell — that deletes
# followpin M1–M2 vias and never restores them (opens PG, breaks LVS).
setViaGenMode -reset
setViaGenMode -accuracy_effort high \
	-cutclass_preference square \
	-ignore_DRC false \
	-ignore_viarule_enclosure false \
	-invoke_verifyGeometry true \
	-optimize_cross_via true \
	-respect_stdcell_geometry true

setAddRingMode -ring_target default -extend_over_row 0 -ignore_rows 0 \
	-avoid_short 1 -skip_crossing_trunks none -stacked_via_top_layer LB \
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

addStripe -nets {VDD VSS} -layer JA -direction vertical -width 3 \
	-spacing 3 -set_to_set_distance 12 -extend_to design_boundary \
	-create_pins 0 -start_from left -switch_layer_over_obs false \
	-max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB \
	-padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB \
	-block_ring_bottom_layer_limit M1 -use_wire_group 0 \
	-snap_wire_center_to_grid None

setEndCapMode -bottomEdge HDBSLT20_CAPTM1_1 \
	-leftBottomCorner HDBSLT20_CAPTOUCR9M1_1 -leftEdge HDBSLT20_CAPR9_1 \
	-leftTopCorner HDBSLT20_CAPBOUCR9M1_1 \
	-rightBottomCorner HDBSLT20_CAPTOUCL9M1_1 \
	-rightBottomEdge HDBSLT20_CAPTOUCL9M1_1 -rightEdge HDBSLT20_CAPL9_1 \
	-rightTopCorner HDBSLT20_CAPBOUCL9M1_1 \
	-rightTopEdge HDBSLT20_CAPBOUCL9M1_1 -topEdge HDBSLT20_CAPBM1_1
addEndCap

setSrouteMode -viaConnectToShape {stripe}
sroute -connect {corePin} -layerChangeRange {M1(1) LB(10)} \
	-blockPinTarget {nearestTarget} -corePinTarget {firstAfterRowEnd} \
	-allowJogging 1 -crossoverViaLayerRange {M1(1) LB(10)} \
	-nets {VDD VSS} -allowLayerChange 1 -targetViaLayerRange {M1(1) LB(10)}

addStripe -nets {VDD VSS} -layer OI -direction horizontal -width 3 \
	-spacing 3 -set_to_set_distance 12 -extend_to design_boundary \
	-create_pins 1 -start_from bottom -switch_layer_over_obs false \
	-max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB \
	-padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB \
	-block_ring_bottom_layer_limit M1 -use_wire_group 0 \
	-snap_wire_center_to_grid None

editPowerVia -skip_via_on_pin Standardcell -bottom_layer JA -add_vias 1 -top_layer OI

fixVia -minStep
fixVia -minCut
setDontUse *ECO* true
setDontUse *MMCK* true
setDontUse *CLAMP* true
setDontUse *DICE* true
setDontUse FSDPRBQM8SS_DY2_4 true
# Library prefix is HDBSLT20 (the old HDBLVT* pattern matched nothing,
# IMPOPT-519). Ban scan-capable synchronizer flops with SI/SE; allow non-scan (HDBSLT20_SYNC*NS*).
setDontUse HDBSLT20_SYNC* true
setDontUse HDBSLT20_SYNC*NS* false
setRouteMode -earlyGlobalMaxRouteLayer 6
setPinAssignMode -maxLayer 6
setNanoRouteMode -routeTopRoutingLayer 6
setDesignMode -topRoutingLayer C4
setDesignMode -process 22 -flowEffort extreme
addWellTap -cell HDBSLT20_TAPSS -prefix WELLTAP \
	-cellInterval 159.5 -inRowOffset 5.104 -checkerboard

globalNetConnect VSS -inst * -override -pin VNW_N -type pgpin
globalNetConnect VSS -inst * -override -pin VPW_P -type pgpin
applyGlobalNets
set_verify_drc_mode -check_only default -disable_rules {} -exclude_pg_net false
colorizePowerMesh
# Use only supported Innovus 23.11 fixVia modes.  The old undocumented
# `fixVia -cutSpacing` did not provide a reliable repair path.
fixVia -short
fixVia -minStep
fixVia -minCut

# Hard gate: CUTSPACING on VSS is special-route power geometry and cannot be
# repaired later by signal ecoRoute.  Catch it immediately after powerplan.
set pg_rpt_dir [reports_dir pnr]
set powerplan_drc_rpt [file join $pg_rpt_dir report_drc_powerplan.rpt]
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
	puts "ERROR: powerplan has $vss_cutspacing_count VSS CUTSPACING violations — see $powerplan_drc_rpt"
	exit 1
}
puts "INFO: powerplan VSS CUTSPACING gate clean ($powerplan_drc_rpt)"
checkDesign -all
check_timing

# Hard gate on missing M1–M2 PG vias (the failure mode of the broken
# editPowerVia rebuild). Full PG connectivity is re-checked after place/route
# at signoff — dangling followpin stubs are expected before place.
set via_rpt [file join $pg_rpt_dir verify_power_via_powerplan.rpt]
verify_power_via -report $via_rpt
set fh [open $via_rpt r]
set txt [read $fh]
close $fh
if {![regexp {Found no problems or warnings} $txt]} {
	puts "ERROR: power via check failed after powerplan — see $via_rpt"
	exit 1
}
puts "INFO: powerplan power-via integrity OK ($via_rpt)"

defOut -floorplan -routing fp.def.gz
