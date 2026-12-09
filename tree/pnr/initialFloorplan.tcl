# Floorplan
floorPlan -site GF22_SST -r 1 0.3 2.5 2.5 2.5 2.5

timeDesign -preplace -prefix preplace

clearGlobalNets
globalNetConnect VDD -type pgpin -pin VDD -inst * -verbose
globalNetConnect VSS -type pgpin -pin VSS -inst * -verbose
globalNetConnect VDD -type tiehi -pin VDD -inst *
globalNetConnect VSS -type tielo -pin VSS -inst *
applyGlobalNets

addRing -nets {VDD VSS} -type core_rings -follow core -layer {top M1 bottom M1 left M2 right M2} -width {top 0.5 bottom 0.5 left 0.5 right 0.5} -spacing {top 0.5 bottom 0.5 left 0.5 right 0.5} -offset {top 0.5 bottom 0.5 left 0.5 right 0.5} -center 0 -threshold 0 -jog_distance 0 -snap_wire_center_to_grid None

addStripe -nets {VDD VSS} -layer C2 -direction vertical -width 0.5 -spacing 1 -number_of_sets 1 -start_from left -start_offset 4.0 -switch_layer_over_obs false -max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB -padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB -block_ring_bottom_layer_limit M1 -use_wire_group 0 -snap_wire_center_to_grid None

createPGPin VDD -net VDD -geom C2 6.602 11.755 7.002 12.155
createPGPin VSS -net VSS -geom C2 8.102 12.758 8.502 13.158

addWellTap -cell HDBLVT20_TAPSS -prefix TAPSS -cellInterval 30 -checkerBoard -fixedGap -inRowOffset 4.75
addEndCap

setSrouteMode -viaConnectToShape {stripe}
sroute -connect {corePin} -layerChangeRange {M1(1) LB(10)} \
        -blockPinTarget {nearestTarget} -corePinTarget {firstAfterRowEnd} \
        -allowJogging 1 -crossoverViaLayerRange {M1(1) LB(10)} \
        -nets {VDD VSS} -allowLayerChange 1 -targetViaLayerRange {M1(1) LB(10)}
