# DRC
verifyGeometry -report ${design}.drc.rpt
verifyConnectivity

# The DSPF's VDD and VSS ports come from the DEF PINS section, which comes from
# the createPGPin calls in initialFloorplan.tcl. If they are missing, every
# downstream step still "succeeds" and the Spectre testbench then has no
# supplies to connect, so fail here instead.
set pgPins {}
foreach pgNet {VDD VSS} {
  if {[llength [dbGet -e top.terms.name $pgNet]] == 0} {
    lappend pgPins $pgNet
  }
}
if {[llength $pgPins] > 0} {
  puts "ERROR: no top-level PG pin for: $pgPins"
  puts "ERROR: ../extraction will produce a DSPF with no supply ports."
  puts "ERROR: see the PG pin block in initialFloorplan.tcl."
  error "missing PG pins: $pgPins"
}

# Well taps. In this flip-well library HDBLVT20_TAPSS is the only thing that
# biases VNW_N and VPW_P, and it does it in silicon. Zero taps is not a
# warning, it is a broken design -- the June tree_encoder run had none.
set nTap [llength [dbGet -e top.insts.cell.name HDBLVT20_TAPSS]]
puts "HDBLVT20_TAPSS instances: $nTap"
if {$nTap == 0} {
  error "no HDBLVT20_TAPSS placed -- the wells are unbiased. See initialFloorplan.tcl."
}

# Timing report
report_timing -max_paths 5 > ${design}.post_route.timing.rpt

# Power report
report_power -outfile ${design}.post_route.power.rpt

# Design report
summaryReport -nohtml -outfile ${design}.post_route.summary.rpt

