# ---- Floorplan ----
#floorPlan -site GF22_SST -s 100 100 1.972 2.0 1.972 2.0
floorplan -site GF22_SST -s 1600 430 10 10 10 10

#loadIoFile pins.io

#setPlaceMode -place_global_place_io_pins true

set pin_spacing_top 8.28
set pin_spacing_right 1

# Left: clock only, 225 below the top edge
if {[get_db ports -if {.direction == "in" && .name == "i_sclk"}] != ""} {
	set die_llx [get_db current_design .bbox.ll.x]
	set die_ury [get_db current_design .bbox.ur.y]
	set y_sclk [expr {$die_ury - 225}]
	editPin -pin [get_db [get_db ports -if {.direction == "in" && .name == "i_sclk"}] .name] \
		-side left -spreadType START \
		-start [list $die_llx $y_sclk] \
		-layer 4
}

# Top: dig 1b-DAC inputs, left to right, first pin 27.5 from the left edge.
# Each bus is index high to low, true pin then complementary _b pin:
#   main_msb[31], main_msb_b[31], ... main_msb[0], main_msb_b[0],
#   main_nonmsb[19] ... main_nonmsb_b[0],
#   corr[35] ... corr_b[0].
# Spacing matches editPin -spacing ($pin_spacing_top, 8.28) except the
# absolute gaps listed in top_dac_wide_gap.
proc build_dac_top_pin_order {} {
	set pins [list]
	foreach {base msb} {
		o_dig_prdig_1b_dac_in_main_msb 31
		o_dig_prdig_1b_dac_in_main_nonmsb 19
		o_dig_prdig_1b_dac_in_corr 35
	} {
		for {set i $msb} {$i >= 0} {incr i -1} {
			lappend pins ${base}\[$i\]
			lappend pins ${base}_b\[$i\]
		}
	}
	return $pins
}

# Port db names contain [] , and .location is often "(x y)" or "{x y}".
# Walk the glob result (same handle that .name works on) and take the first number.
proc dac_top_pin_x {pin_name} {
	foreach p [get_db ports o_dig_prdig_1b_dac_in*] {
		if {![string equal [get_db $p .name] $pin_name]} {
			continue
		}
		set loc [get_db $p .location]
		if {[regexp {[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?} $loc x]} {
			return $x
		}
		set x [get_db $p .bbox.ll.x]
		if {[string is double -strict $x]} {
			return $x
		}
		error "pin $pin_name location '$loc' has no numeric x"
	}
	error "pin $pin_name not found when reading location"
}

set top_dac_pins [build_dac_top_pin_order]
set top_dac_wide_gap [dict create \
	{o_dig_prdig_1b_dac_in_main_msb_b[20]} 24.84 \
	{o_dig_prdig_1b_dac_in_main_msb_b[4]} 24.84 \
	{o_dig_prdig_1b_dac_in_main_nonmsb_b[12]} 41.4 \
	{o_dig_prdig_1b_dac_in_main_nonmsb_b[0]} 41.4 \
	{o_dig_prdig_1b_dac_in_corr_b[12]} 24.84 \
]

set dac_port_db [dict create]
foreach p [get_db ports o_dig_prdig_1b_dac_in*] {
	dict set dac_port_db [get_db $p .name] $p
}
if {[dict size $dac_port_db] != [llength $top_dac_pins]} {
	error "top DAC port count [dict size $dac_port_db] != ordered list [llength $top_dac_pins]"
}
foreach n $top_dac_pins {
	if {![dict exists $dac_port_db $n]} {
		error "top DAC pin $n not found in design"
	}
}
foreach n [dict keys $top_dac_wide_gap] {
	set i [lsearch -exact $top_dac_pins $n]
	if {$i < 0 || $i >= [expr {[llength $top_dac_pins] - 1}]} {
		error "wide-gap pin $n is missing or has no pin after it"
	}
}

if {[llength $top_dac_pins] > 1} {
	# Uniform runs split at each wide gap. gap_after is the -spacing to the next run.
	set top_dac_groups [list]
	set cur_pins [list]
	foreach n $top_dac_pins {
		lappend cur_pins $n
		if {[dict exists $top_dac_wide_gap $n]} {
			lappend top_dac_groups [list $cur_pins [dict get $top_dac_wide_gap $n]]
			set cur_pins [list]
		}
	}
	if {[llength $cur_pins] > 0} {
		lappend top_dac_groups [list $cur_pins 0]
	}

	set die_llx [get_db current_design .bbox.ll.x]
	set die_urx [get_db current_design .bbox.ur.x]
	set die_ury [get_db current_design .bbox.ur.y]

	# Measure the placed pitch at the default spacing (includes pin width and snap).
	set probe_a [lindex $top_dac_pins 0]
	set probe_b [lindex $top_dac_pins 1]
	set probe_x [expr {($die_llx + $die_urx) / 2.0}]
	editPin -pin [list $probe_a $probe_b] -side top -layer 3 -spacing $pin_spacing_top \
		-spreadType start -start [list $probe_x $die_ury]
	set x0 [dac_top_pin_x $probe_a]
	set x1 [dac_top_pin_x $probe_b]
	set top_dac_pitch [expr {$x1 - $x0}]
	if {$top_dac_pitch <= 0} {
		error "failed to measure top DAC pin pitch (got $top_dac_pitch)"
	}

	set top_dac_span 0.0
	foreach g [lrange $top_dac_groups 0 end-1] {
		set nseg [llength [lindex $g 0]]
		set gap_after [lindex $g 1]
		set top_dac_span [expr {$top_dac_span + $nseg * $top_dac_pitch + ($gap_after - $pin_spacing_top)}]
	}
	set last_n [llength [lindex [lindex $top_dac_groups end] 0]]
	set top_dac_span [expr {$top_dac_span + ($last_n - 1) * $top_dac_pitch}]
	set top_dac_origin [expr {$die_llx + 27.5}]
	if {$top_dac_origin < $die_llx || ($top_dac_origin + $top_dac_span) > $die_urx} {
		puts "WARN: top DAC pins span $top_dac_span from $top_dac_origin, die x is $die_llx to $die_urx"
	}

	set x $top_dac_origin
	setPinAssignMode -pinEditInBatch true
	foreach g $top_dac_groups {
		set pins [lindex $g 0]
		set gap_after [lindex $g 1]
		editPin -pin $pins -side top -layer 3 -spacing $pin_spacing_top \
			-spreadType start -start [list $x $die_ury]
		if {$gap_after != 0} {
			set nseg [llength $pins]
			set x [expr {$x + ($nseg - 1) * $top_dac_pitch + $top_dac_pitch + ($gap_after - $pin_spacing_top)}]
		}
	}
	setPinAssignMode -pinEditInBatch false
	puts "INFO: placed [llength $top_dac_pins] top DAC pins left-to-right pitch=$top_dac_pitch span=$top_dac_span origin=$top_dac_origin"
}

# Right edge, top to bottom. Within each bus, index high to low.
# 50 from the top edge to the first i_FDF_inputs bit. 100 between the last
# i_FDF_inputs bit and i_sreset_n. Every other adjacent pair uses $pin_spacing_right.
proc collect_bus_pins {base names} {
	set pat [format {^%s\[(\d+)\]$} $base]
	set bits [list]
	set scalar 0
	foreach name $names {
		if {[string equal $name $base]} {
			set scalar 1
		} elseif {[regexp $pat $name -> idx]} {
			lappend bits [list $idx $name]
		}
	}
	if {$scalar} {
		if {[llength $bits] > 0} {
			error "port $base is both a scalar and a bus"
		}
		return [list $base]
	}
	if {[llength $bits] == 0} {
		error "right-edge port $base not found"
	}
	set out [list]
	foreach b [lsort -integer -decreasing -index 0 $bits] {
		lappend out [lindex $b 1]
	}
	return $out
}

proc port_xy {pin_name} {
	foreach p [get_db ports] {
		if {![string equal [get_db $p .name] $pin_name]} {
			continue
		}
		set loc [get_db $p .location]
		set nums [regexp -all -inline {[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?} $loc]
		if {[llength $nums] >= 2} {
			return $nums
		}
		error "pin $pin_name location '$loc' has no x y"
	}
	error "pin $pin_name not found when reading location"
}

set right_fdf_bases [list \
	i_FDF_inputs_0 i_FDF_inputs_1 i_FDF_inputs_2 i_FDF_inputs_3 i_FDF_inputs_4 \
]
set right_rest_bases [list \
	i_sreset_n \
	i_ports_DDS_1_gain_sel \
	i_ports_DDS_1_sinusoid_phase_increment \
	i_ports_DDS_1_sinusoid_initial_phase \
	i_ports_DDS_2_gain_sel \
	i_ports_DDS_2_sinusoid_phase_increment \
	i_ports_DDS_2_sinusoid_initial_phase \
	i_ports_DDS_dither_enable \
	i_ports_DDS_DC_offset \
	i_ports_FDF_coeff_index \
	i_ports_FDF_coeff_write_value \
	i_ports_FDF_coeff_write_mode \
	i_ports_enable_DEM \
	i_ports_err_estim_input_dither_enable \
	i_ports_err_estim_output_dither_enable \
	i_ports_MNC_mode \
	i_ports_MNC_cal_seq_offset \
	i_ports_MNC_K_sel \
	i_ports_MNC_Q \
	i_ports_MNC_cal_channel \
	i_ports_MNC_coeff_rw_index \
	i_ports_MNC_coeff_read_mode \
	i_ports_MNC_coeff_write_mode \
	i_ports_MNC_coeff_write_value \
	i_ports_MDAC_1b_delay_write_mode \
	i_ports_MDAC_1b_delay_write_index \
	i_ports_MDAC_1b_delay_write_value \
	i_ports_CDAC_1b_delay_write_mode \
	i_ports_CDAC_1b_delay_write_index \
	i_ports_CDAC_1b_delay_write_value \
	i_ports_clk_phase_offset \
	o_MNC_coeff_read_value \
]

set all_port_names [list]
foreach p [get_db ports] {
	lappend all_port_names [get_db $p .name]
}
set right_fdf_pins [list]
foreach base $right_fdf_bases {
	foreach n [collect_bus_pins $base $all_port_names] {
		lappend right_fdf_pins $n
	}
}
set right_rest_pins [list]
foreach base $right_rest_bases {
	foreach n [collect_bus_pins $base $all_port_names] {
		lappend right_rest_pins $n
	}
}
set right_pin_set [dict create]
foreach n [concat $right_fdf_pins $right_rest_pins] {
	dict set right_pin_set $n 1
}
foreach n $all_port_names {
	if {$n eq "i_sclk" || [string match "o_dig_prdig_1b_dac_in*" $n]} {
		continue
	}
	if {![dict exists $right_pin_set $n]} {
		error "port $n is not on the left, top, or ordered right edge"
	}
}

if {[llength $right_fdf_pins] > 1 && [llength $right_rest_pins] > 0} {
	set die_urx [get_db current_design .bbox.ur.x]
	set die_ury [get_db current_design .bbox.ur.y]
	set die_lly [get_db current_design .bbox.ll.y]
	set y_right_pin_top_margin 50
	set y_right_fdf_to_rest 100
	set y_right_pin_top [expr {$die_ury - $y_right_pin_top_margin}]

	editPin -pin $right_fdf_pins -side right -spreadType START \
		-start [list $die_urx $y_right_pin_top] \
		-layer 4 -spacing $pin_spacing_right

	set xy0 [port_xy [lindex $right_fdf_pins 0]]
	set xy1 [port_xy [lindex $right_fdf_pins 1]]
	set y_last [lindex [port_xy [lindex $right_fdf_pins end]] 1]
	set dy [expr {[lindex $xy1 1] - [lindex $xy0 1]}]
	if {$dy == 0} {
		error "failed to measure right-edge pin pitch"
	}
	set y_sign [expr {$dy > 0 ? 1.0 : -1.0}]
	set y_rest [expr {$y_last + $dy + $y_sign * ($y_right_fdf_to_rest - $pin_spacing_right)}]
	set y_rest_end [expr {$y_rest + ([llength $right_rest_pins] - 1) * $dy}]
	if {$y_rest_end < $die_lly || $y_rest_end > $die_ury} {
		puts "WARN: right-edge pins end at y=$y_rest_end, die y is $die_lly to $die_ury"
	}

	editPin -pin $right_rest_pins -side right -spreadType START \
		-start [list [lindex $xy0 0] $y_rest] \
		-layer 4 -spacing $pin_spacing_right
	puts "INFO: right edge top-to-bottom fdf=[llength $right_fdf_pins] rest=[llength $right_rest_pins] dy=$dy y_fdf=$y_right_pin_top y_rest=$y_rest"
}

checkPinAssignment

# Preserve synchronizer and output buffer instances from optimization/removal
foreach inst [get_db insts -if {.name == "*u_sync*" || .name == "*u_out_buf*" || .name == "*u_out_inv*"}] {
	set_db $inst .dont_touch true
	puts "INFO: Innovus dont_touch set on [get_db $inst .name]"
}

# Explicit placement constraints:
# 1. Place reset synchronizer near i_sreset_n
# 2. Place i_ports synchronizers near flattened i_ports_* inputs
# 3. Place output BUF/INV cells near their respective dig 1b-DAC ports
#    (i_FDF_inputs has no synchronizers)
proc create_inst_group_near_port {grp_name insts port_patterns core_llx core_lly core_urx core_ury} {
	if {[llength $insts] == 0} {
		return
	}
	set match_ports [list]
	foreach pat $port_patterns {
		foreach p [get_db ports -if ".name == \"$pat\" || .name == \"${pat}*\""] {
			lappend match_ports $p
		}
	}
	if {[llength $match_ports] == 0} {
		return
	}
	set near_p [lindex $match_ports 0]
	set pt [get_db $near_p .location]
	if {[llength $pt] < 2} {
		return
	}
	set px [lindex $pt 0]
	set py [lindex $pt 1]
	set g_llx [expr {max($core_llx, $px - 20)}]
	set g_lly [expr {max($core_lly, $py - 20)}]
	set g_urx [expr {min($core_urx, $px + 20)}]
	set g_ury [expr {min($core_ury, $py + 20)}]
	if {$g_urx > $g_llx && $g_ury > $g_lly} {
		createInstGroup $grp_name -guide [list $g_llx $g_lly $g_urx $g_ury]
		foreach s $insts {
			addInstToInstGroup $grp_name [get_db $s .name]
		}
		puts "INFO: Created placement guide $grp_name [list $g_llx $g_lly $g_urx $g_ury] near port [get_db $near_p .name]"
	}
}

set core_box [get_db current_design .core_bbox]
if {[llength $core_box] == 2} {
	set core_llx [lindex [lindex $core_box 0] 0]
	set core_lly [lindex [lindex $core_box 0] 1]
	set core_urx [lindex [lindex $core_box 1] 0]
	set core_ury [lindex [lindex $core_box 1] 1]

	# Reset synchronizer placement
	set sync_rst_insts [get_db insts -if {.name == "*u_sync_rst*"}]
	create_inst_group_near_port grp_sync_rst $sync_rst_insts [list "i_sreset_n"] \
		$core_llx $core_lly $core_urx $core_ury

	# i_ports synchronizer placement (flattened config inputs)
	set sync_i_ports_insts [get_db insts -if {.name == "*u_sync_data_i_ports*"}]
	create_inst_group_near_port grp_sync_i_ports $sync_i_ports_insts [list "i_ports_"] \
		$core_llx $core_lly $core_urx $core_ury

	# Output BUF+INV placement by dig 1b-DAC bus family (rtl_v19)
	set buf_main_insts [get_db insts -if {.name == "*u_out_buf_o_main*" || .name == "*u_out_inv_o_main*"}]
	create_inst_group_near_port grp_buf_o_main $buf_main_insts \
		[list "o_dig_prdig_1b_dac_in_main"] $core_llx $core_lly $core_urx $core_ury

	set buf_corr_insts [get_db insts -if {.name == "*u_out_buf_o_corr*" || .name == "*u_out_inv_o_corr*"}]
	create_inst_group_near_port grp_buf_o_corr $buf_corr_insts \
		[list "o_dig_prdig_1b_dac_in_corr"] $core_llx $core_lly $core_urx $core_ury

	set buf_mnc_insts [get_db insts -if {.name == "*u_out_buf_o_mnc*"}]
	create_inst_group_near_port grp_buf_o_mnc $buf_mnc_insts \
		[list "o_MNC_coeff_read_value"] $core_llx $core_lly $core_urx $core_ury
}

# One soft guide per MNC coefficient row: the write-value replica flops and
# that row's in_fg_row_q and mnc_cal_chan_row_q flops stay with that row's
# o_mnc_coeffs flops. No fixed box — placement chooses where the row sits.
set mnc_row_grouped 0
for {set mnc_row 0} {$mnc_row < 35} {incr mnc_row} {
	set mnc_row_insts [get_db insts -if ".name == \"*MNC_coeff_write_value_rep_q_reg\[$mnc_row\]\[*\" || .name == \"*o_mnc_coeffs_reg\[$mnc_row\]\[*\" || .name == \"*in_fg_row_q_reg\[$mnc_row\]*\" || .name == \"*mnc_cal_chan_row_q_reg\[$mnc_row\]*\""]
	if {[llength $mnc_row_insts] == 0} {
		puts "WARN: no write-value replica or o_mnc_coeffs flops for row $mnc_row"
		continue
	}
	set mnc_row_grp mnc_coeff_row_$mnc_row
	createInstGroup $mnc_row_grp -softGuide -density 0.65 -ar 1
	foreach mnc_row_inst $mnc_row_insts {
		addInstToInstGroup $mnc_row_grp [get_db $mnc_row_inst .name]
	}
	incr mnc_row_grouped [llength $mnc_row_insts]
	puts "INFO: soft guide $mnc_row_grp has [llength $mnc_row_insts] instance(s)"
}
if {$mnc_row_grouped == 0} {
	puts "ERROR: no MNC coefficient-row guides were created; check instance names"
	exit 1
}
puts "INFO: MNC coefficient-row soft guides cover $mnc_row_grouped instance(s)"

# Hold the CC_update flops and the wrapper foreground flop that enables them
# in one region the 30% placement cap can fill. in_fg_cc_q lives under
# gen_pipe_stages, so the CC_update instance pattern does not match it.
# Row guides above stay at 0.65.
set cc_update_insts [get_db insts -if {.name == *DAC_prdig_CC_update_inst* || .name == *in_fg_cc_q*}]
if {[llength $cc_update_insts] == 0} {
	puts "ERROR: no CC_update instances matched; check instance names"
	exit 1
}
set in_fg_cc_insts [get_db insts -if {.name == *in_fg_cc_q*}]
if {[llength $in_fg_cc_insts] == 0} {
	puts "ERROR: no in_fg_cc_q instances matched; check instance names"
	exit 1
}
createInstGroup cc_update -softGuide -density 0.3 -ar 1
foreach cc_update_inst $cc_update_insts {
	addInstToInstGroup cc_update [get_db $cc_update_inst .name]
}
puts "INFO: soft guide cc_update has [llength $cc_update_insts] instance(s)"

# Multiplier channel flop with the skew-row and skew-chain flops it drives.
set cc_mult_insts [get_db insts -if {.name == *DAC_prdig_CC_multiplier_inst*MNC_cal_channel_q* || .name == *DAC_prdig_CC_multiplier_inst*sk_row_q* || .name == *DAC_prdig_CC_multiplier_inst*sk_chain*}]
if {[llength $cc_mult_insts] == 0} {
	puts "ERROR: no CC_multiplier skew instances matched; check instance names"
	exit 1
}
createInstGroup cc_mult_skew -softGuide -density 0.3 -ar 1
foreach cc_mult_inst $cc_mult_insts {
	addInstToInstGroup cc_mult_skew [get_db $cc_mult_inst .name]
}
puts "INFO: soft guide cc_mult_skew has [llength $cc_mult_insts] instance(s)"

# DEM input flop with the sub-block in_prev flops it drives.
set dem_prev_insts [get_db insts -if {.name == *DEM_input_reg* || .name == *in_prev*}]
if {[llength $dem_prev_insts] == 0} {
	puts "ERROR: no DEM input / in_prev instances matched; check instance names"
	exit 1
}
createInstGroup dem_input_prev -softGuide -density 0.3 -ar 1
foreach dem_prev_inst $dem_prev_insts {
	addInstToInstGroup dem_input_prev [get_db $dem_prev_inst .name]
}
puts "INFO: soft guide dem_input_prev has [llength $dem_prev_insts] instance(s)"

# Read-channel one-hot with the coefficient read-row flops it drives.
set mnc_read_insts [get_db insts -if {.name == *rd_chan_oh_q* || .name == *mnc_coeff_read_row_q*}]
if {[llength $mnc_read_insts] == 0} {
	puts "ERROR: no MNC read-channel instances matched; check instance names"
	exit 1
}
createInstGroup mnc_read_chan -softGuide -density 0.3 -ar 1
foreach mnc_read_inst $mnc_read_insts {
	addInstToInstGroup mnc_read_chan [get_db $mnc_read_inst .name]
}
puts "INFO: soft guide mnc_read_chan has [llength $mnc_read_insts] instance(s)"

