# Load design
set desdir	"./netlist"
set libdir	"/tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a"
set qrcdir	"/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/PEX/QRC/9M_2Mx_5Cx_1Jx_1Ox_LBthick"
set design	"tree_encoder"
set netlist	"$desdir/$design.v"
set sdc		"./constraints/$design.sdc"
set best_timing_lib	"/home/ysaravanan/lib/gf22nsdllogl20hdl116a_FFG_0P88V_0P00V_0P00V_0P00V_M40C.lib"
set worst_timing_lib	"/home/ysaravanan/lib/gf22nsdllogl20hdl116a_SSG_0P72V_0P00V_0P00V_0P00V_125C.lib"
set lef		"$libdir/lef/5.8/gf22nsdllogl20hdl116a_9M_2Mx_5Cx_1Jx_1Ox_LB.lef"
set lef2	"$libdir/lef/5.8/gf22nsdllogl20hdl116a.lef"
# set best_captbl		
# set worst_captbl	

# Default settings
set init_pwr_net "VDD"
set init_gnd_net "VSS"
set init_verilog "$netlist"
set init_design_netlisttype "Verilog"
set init_design_settop 1
set init_top_cell "$design"
set init_lef_file "$lef $lef2"

create_library_set -name WC_LIB -timing $worst_timing_lib
create_library_set -name BC_LIB -timing $best_timing_lib
create_rc_corner -name Cmax -T 125 -qx_tech_file $qrcdir/FuncCmax/qrcTechFile
# -cap_table $worst_captbl
create_rc_corner -name Cmin -T -40 -qx_tech_file $qrcdir/FuncCmin/qrcTechFile
# -cap_table $best_captbl
create_delay_corner -name WC -library_set WC_LIB -rc_corner Cmax
create_delay_corner -name BC -library_set BC_LIB -rc_corner Cmin
create_constraint_mode -name CON -sdc_file [list $sdc]
create_analysis_view -name WC_VIEW -delay_corner WC -constraint_mode CON
create_analysis_view -name BC_VIEW -delay_corner BC -constraint_mode CON
init_design -setup {WC_VIEW} -hold {BC_VIEW}

set_interactive_constraint_modes {CON}
setDesignMode -process 22
