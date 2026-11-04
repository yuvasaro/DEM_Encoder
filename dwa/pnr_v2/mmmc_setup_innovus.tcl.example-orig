# Innovus MMMC setup for implementation optimization.
# This is not a substitute for the full GF reference-flow signoff view set.

create_library_set -name lib_slow -timing [list \
	$logic_lib_path/liberty/ccs_lvf/gf22nsdvlogl20hdl116a_SSG_0P81V_0P00V_0P00V_0P00V_125C.lib.gz \
	$logic_lib_path/liberty/logic_synth_lvf/gf22nsdvlogl20hdl116a_SSG_0P81V_0P00V_0P00V_0P00V_125C.lib.gz]
create_library_set -name lib_fast -timing [list \
	$logic_lib_path/liberty/ccs_lvf/gf22nsdvlogl20hdl116a_FFG_0P945V_0P00V_0P00V_0P00V_M40C.lib.gz \
	$logic_lib_path/liberty/logic_synth_lvf/gf22nsdvlogl20hdl116a_FFG_0P945V_0P00V_0P00V_0P00V_M40C.lib.gz]
create_library_set -name lib_nominal -timing [list \
	$logic_lib_path/liberty/ccs_lvf/gf22nsdvlogl20hdl116a_TT_0P90V_0P00V_0P00V_0P00V_25C.lib.gz \
	$logic_lib_path/liberty/logic_synth_lvf/gf22nsdvlogl20hdl116a_TT_0P90V_0P00V_0P00V_0P00V_25C.lib.gz]

create_rc_corner -name rc_slow -qx_tech_file \
	$pdk_path/PEX/QRC/9M_2Mx_5Cx_1Jx_1Ox_LBthick/FuncRCmax/qrcTechFile
create_rc_corner -name rc_fast -qx_tech_file \
	$pdk_path/PEX/QRC/9M_2Mx_5Cx_1Jx_1Ox_LBthick/FuncRCmin/qrcTechFile
create_rc_corner -name rc_nominal -qx_tech_file \
	$pdk_path/PEX/QRC/9M_2Mx_5Cx_1Jx_1Ox_LBthick/nominal/qrcTechFile

create_delay_corner -name dc_slow -library_set lib_slow -rc_corner rc_slow
create_delay_corner -name dc_fast -library_set lib_fast -rc_corner rc_fast
create_delay_corner -name dc_nominal -library_set lib_nominal -rc_corner rc_nominal
create_constraint_mode -name mode_func -sdc_files {constraints_nS_pF.tcl}
create_analysis_view -name view_slow -constraint_mode mode_func -delay_corner dc_slow
create_analysis_view -name view_fast -constraint_mode mode_func -delay_corner dc_fast
create_analysis_view -name view_nominal -constraint_mode mode_func -delay_corner dc_nominal
set_analysis_view -setup {view_slow view_fast view_nominal} \
	-hold {view_slow view_fast view_nominal}
