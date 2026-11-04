# Innovus in-design signoff for flat GF22FDX-EXT flow.
# Adapted from PLUS/EXT pre_signoff.tcl + post_signoff.tcl (no FuSa/EM/MVS/UPF).
# Restores signoff_restore_db, refreshes decap/filler, optional Pegasus fill,
# timeDesign -signoff, then exports to export2signoff/.

source setup.tcl
source signoff_setup.tcl

setMultiCpuUsage -localCpu $GFVAR_NUM_CPUS(innovus) -verbose

file mkdir $vars(rpt_dir)
file mkdir $vars(export_dir)
foreach sub {gds def verilog lvs} {
	file mkdir [file join $vars(export_dir) $sub]
}

# Innovus session dir is <name>.dat (see saveDesign / eco4 restoreDesign).
set restore_path $signoff_restore_db
if {[file isdirectory ${signoff_restore_db}.dat]} {
	set restore_path ${signoff_restore_db}.dat
} elseif {[file isdirectory $signoff_restore_db]} {
	set restore_path $signoff_restore_db
} else {
	puts "ERROR: restore DB '$signoff_restore_db' (.dat) not found"
	exit 1
}
puts "INFO: restoreDesign $restore_path $vars(design)"
restoreDesign $restore_path $vars(design)

set_message -id {IMPOGDS-1175} -limit 1

setStreamOutMode -virtualConnection false -textSize 0.1 -labelAllPinShape true

# Avoid LVS problems from empty modules / dangling ports.
deleteDanglingPort
deleteEmptyModule

# Refresh decap + filler (same cells as PnR).
deleteAllCellPad
deleteFiller

# Replace 1'b1/1'b0 with tie cells so v2lvs does not emit a source net named 1
# that Calibre will not match to layout VDD.
setTieHiLoMode -cell {HDBSLT20_TIE1_1 HDBSLT20_TIE0_1} \
	-maxFanout 8 -maxDistance 50
addTieHiLo -prefix TIE
ecoRoute

setFillerMode -saveState false -restoreState false
foreach dcapName [array names GFVAR_PNR_DECAP_CELLS] {
	addDeCapCellCandidates $dcapName $GFVAR_PNR_DECAP_CELLS($dcapName)
}
reportDeCapCellCandidates -file $vars(rpt_dir)/$vars(design).decapCandidates.rpt
addDeCap -totCap $GFVAR_PNR_DECAP_REQUIREMENT
addFiller -cell $vars(filler_cells) -minHole true -diffCellViol true

# Check placement and remove overlap instances if reported
set checkplace_rpt [file join $vars(rpt_dir) checkplace_signoff.rpt]
checkPlace $checkplace_rpt
if {[file exists $checkplace_rpt]} {
	catch {source $checkplace_rpt}
	if {[info exists pchkOverlapList] && [llength $pchkOverlapList] > 0} {
		puts "INFO: checkPlace reported overlapping instances: $pchkOverlapList; deleting and refilling."
		deleteInst $pchkOverlapList
		unset pchkOverlapList
		addFiller -cell $vars(filler_cells) -minHole true -diffCellViol true
		checkPlace $checkplace_rpt
	}
}

clearDrc
verify_drc
ecoRoute -fix_drc

# Optional Pegasus in-design metal fill (disabled by default in signoff_setup).
if {[info exists GFVAR_PEGASUS_FILL] && $GFVAR_PEGASUS_FILL} {
	puts "INFO: GFVAR_PEGASUS_FILL=true — see GF pre_signoff for HMF recipe; not expanded here."
	puts "WARNING: Prefer Calibre fill via make fill for this flat flow."
}

# Signoff timing report (extracted RC from current DB).
timeDesign -signoff -prefix signoff -outDir $vars(rpt_dir)
timeDesign -signoff -hold -prefix signoff -outDir $vars(rpt_dir) -reportOnly

# Hard gate BEFORE export: missing M1–M2 PG vias break Calibre LVS leaf cells.
# Allow IMPVFC-94 dangling followpin stubs at rail ends; fail on opens
# (IMPVFC-200 / IMPVFC-92) or any verify_power_via hit.
set via_rpt  [file join $vars(rpt_dir) verify_power_via.rpt]
set conn_rpt [file join $vars(rpt_dir) verify_connectivity_signoff.rpt]
set short_rpt [file join $vars(rpt_dir) verify_PG_short.rpt]
set decap_rpt [file join $vars(rpt_dir) report_decap_signoff.rpt]

verify_power_via -report $via_rpt
verifyConnectivity -nets {VDD VSS} -report $conn_rpt
verify_PG_short  -report $short_rpt
clearDrc
verify_drc -report $vars(rpt_dir)/report_drc_signoff.rpt
reportDeCap > $decap_rpt

set fh [open $via_rpt r]
set via_txt [read $fh]
close $fh
if {![regexp {Found no problems or warnings} $via_txt]} {
	puts "ERROR: power via check failed at signoff — see $via_rpt (refuse export)"
	exit 1
}
set fh [open $conn_rpt r]
set conn_txt [read $fh]
close $fh
if {[regexp {IMPVFC-200} $conn_txt] || [regexp {IMPVFC-92} $conn_txt]} {
	puts "ERROR: PG special-route opens at signoff — see $conn_rpt (refuse export)"
	exit 1
}
puts "INFO: signoff PG integrity OK (power vias clean; no IMPVFC-200/92 opens)"

# --- Export for phy_ver / pex_sta ---
setExportMode -fullPinout true
set lefDefOutVersion 5.8

set def_out [file join $vars(export_dir) def $vars(design).routed.def.gz]
defOut -routing $def_out

set gds_out [file join $vars(export_dir) gds $vars(design).routed.gds.gz]
set streamOutCmd "streamOut $gds_out"
append streamOutCmd " -attachInstanceName 102"
append streamOutCmd " -attachNetName 103"
append streamOutCmd " -dieAreaAsBoundary"
append streamOutCmd " -format stream"
append streamOutCmd " -mapFile $vars(gds_layer_map)"
append streamOutCmd " -units 1000"
if {[info exists GFVAR_PNR_GDS_MERGE] && $GFVAR_PNR_GDS_MERGE} {
	append streamOutCmd " -merge [list $vars(gds_files)]"
}
eval $streamOutCmd

set v_out [file join $vars(export_dir) verilog $vars(design).routed.v]
saveNetlist $v_out

# TT 0.90 V 25 C delays for gate-level sim. typ slot is the late delay of
# view_nominal so xrun -sdftyp can annotate it. Drop VIRL_functiononly when
# using this file; the Verilog specify arcs are (0, 0) without it.
set sdf_out [file join $vars(export_dir) verilog $vars(design).routed.tt_0p90_25c.sdf]
write_sdf -typ_view view_nominal -target_application verilog $sdf_out

set lvs_out [file join $vars(export_dir) lvs $vars(design).routed.lvs.v]
saveNetlist -phys -excludeLeafCell $lvs_out

# Also stage into phy_ver design_data for Calibre scripts that expect that layout.
foreach pair {
	{gds gds}
	{verilog verilog}
	{lvs verilog}
} {
	set src_kind [lindex $pair 0]
	set dst_kind [lindex $pair 1]
	set src_dir [file join $vars(export_dir) $src_kind]
	set dst_dir [file join $GFVAR_PRJ_HOME phy_ver design_data $dst_kind]
	file mkdir $dst_dir
	foreach f [glob -nocomplain [file join $src_dir *]] {
		file copy -force $f $dst_dir/
	}
}

source report_timing_debug.tcl
report_timing_debug signoff
source report_io_debug.tcl
report_io_debug signoff

saveDesign chkpoint_innovus_signoff
puts "INFO: signoff complete — exports under $vars(export_dir)"
exit
