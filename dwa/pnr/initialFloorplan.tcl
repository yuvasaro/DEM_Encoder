# Floorplan
floorPlan -site GF22_SST -r 1 0.50 2.0 2.0 2.0 2.0

timeDesign -preplace -prefix preplace

globalNetConnect VDD -type pgpin -pin VDD -inst * -verbose
globalNetConnect VSS -type pgpin -pin VSS -inst * -verbose
globalNetConnect VDD -type tiehi -pin VDD -inst *
globalNetConnect VSS -type tielo -pin VSS -inst *
globalNetConnect VSS -inst * -override -pin VNW_N -type pgpin
globalNetConnect VSS -inst * -override -pin VPW_P -type pgpin

addRing -nets {VDD VSS} -type core_rings -follow core -layer {top M1 bottom M1 left M2 right M2} -width {top 0.5 bottom 0.5 left 0.5 right 0.5} -spacing {top 0.2 bottom 0.2 left 0.2 right 0.2} -offset {top 0.2 bottom 0.2 left 0.2 right 0.2} -center 0 -threshold 0 -jog_distance 0 -snap_wire_center_to_grid None

addStripe -nets {VDD VSS} -layer C2 -direction vertical -width 0.5 -spacing 1.0 -number_of_sets 2 -start_from left -switch_layer_over_obs false -max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB -padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB -block_ring_bottom_layer_limit M1 -use_wire_group 0 -snap_wire_center_to_grid None

createPGPin VDD -net VDD -geom C2 8.556 10.8 9.056 11.2
createPGPin VSS -net VSS -geom C2 3.588 10.8 4.088 11.2

addWellTap -cell HDBLVT20_TAPSS -cellInterval 30

sroute
