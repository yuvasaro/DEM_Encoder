#!/usr/bin/env tclsh
# Generate FF/QUANTUS/quantus.cmd for slim multi-corner extract.
# Corners match mmmc_setup_innovus.tcl: FuncRCmax / FuncRCmin / nominal.
# Run from pex_sta/ (cwd).

set pex_root [file normalize [file join [file dirname [info script]] ..]]
cd $pex_root

source ../setup.tcl
source ../signoff_setup.tcl

file mkdir FF/QUANTUS logs/quantus design_data/spef design_data/lef

set design $GFVAR_DESIGN(name)
set qrc_cpus $GFVAR_NUM_CPUS(quantus)

# --- Stage / locate DEF ---
set def_candidates [list \
	[file join $pex_root design_data def ${design}.routed.def.gz] \
	[file join $pex_root design_data def ${design}.def.gz] \
	[file join $GFVAR_PRJ_HOME export2signoff def ${design}.routed.def.gz]]
set def_file ""
foreach c $def_candidates {
	if {[file exists $c]} {
		set def_file $c
		break
	}
}
if {$def_file eq ""} {
	puts "ERROR: no DEF found under design_data/def or export2signoff/def"
	exit 1
}
# Prefer relative path under pex_sta for the cmd file
if {[string match ${pex_root}/* $def_file]} {
	set def_rel [string range $def_file [expr {[string length $pex_root]+1}] end]
} else {
	file copy -force $def_file [file join $pex_root design_data def [file tail $def_file]]
	set def_rel design_data/def/[file tail $def_file]
}

# --- LEF list (from setup.tcl init_lef_file) ---
set lef_list_file [file join $pex_root design_data lef lef.list]
set lf [open $lef_list_file w]
set lef_cmd_lines ""
foreach lef $init_lef_file {
	if {![file exists $lef]} {
		puts "WARNING: LEF missing: $lef"
		continue
	}
	puts $lf $lef
	append lef_cmd_lines "  $lef \\\n"
}
close $lf
set lef_cmd_lines [string trimright $lef_cmd_lines " \\\n"]
if {$lef_cmd_lines eq ""} {
	puts "ERROR: no LEF files resolved from init_lef_file"
	exit 1
}

# --- RC corners (names = directory basenames used in corner.defs) ---
# Temps align with liberty corners in mmmc_setup_innovus.tcl.
set corners [list FuncRCmax FuncRCmin nominal]
array set corner_temp {FuncRCmax 125 FuncRCmin -40 nominal 25}
array set corner_dir {}
foreach c $corners {
	set d [file join $GFVAR_QRC_HOME $c]
	if {![file exists [file join $d qrcTechFile]]} {
		puts "ERROR: missing qrcTechFile under $d"
		exit 1
	}
	set corner_dir($c) $d
}

# techlib.defs + corner.defs
set td [open FF/QUANTUS/techlib.defs w]
puts $td "DEFINE 22nm ."
close $td
set cd [open FF/QUANTUS/corner.defs w]
foreach c $corners {
	puts $cd "DEFINE $c $corner_dir($c)"
}
close $cd

# --- Layer maps ---
proc read_map_lines {path} {
	set out {}
	if {![file exists $path]} {
		return $out
	}
	set fh [open $path r]
	while {[gets $fh line] >= 0} {
		set line [string trim $line]
		if {$line eq "" || [string index $line 0] eq "#"} { continue }
		# Drop PDK line-continuation backslashes; we re-emit our own.
		set line [string trimright $line "\\ 	"]
		if {$line eq ""} { continue }
		lappend out $line
	}
	close $fh
	return $out
}

set layermap_block "extraction_setup \\\n  -technology_layer_map \\\n"
foreach line [read_map_lines $GFVAR_PEX_LEF2ICT_LAYERMAP] {
	# Skip nested extraction_setup / -technology_layer_map headers from PDK map
	if {[string match extraction_setup* $line]} { continue }
	if {[string match -technology_layer_map* $line]} { continue }
	append layermap_block "  $line \\\n"
}
set layermap_block [string trimright $layermap_block " \\\n"]

# Optional metal fill GDS
set fill_file $GFVAR_METAL_FILL_FILE
set use_fill 0
if {[file exists $fill_file]} {
	set use_fill 1
	puts "INFO: using fill GDS $fill_file"
	if {[info exists GFVAR_PEX_GDSFILL_LAYERMAP] && [file exists $GFVAR_PEX_GDSFILL_LAYERMAP]} {
		append layermap_block " \\\n  -gds_fill_layer_map \\\n"
		foreach line [read_map_lines $GFVAR_PEX_GDSFILL_LAYERMAP] {
			append layermap_block "  $line \\\n"
		}
		set layermap_block [string trimright $layermap_block " \\\n"]
	}
} else {
	puts "WARNING: fill GDS not found ($fill_file) — extracting without metal fill"
}

set temp_list {}
foreach c $corners {
	lappend temp_list $corner_temp($c)
}

set input_db "input_db \\\n  -type def \\\n  -design_file $def_rel \\\n  -lef_file_list \\\n$lef_cmd_lines\n"
if {$use_fill} {
	append input_db "\ninput_db \\\n  -type metal_fill \\\n  -gds_file $fill_file\n\nmetal_fill \\\n  -type floating\n"
}

set cmd_path FF/QUANTUS/quantus.cmd
set out [open $cmd_path w]
puts $out "process_technology \\
  -technology_library_file ./FF/QUANTUS/techlib.defs \\
  -technology_name 22nm \\
  -technology_corner [join $corners] \\
  -temperature [join $temp_list]

distributed_processing -multi_cpu $qrc_cpus

$layermap_block

graybox \\
  -type LEF_OBSTRUCTION

$input_db
extract \\
  -selection all \\
  -type rc_coupled

filter_coupling_cap \\
  -total_cap_threshold 0 \\
  -coupling_cap_threshold_absolute 0.1 \\
  -coupling_cap_threshold_relative 1

output_setup \\
  -file_name $design \\
  -directory_name design_data/spef \\
  -compressed false

output_db \\
  -type spef \\
  -subtype extended \\
  -output_incomplete_nets true

log_file \\
  -file_name logs/quantus/quantus.log \\
  -dump_options true
"
close $out

puts "INFO: wrote $cmd_path"
puts "INFO: DEF=$def_rel corners=[join $corners] fill=$use_fill"
