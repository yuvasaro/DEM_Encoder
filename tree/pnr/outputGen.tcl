streamOut ${design}.gds2 -mapFile /tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_edi2gds_colorless.layermap -merge {/tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/gds/gf22nsdllogl20hdl116a.gds}

write_lef_abstract -stripePin -PGPinLayers {4} ${design}.lef
defOut -netlist -routing ${design}.def
saveNetlist ${design}.pnr.v -phys

# A second, logical netlist for gate-level simulation. The -phys one above
# cannot be simulated: it instantiates the physical-only cells (TAPSS, FILLs,
# DCAPs, boundary CAPs) whose Verilog model is an empty module, and
# ../run_flow.sh then puts VDD/VSS/VNW_N/VPW_P on every instance for LVS, so
# xmelab rejects the lot with *E,CUVPOM "Port name ... is invalid".
# -excludeLeafCell also suppresses the empty leaf-cell module definitions --
# without it those stubs shadow the real library models and the design
# simulates as a bag of unconnected wires.
saveNetlist ${design}.sim.v -excludeLeafCell

setAnalysisMode -setup
set_analysis_view -setup WC_VIEW -hold WC_VIEW
do_extract_model -view WC_VIEW -format dotlib ${design}_WC.lib
write_sdf -view WC_VIEW ${design}_WC.sdf

setAnalysisMode -hold
set_analysis_view -setup BC_VIEW -hold BC_VIEW
do_extract_model -view BC_VIEW -format dotlib ${design}_BC.lib
write_sdf -view BC_VIEW ${design}_BC.sdf
