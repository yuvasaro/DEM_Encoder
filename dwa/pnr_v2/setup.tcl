# ---------------------------------------------------------------------------
# dwa_encoder GF22FDX implementation setup.
#
# Adapted from a 3 GHz DSP example flow. Two things changed that matter:
#
#  1. Library. The example used the ULVT/SLVT library
#     (20hd/hdl/ulvt, gf22nsdvlogl20hdl116a, cell prefix HDBSLT20_). This
#     design's netlist is HDBLVT20_*, i.e. the LVT library
#     (20hd/hdl/lvt, gf22nsdllogl20hdl116a). Mixing them makes init_design
#     fail with unresolved cells, so every path below is the LVT one.
#  2. The example's init_lef_file listed 9M_2Mx_5Cx_1Jx_1Ox_LB_cts_NDR.lef,
#     which is not in this directory. It is dropped, along with the cts_2w2s
#     non-default rule that came from it.
# ---------------------------------------------------------------------------

set design      "dwa_encoder"
set logic_lib_path /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a
set pdk_path    /tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1
set lib_prefix  "HDBLVT20"

set flow_root [file normalize [file dirname [info script]]]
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
	$logic_lib_path/lef/5.8/gf22nsdllogl20hdl116a_9M_2Mx_5Cx_1Jx_1Ox_LB.lef \
	$logic_lib_path/lef/5.8/gf22nsdllogl20hdl116a.lef]

# Liberty. The working pnr/ flow reads uncompressed copies out of $HOME/lib.
# Point these at the PDK's own liberty directory instead if you prefer; the
# corner names must stay SSG 0.72 V / 125 C and FFG 0.88 V / -40 C, which is
# the 0.8 V nominal LVT corner pair, NOT the 0.9 V ULVT pair the example used.
set worst_timing_lib /home/ysaravanan/lib/gf22nsdllogl20hdl116a_SSG_0P72V_0P00V_0P00V_0P00V_125C.lib
set best_timing_lib  /home/ysaravanan/lib/gf22nsdllogl20hdl116a_FFG_0P88V_0P00V_0P00V_0P00V_M40C.lib

# Interface. 8 thermometer inputs, 8 thermometer outputs, clk, sync reset.
set clock_port  clk
set reset_port  reset
set data_inputs  {therm_in[0] therm_in[1] therm_in[2] therm_in[3] therm_in[4] therm_in[5] therm_in[6] therm_in[7]}
set data_outputs {therm_out[0] therm_out[1] therm_out[2] therm_out[3] therm_out[4] therm_out[5] therm_out[6] therm_out[7]}

# Die/core. The validated pnr/ run used a 15 x 15 um core with 3 um margins and
# came out DRC clean. The power mesh here is heavier, so grow both numbers
# together if addRing/addStripe/sroute complains about room.
set core_width  15
set core_height 15
set core_margin 3.0

set cpu_usage_num 8

# ---------------------------------------------------------------------------
# Library cell discovery.
#
# Cell suffix conventions differ between the two libraries: the ULVT example
# hardcoded names like HDBSLT20_BUF_S_8 and HDBSLT20_FILL128, while the LVT
# library uses forms like HDBLVT20_INV_0P75 and HDBLVT20_FILL_8. Rather than
# guess, ask the loaded library what exists. Call these only after init_design.
# ---------------------------------------------------------------------------

# Base cells whose name matches any of $patterns, as a plain name list.
proc lib_cells_matching {patterns} {
	set out {}
	foreach pat $patterns {
		foreach c [get_db base_cells $pat] {
			set n [get_db $c .name]
			if {[lsearch -exact $out $n] < 0} {
				lappend out $n
			}
		}
	}
	return [lsort $out]
}

# Error out with a readable message instead of letting a later command fail on
# an empty cell list.
proc lib_cells_required {what patterns} {
	set hits [lib_cells_matching $patterns]
	if {[llength $hits] == 0} {
		error "no $what cells found in the loaded library for patterns: $patterns"
	}
	puts "INFO: $what cells -> $hits"
	return $hits
}

# True only if every named cell is present. Used to gate setEndCapMode, whose
# corner/edge cell set is not identical between the two libraries.
proc lib_cells_all_exist {names} {
	foreach n $names {
		if {[llength [get_db base_cells $n]] == 0} {
			puts "WARN: library cell $n not found"
			return 0
		}
	}
	return 1
}
