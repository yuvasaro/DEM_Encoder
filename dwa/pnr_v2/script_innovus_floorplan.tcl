# ---------------------------------------------------------------------------
# Floorplan for dwa_encoder.
#
# The example version of this file was ~450 lines of DSP-specific work: a
# 1600 x 430 um die, hand-ordered pin rows for 174 dig-1b-DAC output pins, an
# i_sclk pin 225 um below the top edge, and soft placement guides for 35 MNC
# coefficient rows, CC_update, CC_multiplier skew and DEM in_prev flops. Every
# one of those guides ends in "exit 1" when its instance pattern matches
# nothing, so on this design the example script aborts at the first guide.
#
# dwa_encoder is 78 instances and ~30 um^2 of logic with 18 ports, so none of
# that applies. This is the whole floorplan it needs.
# ---------------------------------------------------------------------------

floorPlan -site GF22_SST -s $core_width $core_height \
	$core_margin $core_margin $core_margin $core_margin

# M2 track pattern, carried over from the example: this is a tech setting, not
# a design one.
add_tracks -pitch_pattern {{{M2 offset 0.12 {pitch 0.080 repeat 6} pitch 0.24}}}

# ---- Pin placement ----
# Same assignment the validated pnr/ flow uses: clk, reset and therm_in on the
# left edge, therm_out on the right, metal 3, 0.8 um spacing. Keeping the two
# flows' pin placement identical is deliberate so post-route numbers from
# pnr/ and pnr_v2/ stay comparable.
set left_pins [concat [list $clock_port $reset_port] $data_inputs]

editPin -pinWidth 0.1 -pinDepth 0.6 -fixedPin 1 -fixOverlap 1 -unit MICRON \
	-spreadDirection clockwise -side Left -layer 3 -spreadType center \
	-spacing 0.8 -pin $left_pins

editPin -pinWidth 0.1 -pinDepth 0.6 -fixedPin 1 -fixOverlap 1 -unit MICRON \
	-spreadDirection counterclockwise -side Right -layer 3 -spreadType center \
	-spacing 0.8 -pin $data_outputs

checkPinAssignment

# Every port must have landed somewhere. Catches a renamed or missed bus bit
# before placement rather than at route.
set unplaced {}
foreach p [get_db ports] {
	set loc [get_db $p .location]
	if {$loc eq "" || $loc eq "0.0 0.0"} {
		lappend unplaced [get_db $p .name]
	}
}
if {[llength $unplaced] > 0} {
	puts "ERROR: ports with no pin location: $unplaced"
	exit 1
}
puts "INFO: placed [llength [get_db ports]] pins ([llength $left_pins] left, [llength $data_outputs] right)"

saveDesign chkpoint_innovus_floorplan
