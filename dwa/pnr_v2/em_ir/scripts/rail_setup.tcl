# Shared helpers for the Voltus static rail (IR/EM) runs.
#
# read_design loads enough for power analysis but leaves Voltus without a
# physical design, so the XP rail flow has no DEF and no current-injection
# points. Both are reconstructed here from what signoff already exported.
#
# Provides:
#   wm_find_def <flow_root> <design>          -> path to an uncompressed DEF
#   wm_setup_power_pads <flow_root> <design> <out_dir> <nets> -> 1 on success
#   wm_publish_rail_reports <rail_out> <rpt_dir> <design> <tag>
#   wm_write_rail_summary <rail_out> <design> <net> <outfile> <files>
#   wm_connect_pg_pins

# Locate the routed DEF and hand back an uncompressed copy. The XP rail engine
# parses the DEF in a separate process, so it is given plain text.
proc wm_find_def {flow_root design {work_dir ""}} {
	set def ""
	foreach cand [list \
		[file join $flow_root export2signoff def ${design}.routed.def] \
		[file join $flow_root export2signoff def ${design}.routed.def.gz] \
		[file join $flow_root fp.def] \
		[file join $flow_root fp.def.gz]] {
		if {[file readable $cand]} { set def $cand ; break }
	}
	if {$def eq ""} { return "" }
	if {![string match *.gz $def]} { return $def }

	if {$work_dir eq ""} { set work_dir [file dirname $def] }
	set plain [file join $work_dir [file rootname [file tail $def]]]
	if {![file readable $plain] || [file mtime $plain] < [file mtime $def]} {
		if {[catch {exec gunzip -c $def > $plain} msg]} {
			puts "WARNING: could not decompress $def: $msg"
			return $def
		}
	}
	return $plain
}

# Parse SPECIALNETS stripe segments out of a (optionally gzipped) DEF.
# Returns a dict: net -> list of {layer width x1 y1 x2 y2}, coordinates in um.
proc wm_def_stripes {def_file} {
	if {[string match *.gz $def_file]} {
		set txt [exec zcat $def_file]
	} else {
		set fh [open $def_file r]
		set txt [read $fh]
		close $fh
	}

	set dbu 1000
	regexp {UNITS\s+DISTANCE\s+MICRONS\s+(\d+)} $txt -> dbu

	set stripes [dict create]
	set in_sn 0
	set net ""
	foreach line [split $txt "\n"] {
		if {[regexp {^SPECIALNETS} $line]} { set in_sn 1 ; continue }
		if {[regexp {^END SPECIALNETS} $line]} { break }
		if {!$in_sn} { continue }
		if {[regexp {^-\s+(\S+)} $line -> n]} { set net $n ; continue }
		if {$net eq ""} { continue }
		if {![regexp {(?:ROUTED|NEW)\s+(\S+)\s+(\d+)\s+\+\s+SHAPE\s+STRIPE\s+\(\s*(\S+)\s+(\S+)\s*\)\s+\(\s*(\S+)\s+(\S+)\s*\)} \
			$line -> ly w x1 y1 x2 y2]} { continue }
		# DEF allows '*' to repeat the previous coordinate on that axis.
		if {$x2 eq "*"} { set x2 $x1 }
		if {$y2 eq "*"} { set y2 $y1 }
		if {$x1 eq "*"} { set x1 $x2 }
		if {$y1 eq "*"} { set y1 $y2 }
		dict lappend stripes $net [list $ly \
			[expr {double($w) / $dbu}] \
			[expr {double($x1) / $dbu}] [expr {double($y1) / $dbu}] \
			[expr {double($x2) / $dbu}] [expr {double($y2) / $dbu}]]
	}
	return $stripes
}

# The top PG distribution layer is the one carrying the widest stripes.
proc wm_top_pg_layer {stripes} {
	set best ""
	set bestw 0.0
	dict for {net segs} $stripes {
		foreach s $segs {
			lassign $s ly w
			if {$w > $bestw} { set bestw $w ; set best $ly }
		}
	}
	return $best
}

# Write an XY power-pad file per net and register it with Voltus. Sources are
# spread along each top-layer stripe roughly every $pitch um.
proc wm_setup_power_pads {flow_root design out_dir nets {pitch 30.0}} {
	set def [wm_find_def $flow_root $design $out_dir]
	if {$def eq ""} {
		puts "ERROR: no DEF found under $flow_root for power pad generation"
		return 0
	}
	puts "INFO: power pads from DEF $def"

	if {[catch {wm_def_stripes $def} stripes]} {
		puts "ERROR: DEF parse for power pads failed: $stripes"
		return 0
	}
	set layer [wm_top_pg_layer $stripes]
	if {$layer eq ""} {
		puts "ERROR: no PG stripes found in $def"
		return 0
	}
	puts "INFO: power pad layer (widest PG stripe layer) = $layer"

	set ok 1
	foreach net $nets {
		if {![dict exists $stripes $net]} {
			puts "ERROR: net $net has no stripes in DEF"
			set ok 0
			continue
		}
		set file [file join $out_dir ${net}_power_pads.txt]
		set fh [open $file w]
		puts $fh "* XY power pad locations for $net (generated from [file tail $def])"
		puts $fh "* vsrc_name X(um) Y(um) layer"
		set n 0
		foreach s [dict get $stripes $net] {
			lassign $s ly w x1 y1 x2 y2
			if {$ly ne $layer} { continue }
			set len [expr {hypot($x2 - $x1, $y2 - $y1)}]
			# Inset from the die edge so the source sits on real metal.
			set inset [expr {$len > 4.0 ? 2.0 : 0.0}]
			set span [expr {$len - 2 * $inset}]
			set steps [expr {int(ceil($span / $pitch))}]
			if {$steps < 1} { set steps 1 }
			for {set i 0} {$i <= $steps} {incr i} {
				set f [expr {$len == 0 ? 0.0 : ($inset + $span * $i / double($steps)) / $len}]
				set px [expr {$x1 + ($x2 - $x1) * $f}]
				set py [expr {$y1 + ($y2 - $y1) * $f}]
				puts $fh [format "%s_%d %.4f %.4f %s" $net $n $px $py $layer]
				incr n
			}
		}
		close $fh
		if {$n == 0} {
			puts "ERROR: no $layer stripes for net $net — no pads written"
			set ok 0
			continue
		}
		puts "INFO: wrote $n voltage sources for $net to $file"
		if {[catch {set_power_pads -net $net -format xy -file $file} msg]} {
			puts "ERROR: set_power_pads failed for $net: $msg"
			set ok 0
		}
	}
	return $ok
}

# analyze_rail runs the XP flow out of process and writes its reports under
# <rail_out>/<run>/reports. report_power_rail_results cannot be used to dump
# them in batch: it starts the visualization service and then fails
# (VOLTUS-5288 / VOLTUS-1007), so the generated reports are published instead.
proc wm_latest_rail_run {rail_out} {
	set latest [file join $rail_out latest]
	if {[file isdirectory [file join $latest reports]]} { return $latest }
	set best ""
	set bestt 0
	foreach d [glob -nocomplain -directory $rail_out -type d *] {
		if {![file isdirectory [file join $d reports]]} { continue }
		if {[file mtime $d] > $bestt} {
			set bestt [file mtime $d]
			set best $d
		}
	}
	return $best
}

proc wm_publish_rail_reports {rail_out rpt_dir design tag} {
	set run [wm_latest_rail_run $rail_out]
	if {$run eq ""} {
		puts "WARNING: no rail run directory with reports under $rail_out"
		return 0
	}
	set src [file join $run reports]
	set dst [file join $rpt_dir ${design}_${tag}_rail]
	file delete -force $dst
	file mkdir $dst
	foreach sub [glob -nocomplain -directory $src *] {
		catch {file copy -force $sub $dst}
	}
	puts "INFO: published rail reports [file tail $run] -> $dst"
	return 1
}

# Concatenate the per-net rail reports Voltus generated into one summary file.
proc wm_write_rail_summary {rail_out design net outfile rel_files} {
	set run [wm_latest_rail_run $rail_out]
	if {$run eq ""} { return 0 }
	set parts {}
	foreach rel $rel_files {
		set f [file join $run reports {*}$rel]
		if {[file readable $f]} { lappend parts $f }
	}
	if {![llength $parts]} {
		puts "WARNING: no rail reports for net $net under $run"
		return 0
	}
	set out [open $outfile w]
	puts $out "* Voltus static rail summary — design $design, net $net"
	puts $out "* generated from $run"
	foreach f $parts {
		puts $out ""
		puts $out "===== [file tail $f] ====="
		set fh [open $f r]
		puts $out [read $fh]
		close $fh
	}
	close $out
	puts "INFO: wrote $outfile"
	return 1
}

# Re-apply the Innovus powerplan PG pin ties after Voltus read_design.
# Without this, report_power attributes 100% of power to the "Default" rail
# (VOLTUS_POWR-2041/3424) and analyze_rail sees ~0 A on VDD/VSS.
# Keep VNW_N/VPW_P on VSS to match script_innovus_powerplan.tcl / DEF.
proc wm_connect_pg_pins {} {
	foreach {net pin} {VDD VDD VSS VSS VSS VNW_N VSS VPW_P} {
		if {[catch {globalNetConnect $net -type pgpin -pin $pin -inst * -override} msg]} {
			puts "WARNING: globalNetConnect $net pin $pin failed: $msg"
		}
	}
	catch {applyGlobalNets}
	puts "INFO: reconnected PG pins (VDD/VSS + VNW_N/VPW_P→VSS)"
}
