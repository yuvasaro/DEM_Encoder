streamOut ${design}.gds2 -mapFile /tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_edi2gds_colorless.layermap -merge {/tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/gds/gf22nsdllogl20hdl116a.gds}
# -stripePin -PGPinLayers {4}: writes the VDD/VSS stripe pins into the
# abstract. Without them nothing downstream sees the supplies.
write_lef_abstract -stripePin -PGPinLayers {4} ${design}.lef
defOut -netlist -routing ${design}.def
saveNetlist ${design}.pnr.v -phys

setAnalysisMode -setup
set_analysis_view -setup WC_VIEW -hold WC_VIEW
do_extract_model -view WC_VIEW -format dotlib ${design}_WC.lib
write_sdf -view WC_VIEW ${design}_WC.sdf

setAnalysisMode -hold
set_analysis_view -setup BC_VIEW -hold BC_VIEW
do_extract_model -view BC_VIEW -format dotlib ${design}_BC.lib
write_sdf -view BC_VIEW ${design}_BC.sdf
