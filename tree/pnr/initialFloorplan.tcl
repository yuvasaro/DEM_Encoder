# Floorplan
#
# Brought in line with dwa/pnr after the DWA flow went LVS-clean. Three things
# changed from the June version of this file, and all three matter:
#
#  1. HDBLVT20_TAPSS well taps and the endcap ring are now placed. This is a
#     FLIP-WELL library: the NMOS bulk is VNW_N, the PMOS bulk is VPW_P, and
#     both sit on VSS. TAPSS is what makes that connection -- it carries
#     *.CONNECT VSS VPW_P and *.CONNECT VSS VNW_N -- and it makes it in the
#     well region, in silicon. Without a single TAPSS in the design, nothing
#     biases the wells. The June run placed none (7 in dwa_encoder, 0 in
#     tree_encoder), which is why the two area numbers were never comparable.
#
#  2. The globalNetConnect lines for VNW_N and VPW_P are GONE. Those pins are
#     "physical_connection : device_layer" in the .lib: there is no routable
#     pin to connect, Innovus will not route them, and naming them here only
#     puts a net on a pin that does not exist. Worse, the June route.tcl put
#     VNW_N on VDD and VPW_P on VSS, which is backwards for a flip well on
#     both counts. The strap is TAPSS's job; the Verilog side is handled by
#     tie_well_pins_to_vss() in ../run_flow.sh so v2lvs emits the bulk
#     connections for LVS.
#
#  3. sroute is now the explicit corePin form, so the standard-cell rails reach
#     the stripes through real vias on a defined layer range.
floorPlan -site GF22_SST -r 1 0.50 2.0 2.0 2.0 2.0

timeDesign -preplace -prefix preplace

clearGlobalNets
globalNetConnect VDD -type pgpin -pin VDD -inst * -verbose
globalNetConnect VSS -type pgpin -pin VSS -inst * -verbose
globalNetConnect VDD -type tiehi -pin VDD -inst *
globalNetConnect VSS -type tielo -pin VSS -inst *
applyGlobalNets

addRing -nets {VDD VSS} -type core_rings -follow core -layer {top M1 bottom M1 left M2 right M2} -width {top 0.5 bottom 0.5 left 0.5 right 0.5} -spacing {top 0.2 bottom 0.2 left 0.2 right 0.2} -offset {top 0.2 bottom 0.2 left 0.2 right 0.2} -center 0 -threshold 0 -jog_distance 0 -snap_wire_center_to_grid None

addStripe -nets {VDD VSS} -layer C2 -direction vertical -width 0.5 -spacing 1.0 -number_of_sets 2 -start_from left -switch_layer_over_obs false -max_same_layer_jog_length 2 -padcore_ring_top_layer_limit LB -padcore_ring_bottom_layer_limit M1 -block_ring_top_layer_limit LB -block_ring_bottom_layer_limit M1 -use_wire_group 0 -snap_wire_center_to_grid None

#-----------------------------------------------------------------------------
# Top-level PG pins.
#
# These are not cosmetic. They become the PINS entries for VDD and VSS in the
# DEF, which is what gives the Quantus DSPF its VDD and VSS ports -- without
# them ../../tree/spectre has no supplies to connect and the whole post-layout
# Spectre flow is dead on arrival. They are also what
# `write_lef_abstract -stripePin -PGPinLayers {4}` writes out.
#
# dwa/pnr hard-codes two C2 squares that were picked in the GUI for that
# floorplan. Those coordinates do not transfer to a different die, so place
# each pin on an actual C2 stripe of its own net instead.
#
# If dbGet's attribute path has drifted in your Innovus version this errors out
# rather than quietly skipping the pins. The fallback is the dwa approach: open
# the GUI, hover a C2 VDD stripe and a C2 VSS stripe, read off a 0.4 x 0.4
# square on each, and replace the two calls at the bottom of this block with
#   createPGPin VDD -net VDD -geom C2 <llx> <lly> <urx> <ury>
#   createPGPin VSS -net VSS -geom C2 <llx> <lly> <urx> <ury>
#-----------------------------------------------------------------------------
proc pg_pin_box_on_stripe {netName layerName {side 0.4} {up 1.0}} {
  set net [dbGet -p top.nets.name $netName]
  if {$net eq "0x0" || $net eq ""} {
    error "pg_pin_box_on_stripe: no net named $netName"
  }
  foreach sw [dbGet $net.sWires -e] {
    if {[dbGet $sw.layer.name] ne $layerName} { continue }
    set llx [dbGet $sw.box_llx]
    set lly [dbGet $sw.box_lly]
    set urx [dbGet $sw.box_urx]
    set ury [dbGet $sw.box_ury]
    # vertical stripe: narrow in x, tall in y
    if {[expr {$ury - $lly}] <= [expr {$urx - $llx}]} { continue }
    set y0 [expr {$lly + $up}]
    if {[expr {$y0 + $side}] > $ury} { set y0 [expr {$lly + ($ury - $lly - $side) / 2.0}] }
    set cx [expr {($llx + $urx) / 2.0}]
    return [list [expr {$cx - $side / 2.0}] $y0 \
                 [expr {$cx + $side / 2.0}] [expr {$y0 + $side}]]
  }
  error "pg_pin_box_on_stripe: no vertical $layerName stripe found on $netName"
}

foreach pgNet {VDD VSS} {
  if {[catch {pg_pin_box_on_stripe $pgNet C2} box]} {
    puts "ERROR: could not place the $pgNet PG pin automatically: $box"
    puts "ERROR: see the comment above this block in initialFloorplan.tcl --"
    puts "ERROR: the DSPF will have no $pgNet port until this is fixed."
    error "PG pin placement failed for $pgNet"
  }
  puts "PG pin: $pgNet on C2 at \[$box\]"
  eval createPGPin $pgNet -net $pgNet -geom C2 $box
}

#-----------------------------------------------------------------------------
# Well taps and endcaps. cellInterval 30 is the dwa setting; inRowOffset keeps
# the checkerboard off the row ends where the endcaps go.
#-----------------------------------------------------------------------------
addWellTap -cell HDBLVT20_TAPSS -prefix TAPSS -cellInterval 30 -checkerBoard -fixedGap -inRowOffset 5.15
addEndCap

setSrouteMode -viaConnectToShape {stripe}
sroute -connect {corePin} -layerChangeRange {M1(1) LB(10)} \
        -blockPinTarget {nearestTarget} -corePinTarget {firstAfterRowEnd} \
        -allowJogging 1 -crossoverViaLayerRange {M1(1) LB(10)} \
        -nets {VDD VSS} -allowLayerChange 1 -targetViaLayerRange {M1(1) LB(10)}
