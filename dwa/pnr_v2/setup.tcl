# Golden 3 GHz GF22FDX DSP implementation setup.
# Top: DAC_prdig_top_wrapper (sync i_sreset_n + flattened i_ports, flattened
# i_FDF_inputs_0..4, dig 1b-DAC BUF/INV outputs) around DAC_prdig_top from rtl_v19.

set logic_lib_path /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/ulvt/6.01a
set pdk_path /tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1
set flow_root [file normalize [file dirname [info script]]]
# Single parent for all flow reports (timing/IO/genus/pnr/signoff/pex_sta).
set reports_root [file join $flow_root reports]
file mkdir $reports_root
proc reports_dir {args} {
	global reports_root
	set d $reports_root
	foreach a $args {
		set d [file join $d $a]
	}
	file mkdir $d
	return $d
}

set init_lef_file [list \
	$pdk_path/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_116cpp_ATVG1_tech.lef \
	$pdk_path/PlaceRoute/Innovus/Techfiles/9M_2Mx_5Cx_1Jx_1Ox_LB/22FDSOI_9M_2Mx_5Cx_1Jx_1Ox_LB_ATVG1_NDR.lef \
	$logic_lib_path/lef/5.8/gf22nsdvlogl20hdl116a_9M_2Mx_5Cx_1Jx_1Ox_LB.lef \
	$logic_lib_path/lef/5.8/gf22nsdvlogl20hdl116a.lef \
	[file join $flow_root 9M_2Mx_5Cx_1Jx_1Ox_LB_cts_NDR.lef]]

set rtl_root [file join $flow_root .. rtl_v25]
set rtl_list [list \
	[file join $rtl_root dac_pkg.svh] \
	[file join $rtl_root DAC_prdig_LFSR.sv] \
	[file join $rtl_root DAC_prdig_DDS.sv] \
	[file join $rtl_root dem_non_seg_sb.v] \
	[file join $rtl_root dem_seg_sb.v] \
	[file join $rtl_root dem.v] \
	[file join $rtl_root DAC_prdig_DEM.sv] \
	[file join $rtl_root DAC_prdig_DEM_sk_delay_chain.sv] \
	[file join $rtl_root DAC_prdig_FDF_polyphase.sv] \
	[file join $rtl_root DAC_prdig_FDF.sv] \
	[file join $rtl_root DAC_prdig_SBQ_comb_logic.sv] \
	[file join $rtl_root DAC_prdig_CC_input_srq.sv] \
	[file join $rtl_root DAC_prdig_CC_multiplier.sv] \
	[file join $rtl_root DAC_prdig_CC_update.sv] \
	[file join $rtl_root DAC_prdig_CC_to_RES_EST.sv] \
	[file join $rtl_root DAC_prdig_RES_EST_bank.sv] \
	[file join $rtl_root DAC_prdig_RES_EST_adder.sv] \
	[file join $rtl_root DAC_prdig_RES_EST_output_srq.sv] \
	[file join $rtl_root DAC_prdig_CDAC_enc.sv] \
	[file join $rtl_root DAC_prdig_1b_DAC_delay_chain.sv] \
	[file join $rtl_root DAC_prdig_CLK_PHASE.sv] \
	[file join $rtl_root DAC_prdig_top.sv] \
	[file join $rtl_root DAC_prdig_top_wrapper.sv]]
set rtl_top DAC_prdig_top_wrapper
set cpu_usage_num 32

# Interface port contract (resolved after elabor/init — design must exist).
# Used by constraints_nS_pF*.tcl, sweep_io_windows.tcl, report_io_*.tcl.
# Clock: i_sclk. Synced boundary inputs: i_sreset_n, flattened i_ports_*.
# i_FDF_inputs is async at the wrapper (no synchronizers).
set clock_port i_sclk
set sync_input_globs [list "i_ports_*" "i_sreset_n*"]

# NOTE: get_db -if expressions must stay on one line (Genus SDC TUI-180).
proc get_sync_input_names {} {
	global sync_input_globs clock_port
	set names {}
	foreach g $sync_input_globs {
		set hit [get_db [get_db ports -if ".direction == \"in\" && .name == \"$g\""] .name]
		foreach p $hit {
			if {$p ne $clock_port} {
				lappend names $p
			}
		}
	}
	return [lsort -unique $names]
}

proc get_output_port_names {} {
	return [get_db [get_db ports -if {.direction == "out"}] .name]
}

proc get_async_input_names {} {
	global clock_port
	set sync [get_sync_input_names]
	set async {}
	foreach p [get_db [get_db ports -if {.direction == "in"}] .name] {
		if {$p eq $clock_port} { continue }
		if {[lsearch -exact $sync $p] >= 0} { continue }
		lappend async $p
	}
	return $async
}
