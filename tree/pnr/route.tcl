# Routing
setNanoRouteMode -quiet -drouteAllowMergedWireAtPin false
setNanoRouteMode -quiet -drouteFixAntenna true
setNanoRouteMode -quiet -routeWithTimingDriven true
setNanoRouteMode -quiet -routeWithSiDriven true
setNanoRouteMode -quiet -routeSiEffort medium
setNanoRouteMode -quiet -routeWithSiPostRouteFix false
setNanoRouteMode -quiet -drouteAutoStop true
setNanoRouteMode -quiet -routeSelectedNetOnly false
setNanoRouteMode -quiet -drouteStartIteration default
routeDesign

# RC extraction for optimization
setExtractRCMode -engine postRoute
extractRC

# Post-route timing optimization
setAnalysisMode -analysisType onChipVariation -cppr both
optDesign -postRoute -setup -hold

# Fix DRC errors
optDesign -postRoute -drv
optDesign -postRoute -inc

# The VNW_N / VPW_P globalNetConnect lines that used to be here are gone, and
# deliberately. This is a flip-well library: NMOS bulk is VNW_N, PMOS bulk is
# VPW_P, and BOTH belong on VSS -- the old pair put VNW_N on VDD, which is
# backwards. More to the point, both pins are "physical_connection :
# device_layer" with no routable pin for Innovus to connect; HDBLVT20_TAPSS
# straps them in the well region, in silicon. See initialFloorplan.tcl.

saveDesign route.enc
