# Innovus MMMC setup for dwa_encoder implementation.
#
# Two corners, matching the validated pnr/ flow: SSG 0.72 V / 125 C for setup
# and FFG 0.88 V / -40 C for hold. The example flow's three ULVT views
# (0.81 / 0.945 / 0.90 V) do not exist for the LVT library and are not used.
#
# Constraint mode reads constraints/dwa_encoder.sdc. The example pointed at
# constraints_nS_pF.tcl, which calls get_sync_input_names / get_async_input_names
# from the DSP wrapper's port contract and errors out on a design that has no
# i_ports_* or i_FDF_inputs_* ports.

create_library_set -name lib_slow -timing [list $worst_timing_lib]
create_library_set -name lib_fast -timing [list $best_timing_lib]

create_rc_corner -name rc_slow -T 125 \
	-qx_tech_file $pdk_path/PEX/QRC/9M_2Mx_5Cx_1Jx_1Ox_LBthick/FuncCmax/qrcTechFile
create_rc_corner -name rc_fast -T -40 \
	-qx_tech_file $pdk_path/PEX/QRC/9M_2Mx_5Cx_1Jx_1Ox_LBthick/FuncCmin/qrcTechFile

create_delay_corner -name dc_slow -library_set lib_slow -rc_corner rc_slow
create_delay_corner -name dc_fast -library_set lib_fast -rc_corner rc_fast

create_constraint_mode -name mode_func -sdc_files [list constraints/$design.sdc]

create_analysis_view -name view_slow -constraint_mode mode_func -delay_corner dc_slow
create_analysis_view -name view_fast -constraint_mode mode_func -delay_corner dc_fast

set_analysis_view -setup {view_slow} -hold {view_fast}
