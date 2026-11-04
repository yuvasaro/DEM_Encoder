# Voltus static IR (voltage drop) — report-only.
# Invoked as: voltus -no_gui -files scripts/run_voltus_ir.tcl
# cwd should be em_ir/. Requires PGV from make pgv (pgv_ready.tcl).

set em_root [file normalize [file join [file dirname [info script]] ..]]
cd $em_root

source ../setup.tcl
source ../signoff_setup.tcl

set design $rtl_top
set_multi_cpu_usage -localCpu $GFVAR_NUM_CPUS(voltus)

set rpt_dir [reports_dir em_ir]
file mkdir [file join $em_root results_ir]
file mkdir [file join $em_root logs]

set pgv_marker [file join $em_root pgv_ready.tcl]
if {[file readable $pgv_marker]} {
	source $pgv_marker
}
if {![info exists GFVAR_EMIR_PGV_DIR] || ![file isdirectory $GFVAR_EMIR_PGV_DIR]} {
	set GFVAR_EMIR_PGV_DIR [file join $em_root pgv_ssg_0p81_125]
}
if {![file isdirectory $GFVAR_EMIR_PGV_DIR]} {
	puts "ERROR: PGV missing at $GFVAR_EMIR_PGV_DIR — run: make pgv"
	exit 1
}

set restore_db ""
foreach cand [list \
	[file join $flow_root chkpoint_innovus_signoff.dat] \
	[file join $flow_root chkpoint_innovus_ecofix.dat] \
	[file join $flow_root chkpoint_innovus.dat]] {
	if {[file isdirectory $cand]} {
		set restore_db $cand
		break
	}
}
if {$restore_db eq ""} {
	puts "ERROR: no Innovus .dat session found under $flow_root"
	exit 1
}

puts "INFO: read_design $restore_db $design"
read_design $restore_db $design

source [file join $em_root scripts rail_setup.tcl]
# Voltus read_design does not retain Innovus globalNetConnect ties; without
# this, report_power dumps everything on the Default rail and IR sees ~0 A.
wm_connect_pg_pins

# SPEF onto MMMC RC corner (required with MMMC).
set spef ""
foreach cand [list \
	[file join $flow_root pex_sta design_data spef ${design}_FuncRCmax_125.spef] \
	[file join $flow_root pex_sta design_data spef ${design}_FuncRCmax_125.spef.gz]] {
	if {[file exists $cand]} { set spef $cand; break }
}
if {$spef ne ""} {
	puts "INFO: read_spef -rc_corner rc_slow $spef"
	if {[catch {read_spef -rc_corner rc_slow $spef} msg]} {
		puts "WARNING: read_spef -rc_corner failed ($msg); trying plain read_spef"
		catch {read_spef $spef}
	}
} else {
	puts "WARNING: no FuncRCmax SPEF — IR without extracted parasitics"
}

# SSV231: -seq_activity / -input_activity / -period (not -sequential_activity).
catch {set_default_switching_activity -input_activity 0.2 -seq_activity 0.2 -period 0.330}
catch {propagate_activity}

catch {
	set_power_analysis_mode -method static -analysis_view view_slow \
		-create_binary_db true -write_static_currents true
}
# Drop stale Default-rail current files from earlier runs so XP does not ignore
# the VDD/VSS UTI we are about to write.
foreach stale [glob -nocomplain \
	[file join $rpt_dir static_default_*.ptiavg] \
	[file join $rpt_dir voltus_power.ptifiles]] {
	file delete -force $stale
}
if {[catch {report_power -outfile [file join $rpt_dir ${design}_static_power.rpt]} pe]} {
	puts "WARNING: report_power failed: $pe"
}
# analyze_rail / XP does not auto-pick up in-memory currents (VOLTUS_RAIL-3502
# "0/0 UTI readers"); point it at the static_*.ptiavg files explicitly.
# Without -scale 1000 the rail Total Current is exactly 1000x below P/V from
# report_power (0.176 mA vs 0.176 A for ~0.143 W @ 0.81 V) — ptiavg/rail
# unit mismatch on this SSV231 build.
catch {set_power_data -reset}
set pwr_ok 0
foreach net {VDD VSS} {
	set pti [file join $rpt_dir static_${net}.ptiavg]
	if {[file readable $pti]} {
		if {[catch {set_power_data -format current -scale 1000 $pti} msg]} {
			puts "WARNING: set_power_data $net failed: $msg"
		} else {
			puts "INFO: set_power_data -format current -scale 1000 $pti"
			set pwr_ok 1
		}
	} else {
		puts "WARNING: missing power current file $pti"
	}
}
if {!$pwr_ok} {
	puts "WARNING: no VDD/VSS ptiavg loaded — rail currents will be ~0"
}

# GFVAR_EMIR_LEFDEF_MAP is deliberately not passed as -lef_map here: Voltus
# inlines that file into the voltus_rail command script, and the PDK's
# ICT-to-LEF map uses 'metal'/'via' directives the rail solver rejects
# (VOLTUS_RAIL-3242). It belongs to PGV generation (-lef_layermap); rail EM
# layer rules come from the ICT and QRC tech files below.
set ict $GFVAR_EMIR_ICT

# -power_grid_library must name the generated cell library itself
# (generate_pg_library -celltype stdcells emits stdcells.cl inside the PGV
# directory). The XP rail engine uses this path verbatim, so it has to exist.
set pgv_lib $GFVAR_EMIR_PGV_DIR
set pgv_cl [lindex [lsort [glob -nocomplain -directory $GFVAR_EMIR_PGV_DIR *.cl]] 0]
if {$pgv_cl ne ""} {
	set pgv_lib $pgv_cl
} else {
	puts "WARNING: no *.cl cell library under $GFVAR_EMIR_PGV_DIR"
}
# -enable_xp (Voltus-XP) requires the QRC tech file, same corner as the PGV.
set qrc [file join $pdk_path PEX QRC $GFVAR_EMIR_STACK_THICK FuncRCmax qrcTechFile]
if {![file exists $qrc]} {
	puts "WARNING: QRC tech file missing: $qrc"
}
puts "INFO: set_rail_analysis_mode (PGV lib=$pgv_lib)"
if {[catch {
	set_rail_analysis_mode -method static -accuracy xd \
		-enable_rlrp_analysis true \
		-enable_xp true \
		-extraction_tech_file $qrc \
		-power_grid_library $pgv_lib \
		-ict_em_models $ict \
		-em_temperature $GFVAR_EMIR_TEMPERATURE \
		-lifetime $GFVAR_EMIR_LIFETIME \
		-em_cdf_percentage $GFVAR_EMIR_CDF \
		-enable_old_em false
} msg]} {
	puts "WARNING: set_rail_analysis_mode full opts failed: $msg"
	# Minimal required set
	if {[catch {
		set_rail_analysis_mode -method static -accuracy xd \
			-extraction_tech_file $qrc \
			-power_grid_library $pgv_lib
	} msg2]} {
		puts "ERROR: set_rail_analysis_mode failed: $msg2"
		exit 1
	}
}

catch {set_pg_nets -net VDD -voltage 0.81 -threshold 0.729}
catch {set_pg_nets -net VSS -voltage 0.0 -threshold 0.05}

# The XP rail flow parses the physical DEF itself; read_design does not leave a
# physical design in memory, so point it at the DEF signoff exported.
set def_file [wm_find_def $flow_root $design $em_root]
if {$def_file eq ""} {
	puts "ERROR: no DEF found under $flow_root — rail analysis needs the routed DEF"
	exit 1
}
puts "INFO: specify_def $def_file"
if {[catch {specify_def $def_file} msg]} {
	puts "ERROR: specify_def failed: $msg"
	exit 1
}

if {![wm_setup_power_pads $flow_root $design $em_root {VDD VSS}]} {
	puts "ERROR: power pad setup failed — static rail analysis needs voltage sources"
	exit 1
}

set ir_out [file join $em_root results_ir]
# A domain solve covers the power and ground nets together, which is what the
# all_power / all_ground summaries below expect.
set rail_domain PD_${design}
if {[catch {set_rail_analysis_domain -name $rail_domain -pwrnets VDD -gndnets VSS} msg]} {
	puts "WARNING: set_rail_analysis_domain failed: $msg"
}

# SSV231: analyze_rail accepts the positional <name> only as the LAST argument
# (a leading name is rejected with VOLTUS-1030), and it signals failure by
# returning 0 rather than raising, so the return value must be checked.
set rail_ok 0
foreach {rail_type rail_name} [list domain $rail_domain net VDD] {
	puts "INFO: analyze_rail -type $rail_type -output $ir_out $rail_name"
	if {[catch {analyze_rail -type $rail_type -output $ir_out $rail_name} rc]} {
		puts "WARNING: analyze_rail -type $rail_type raised: $rc"
		continue
	}
	if {$rc} { set rail_ok 1 ; break }
	puts "WARNING: analyze_rail -type $rail_type returned 0"
}
if {!$rail_ok} {
	puts "ERROR: analyze_rail failed for $rail_domain / VDD"
	exit 1
}

wm_publish_rail_reports $ir_out $rpt_dir $design ir
wm_write_rail_summary $ir_out $design VDD \
	[file join $rpt_dir ${design}_ir_voltage_summary.rpt] \
	{{rail VDD VDD.layerbased_ir.rpt} {rail VDD VDD.vc.rpt} {rail VDD VDD.pg_integrity.rpt}}
wm_write_rail_summary $ir_out $design VSS \
	[file join $rpt_dir ${design}_ir_ground_summary.rpt] \
	{{rail VSS VSS.layerbased_ir.rpt} {rail VSS VSS.vc.rpt} {rail VSS VSS.pg_integrity.rpt}}

puts "INFO: Voltus IR reports under $rpt_dir and $ir_out"
exit
