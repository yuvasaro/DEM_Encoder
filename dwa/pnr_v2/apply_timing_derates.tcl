################################################################################
# Timing derates for my_script_3GHz_v18_signoff
#
# Aging: Synopsys AG2 CSV (gf22nsdvlogl20hdl116a_AG2_Derate_Values.csv)
#   Libname,PVT,Clock_Path_Derate,Data_Path_Derate,Years
# Applied as mean late cell-delay multipliers (GF Cadence RFL style).
# Genus: data-path only. Innovus: data + clock paths.
#
# Optional wire/block derates remain percentage-based and off by default.
################################################################################

if {![info exists GF_USE_AGING_DERATES]} { set GF_USE_AGING_DERATES 1 }
if {![info exists GF_USE_WIRE_DERATES]}  { set GF_USE_WIRE_DERATES  0 }
if {![info exists GF_USE_BLOCK_DERATES]} { set GF_USE_BLOCK_DERATES 0 }
if {![info exists GF_WIRE_DERATE_PCT]}   { set GF_WIRE_DERATE_PCT   0.0 }
if {![info exists GF_BLOCK_DERATE_PCT]}  { set GF_BLOCK_DERATE_PCT  0.0 }

# Resolve CSV next to this script (falls back to cwd)
set _this_dir [file dirname [file normalize [info script]]]
if {![info exists GF_AGING_CSV]} {
	set GF_AGING_CSV [file join ${_this_dir} gf22nsdvlogl20hdl116a_AG2_Derate_Values.csv]
}
set GF_AGING_LIB_PREFIX "gf22nsdvlogl20hdl116a"

# Map our MMMC delay corners → CSV PVT keys (see mmmc_setup*.tcl liberty paths).
# TT_0P90V...25C is not present in the AG2 CSV → dc_nominal skipped with a warning.
if {![info exists GF_AGING_DC_TO_PVT]} {
	array set GF_AGING_DC_TO_PVT {
		dc_slow    SSG_0P81V_0P00V_0P00V_0P00V_125C
		dc_fast    FFG_0P945V_0P00V_0P00V_0P00V_M40C
	}
}

proc gf_load_ag2_aging_csv {csv_path} {
	upvar 1 aging_cpd aging_cpd aging_dpd aging_dpd aging_years aging_years
	array unset aging_cpd
	array unset aging_dpd
	array unset aging_years
	if {![file readable $csv_path]} {
		puts "Warning: AG2 aging CSV not readable: $csv_path"
		return 0
	}
	set fp [open $csv_path r]
	set n 0
	while {[gets $fp line] >= 0} {
		set line [string trim $line]
		if {$line eq "" || [string match "Libname*" $line]} { continue }
		set f [split $line ","]
		if {[llength $f] < 4} { continue }
		set lib  [string trim [lindex $f 0]]
		set pvt  [string trim [lindex $f 1]]
		set cpd  [string trim [lindex $f 2]]
		set dpd  [string trim [lindex $f 3]]
		set yrs  ""
		if {[llength $f] >= 5} { set yrs [string trim [lindex $f 4]] }
		if {$lib eq "" || $pvt eq ""} { continue }
		set aging_cpd($pvt) $cpd
		set aging_dpd($pvt) $dpd
		set aging_years($pvt) $yrs
		incr n
	}
	close $fp
	puts "Info: Loaded $n AG2 aging rows from $csv_path"
	return 1
}

proc gf_cells_for_pvt {lib_prefix pvt} {
	set pattern "*${lib_prefix}_${pvt}/*"
	set cells [get_lib_cells $pattern]
	if {$cells eq "" || $cells eq "0x0"} {
		# Fallback: match either liberty view name style
		set cells [get_lib_cells *${pvt}/*]
	}
	return $cells
}

proc gf_apply_wire_block_derates {dc} {
	global GF_USE_WIRE_DERATES GF_USE_BLOCK_DERATES GF_WIRE_DERATE_PCT GF_BLOCK_DERATE_PCT
	if {$GF_USE_WIRE_DERATES} {
		set early [expr {1.0 - ($GF_WIRE_DERATE_PCT / 2.0) / 100.0}]
		set late  [expr {1.0 + ($GF_WIRE_DERATE_PCT / 2.0) / 100.0}]
		set_timing_derate -net_delay $early -delay_corner $dc -early
		set_timing_derate -net_delay $late  -delay_corner $dc -late
		puts "Info: wire derate dc=$dc early=$early late=$late"
	}
	if {$GF_USE_BLOCK_DERATES} {
		set early [expr {1.0 - ($GF_BLOCK_DERATE_PCT / 2.0) / 100.0}]
		set late  [expr {1.0 + ($GF_BLOCK_DERATE_PCT / 2.0) / 100.0}]
		set_timing_derate -delay_corner $dc -cell_delay -data -early -mean $early
		set_timing_derate -delay_corner $dc -cell_delay -data -late  -mean $late
		puts "Info: block derate dc=$dc early=$early late=$late"
	}
}

set _exe [file tail [info nameofexecutable]]
puts "Info: apply_timing_derates.tcl tool=$_exe aging=$GF_USE_AGING_DERATES csv=$GF_AGING_CSV"

array set aging_cpd {}
array set aging_dpd {}
array set aging_years {}
set _csv_ok 0
if {$GF_USE_AGING_DERATES} {
	set _csv_ok [gf_load_ag2_aging_csv $GF_AGING_CSV]
}

################################################################################
# GENUS
################################################################################
# Prefer command presence over binary name (SSV/DDI wrappers rename argv0).
set _is_genus [expr {[llength [info commands syn_generic]] > 0}]

if {$_is_genus} {
	set syn_dcs [get_db delay_corners *]
	foreach each_dc $syn_dcs {
		set dc [lindex [split $each_dc "/"] end]
		if {$dc eq ""} { set dc $each_dc }
		gf_apply_wire_block_derates $dc

		if {!$GF_USE_AGING_DERATES || !$_csv_ok} { continue }
		if {![info exists GF_AGING_DC_TO_PVT($dc)]} {
			puts "Warning: No AG2 PVT map for delay_corner '$dc' (e.g. TT not in AG2 CSV) — skip aging"
			continue
		}
		set pvt $GF_AGING_DC_TO_PVT($dc)
		if {![info exists aging_dpd($pvt)]} {
			puts "Warning: PVT $pvt not found in AG2 CSV — skip aging on $dc"
			continue
		}
		set dpd $aging_dpd($pvt)
		set cells [gf_cells_for_pvt $GF_AGING_LIB_PREFIX $pvt]
		if {$cells eq "" || $cells eq "0x0"} {
			puts "Warning: No lib cells for $GF_AGING_LIB_PREFIX / $pvt — skip aging on $dc"
			continue
		}
		# Genus: data-cell late mean only (RFL)
		puts "Info: Genus aging data late=$dpd yrs=$aging_years($pvt) dc=$dc pvt=$pvt"
		set_timing_derate -delay_corner $dc -cell_delay -late -mean $dpd $cells -data
	}
}

################################################################################
# INNOVUS / TEMPUS (shared derate API; wrapper binaries may not match name)
################################################################################
if {!$_is_genus} {
	set pnr_dcs {}
	# Prefer active corners; fall back to all named delay corners
	catch {set pnr_dcs [get_db delay_corners * -if {.is_active=="true"}]}
	if {$pnr_dcs eq "" || $pnr_dcs eq "0x0"} {
		set pnr_dcs [get_db delay_corners *]
	}
	foreach each_dc $pnr_dcs {
		set dc [lindex [split $each_dc "/"] end]
		if {$dc eq ""} { set dc $each_dc }
		gf_apply_wire_block_derates $dc

		if {!$GF_USE_AGING_DERATES || !$_csv_ok} { continue }
		if {![info exists GF_AGING_DC_TO_PVT($dc)]} {
			puts "Warning: No AG2 PVT map for delay_corner '$dc' — skip aging"
			continue
		}
		set pvt $GF_AGING_DC_TO_PVT($dc)
		if {![info exists aging_dpd($pvt)]} {
			puts "Warning: PVT $pvt not found in AG2 CSV — skip aging on $dc"
			continue
		}
		set dpd $aging_dpd($pvt)
		set cpd $aging_cpd($pvt)
		set cells [gf_cells_for_pvt $GF_AGING_LIB_PREFIX $pvt]
		if {$cells eq "" || $cells eq "0x0"} {
			puts "Warning: No lib cells for $GF_AGING_LIB_PREFIX / $pvt — skip aging on $dc"
			continue
		}
		puts "Info: Innovus aging data=$dpd clock=$cpd yrs=$aging_years($pvt) dc=$dc pvt=$pvt"
		set_timing_derate -delay_corner $dc -cell_delay -late -mean $dpd $cells -data
		set_timing_derate -delay_corner $dc -cell_delay -late -mean $cpd $cells -clock
	}
}
