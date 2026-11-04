# Ban scan-capable cells for non-DFT Genus mapping.
# Library scan flops/syncs expose SI/SE; unused pins tied to 1'b0→VSS break
# hierarchical Calibre LVS. Non-scan SYNC cells (HDBSLT20_SYNC*NS*) without SI/SE
# are allowed and safe for LVS.
# Sourced from script_genus.tcl after init_design, before syn_generic/syn_map.

# Ban all scan flops (FSD*)
set fsd_cells [get_db lib_cells *HDBSLT20_FSD*]
if {[llength $fsd_cells] > 0} {
	set_db $fsd_cells .dont_use true
	puts "INFO: ban_scan_flops_genus: dont_use [llength $fsd_cells] scan flop cells (*HDBSLT20_FSD*)"
}

# Ban only scan-capable synchronizers (HDBSLT20_SYNC* without NS)
set sync_cells [get_db lib_cells *HDBSLT20_SYNC*]
set banned_sync 0
set allowed_sync 0
foreach c $sync_cells {
	set cname [get_db $c .name]
	if {[string match "*SYNC*NS*" $cname] || [string match "*NS_*" $cname]} {
		# Non-scan synchronizer (no SI/SE) - keep available
		set_db $c .dont_use false
		incr allowed_sync
	} else {
		# Scan-capable synchronizer (has SI/SE) - ban to prevent LVS issues
		set_db $c .dont_use true
		incr banned_sync
	}
}
puts "INFO: ban_scan_flops_genus: dont_use $banned_sync scan-capable SYNC cells; permitted $allowed_sync non-scan SYNC cells"

