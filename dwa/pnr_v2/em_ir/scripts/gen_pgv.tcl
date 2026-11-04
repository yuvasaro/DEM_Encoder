# Generate a design-scoped stdcell Power Grid Library (PGV) for Voltus IR/EM.
# Invoked as: voltus -no_gui -files scripts/gen_pgv.tcl
# cwd should be em_ir/
#
# Uses GF/SNPS extracted SPICE (fdsoiss) + LEF + QRC FuncRCmax @ 125C for
# SSG-like IR stress. Output: em_ir/pgv_ssg_0p81_125/

set em_root [file normalize [file join [file dirname [info script]] ..]]
cd $em_root

source ../setup.tcl
source ../signoff_setup.tcl

set_multi_cpu_usage -localCpu $GFVAR_NUM_CPUS(voltus)

set pgv_out [file join $em_root pgv_ssg_0p81_125]
file mkdir $pgv_out
file mkdir [file join $em_root logs]

set vdd 0.81
set temp 125
set spice_corner ssg_post
set qrc [file join $pdk_path PEX QRC 9M_2Mx_5Cx_1Jx_1Ox_LBthick FuncRCmax qrcTechFile]
set lefdef_map $GFVAR_EMIR_LEFDEF_MAP
set tech_lef [lindex $init_lef_file 0]
set cell_lef [lindex $init_lef_file 2]
set cell_lef2 [lindex $init_lef_file 3]

# Build master cell list from routed phys netlist (preferred) or signoff DB.
set cells_list [file join $em_root cells.list]
unset -nocomplain masters
array set masters {}
set phys [file join $flow_root output_innovus_phys.v]
set routed [file join $flow_root export2signoff verilog ${rtl_top}.routed.v]
foreach cand [list $phys $routed] {
	if {![file readable $cand]} { continue }
	set fp [open $cand r]
	while {[gets $fp line] >= 0} {
		foreach m [regexp -all -inline {HDBSLT20_[A-Za-z0-9_]+} $line] {
			set masters($m) 1
		}
	}
	close $fp
	break
}
if {[array size masters] == 0} {
	puts "WARNING: no masters from netlist — falling back to common smoke set"
	foreach m {
		HDBSLT20_BUF_2 HDBSLT20_INV_S_8 HDBSLT20_FDPRBQ_1 HDBSLT20_FDPRBQ_V2_1
		HDBSLT20_DEL_L4D50_1 HDBSLT20_DEL_L6D125_2 HDBSLT20_TAPSS
		HDBSLT20_FILL2 HDBSLT20_FILL3 HDBSLT20_FILL6 HDBSLT20_FILL8
		HDBSLT20_FILL32 HDBSLT20_FILL64 HDBSLT20_CAPL9_1 HDBSLT20_CAPR9_1
		HDBSLT20_DCAP_V4_16 HDBSLT20_DCAP_V4_32 HDBSLT20_DCAP_V4_64
	} {
		set masters($m) 1
	}
}

set cfp [open $cells_list w]
foreach m [lsort [array names masters]] {
	puts $cfp $m
}
close $cfp
puts "INFO: wrote [array size masters] masters to $cells_list"

# Concatenate extracted SPICE for those masters (fdsoiss ≈ SSG).
set spx_root [file join $logic_lib_path netlists extracted fdsoiss]
set spx_out [file join $em_root cells_fdsoiss.spx]
set sfp [open $spx_out w]
set nspx 0
foreach m [lsort [array names masters]] {
	set f [file join $spx_root ${m}.spx]
	if {[file readable $f]} {
		set ifp [open $f r]
		puts $sfp [read $ifp]
		close $ifp
		incr nspx
	} else {
		puts "WARNING: missing SPICE $f"
	}
}
close $sfp
puts "INFO: concatenated $nspx SPICE decks → $spx_out"
if {$nspx == 0} {
	puts "ERROR: no SPICE decks found under $spx_root"
	exit 1
}

# libgen.inc with bulk rail voltages filled for this corner.
set libgen_src [file join $logic_lib_path voltus libgen.inc]
set libgen_dst [file join $em_root libgen.inc]
set lfp [open $libgen_src r]
set ltxt [read $lfp]
close $lfp
set ltxt [string map [list "<voltage value>" $vdd "<voltage_value>" $vdd] $ltxt]
set ofp [open $libgen_dst w]
puts -nonewline $ofp $ltxt
close $ofp

set spice_models [file join $pdk_path Models Spectre models design_wrapper.lib.scs]
if {![file exists $spice_models]} {
	puts "ERROR: missing spectre models: $spice_models"
	exit 1
}
if {![file exists $qrc]} {
	puts "ERROR: missing QRC tech: $qrc"
	exit 1
}

puts "INFO: read_lib -lef"
read_lib -lef [list $tech_lef $cell_lef $cell_lef2]

puts "INFO: set_pg_library_mode (VDD=$vdd T=$temp corner=$spice_corner)"
set_pg_library_mode \
	-celltype stdcells \
	-cell_list_file $cells_list \
	-power_pins [list VDD $vdd] \
	-ground_pins VSS \
	-decap_cells {HDBSLT20_DCAP_V4_5 HDBSLT20_DCAP_V4_8 HDBSLT20_DCAP_V4_16 HDBSLT20_DCAP_V4_32 HDBSLT20_DCAP_V4_64} \
	-filler_cells {HDBSLT20_FILL* HDBSLT20_CAP*} \
	-current_distribution propagation \
	-extraction_tech_file $qrc \
	-lef_layermap $lefdef_map \
	-temperature $temp \
	-spice_corners $spice_corner \
	-spice_models $spice_models \
	-spice_subckts $spx_out

set_advanced_pg_library_mode \
	-enable_subconductor_layers true \
	-process_bulk_diffusion_ports true \
	-lef_layer_ignore_list {SLVTN SLVTP LVTN LVTP RVTN RVTP HVTN HVTP ULLN ULLP} \
	-libgen_command_file $libgen_dst \
	-verbosity true

puts "INFO: generate_pg_library -output $pgv_out"
if {[catch {generate_pg_library -output $pgv_out} msg]} {
	puts "ERROR: generate_pg_library failed: $msg"
	exit 1
}

# Record path for IR/EM scripts.
set marker [file join $em_root pgv_ready.tcl]
set mfp [open $marker w]
puts $mfp "set GFVAR_EMIR_PGV_DIR {$pgv_out}"
close $mfp
puts "INFO: PGV ready at $pgv_out"
exit
