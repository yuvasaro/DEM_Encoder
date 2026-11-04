# Floorplan
floorPlan -site GF22_SST -s 15 15 3.0 3.0 3.0 3.0

timeDesign -preplace -prefix preplace

globalNetConnect VDD -type pgpin -pin VDD -inst * -verbose
globalNetConnect VSS -type pgpin -pin VSS -inst * -verbose
globalNetConnect VDD -type pgpin -pin VNW_N -inst * -verbose
globalNetConnect VSS -type pgpin -pin VPW_P -inst * -verbose

# addRing -nets {VDD VSS} -type core_rings -follow core -layer {top M1 bottom M1 left M2 right M2} -width {top 0.5 bottom 0.5 left 0.5 right 0.5} -spacing {top 0.45 bottom 0.45 left 0.45 right 0.45} -offset {top 0.2 bottom 0.2 left 0.2 right 0.2} -center 0 -threshold 0 -jog_distance 0 -snap_wire_center_to_grid None
addRing -nets {VDD VSS} -type core_rings -follow core -layer {top M1 bottom M1 left M2 right M2} -width {top 0.5 bottom 0.5 left 0.5 right 0.5} -spacing {top 0.5 bottom 0.5 left 0.5 right 0.5} -offset {top 1 bottom 0.5 left 0.5 right 0.5} -center 0 -threshold 0 -jog_distance 0 -snap_wire_center_to_grid None

# addStripe -nets {VDD VSS} -layer C2 -direction vertical -width 0.5 -spacing 0.5 -number_of_sets 1 -start_from left -start 5.74 -switch_layer_over_obs false -max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB -padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB -block_ring_bottom_layer_limit M1 -use_wire_group 0 -snap_wire_center_to_grid None
# addStripe -nets {VDD VSS} -layer C2 -direction vertical -width 0.5 -spacing 1 -number_of_sets 1 -start_from left -start 6.54 -switch_layer_over_obs false -max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB -padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB -block_ring_bottom_layer_limit M1 -use_wire_group 0 -snap_wire_center_to_grid None
addStripe -nets {VDD VSS} -layer C2 -direction vertical -width 0.5 -spacing 1 -number_of_sets 1 -start_from left -start_offset 6.54 -switch_layer_over_obs false -max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB -padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB -block_ring_bottom_layer_limit M1 -use_wire_group 0 -snap_wire_center_to_grid None

# createPGPin VDD -net VDD -geom C2 5.79 10.9 6.19 11.3
# createPGPin VSS -net VSS -geom C2 6.79 11.84 7.19 12.24
# createPGPin VDD -net VDD -geom C2 6.59 11.62 6.99 12.02
# createPGPin VSS -net VSS -geom C2 8.09 12.57 8.49 12.97
createPGPin VDD -net VDD -geom C2 9.609 18.409 10.009 18.809
createPGPin VSS -net VSS -geom C2 11.108 19.400 11.508 19.800

# addEndCap -coreBoundaryOnly -prefix BOUNDARY_ENDCAP
# addWellTap -cell HDBLVT20_TAPSS -prefix TAPSS -cellInterval 5.15 -checkerBoard -fixedGap
addWellTap -cell HDBLVT20_TAPSS -prefix TAPSS -cellInterval 6 -checkerBoard -fixedGap

# sroute 
# -connect { corePin floatingStripe } -corePinTarget { ring stripe } -layerChangeRange { M1 C2 } -nets { VDD VSS } -allowJogging 1

setSrouteMode -viaConnectToShape {stripe}
sroute -connect {corePin} -layerChangeRange {M1(1) LB(10)} \
        -blockPinTarget {nearestTarget} -corePinTarget {firstAfterRowEnd} \
        -allowJogging 1 -crossoverViaLayerRange {M1(1) LB(10)} \
        -nets {VDD VSS} -allowLayerChange 1 -targetViaLayerRange {M1(1) LB(10)}

