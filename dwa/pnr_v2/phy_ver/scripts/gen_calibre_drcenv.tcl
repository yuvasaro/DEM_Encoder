## Compliant with PDK-EXT V1.0_2.0a

source ../../signoff_setup.tcl

set OFILE [open ./drcenv_sourceme w]

# Flow variables
puts $OFILE "\n# Flow Variables\n"
puts $OFILE "setenv PDK_HOME 					$GFVAR_PDK_HOME"
puts $OFILE "setenv BLOCK 						$GFVAR_DESIGN(name)"
puts $OFILE "setenv STDCELL_LIB_TYPE 		$GFVAR_STDCELL_LIB_TYPE"
puts $OFILE "setenv DP_LAYOUT_OUT 			${GFVAR_CALIBRE_LAYOUT_SYSTEM}"
puts $OFILE "setenv LAYOUT_FILE_TYPE_EXT 	${GFVAR_CALIBRE_LAYOUT_EXT}"
puts $OFILE "setenv CPU_COUNT 				$GFVAR_NUM_CPUS(calibre)"


# DRC Mandatory Variables
puts $OFILE "\n# DRC Mandatory Variables\n"
puts $OFILE "setenv TECHDIR_DRC 			$GFVAR_CALIBRE_DRC_TECHDIR"
puts $OFILE "setenv CALIBRE_DRC_DECK 	$GFVAR_CALIBRE_DRC_DECK"
puts $OFILE "setenv BEOL_STACK 			$GFVAR_STACK"
puts $OFILE "setenv LAYOUT_SYSTEM		${GFVAR_CALIBRE_LAYOUT_SYSTEM}"
puts $OFILE "setenv DESIGN_TYPE 			CELL"
puts $OFILE "setenv IOTYPE 				INLINE"
puts $OFILE "setenv CHIP_DIE_COUNT 		OVER_5CHIP_SHOT"

# DRC Optional Variables
puts $OFILE "\n# DRC Optional Variables\n"
puts $OFILE "setenv BATCH YES"

if {[file exists ../run_decomp_dp_merge/${GFVAR_DESIGN(name)}.final.${GFVAR_CALIBRE_LAYOUT_EXT}]} {
	puts $OFILE "# Setting the LAYOUT PATH for Final DRC / LVS / MAS / PM Checks"
	puts $OFILE "setenv LAYOUT_PATH ../run_decomp_dp_merge/${GFVAR_DESIGN(name)}.final.${GFVAR_CALIBRE_LAYOUT_EXT}"
} else {
	if {$GFVAR_CALIBRE_USE_FILL_GDS} {
		puts $OFILE "# Setting the LAYOUT PATH for DP Colored GDS generation and merge with FILL GDS in phy_ver/run_decomp_dp_merge directory"
		puts $OFILE "setenv LAYOUT_PATH ../run_fill/${GFVAR_DESIGN(name)}.merged.${GFVAR_CALIBRE_LAYOUT_EXT}"
	} else {
		puts $OFILE "# Setting the LAYOUT PATH for DP Colored GDS generation and merge without FILL GDS in phy_ver/run_decomp_dp_merge directory"
		puts $OFILE "setenv LAYOUT_PATH ../run_stdcell_merge/${GFVAR_DESIGN(name)}_stdcell_merged.${GFVAR_CALIBRE_LAYOUT_EXT}"
	}
}
puts $OFILE "setenv LAYOUT_PRIMARY 		${GFVAR_DESIGN(name)}"
puts $OFILE "setenv RESULTS_DATABASE	${GFVAR_DESIGN(name)}.drc.ascii"
puts $OFILE "setenv SUMMARY_REPORT 		${GFVAR_DESIGN(name)}.drc.report"
puts $OFILE "setenv AUTO 					${GFVAR_CALIBRE_AUTO_RULES}"
puts $OFILE "setenv C_ORIENTATION		VERTICAL"
puts $OFILE "setenv ERROR_LIMITATION	UNLIMITED"
puts $OFILE "setenv RECOMMENDED_RULES 	NO"
puts $OFILE "setenv DENSITY_RESULTS 	./density.reports"
puts $OFILE "setenv ANTENNA_DEBUG 		NO"
puts $OFILE "setenv HV_DEBUG 				NO"
puts $OFILE "setenv HV_DEBUG_DETAILED 	NO"
puts $OFILE "setenv BOOLEAN_DEBUG	 	NO"
puts $OFILE "setenv DENSITY_DEBUG	 	NO"
#puts $OFILE "setenv MOB_OPTION 			" ;# [NMOB/WMOB] Required only when DESIGN_TYPE = CHIP*

# DRC DECOMP Switches with DP_colored GDS/OASIS merged or not
if {[file exists ../run_decomp_dp_merge/${GFVAR_DESIGN(name)}.final.${GFVAR_CALIBRE_LAYOUT_EXT}]} {
    puts $OFILE "\n# DRC Check with colored M2\n"
    puts $OFILE "setenv DP_OFF_ALL 					YES"
    puts $OFILE "setenv DP_GENERATION_TOOL_ALL 	NO"
    puts $OFILE "setenv DP_CHECK_DESIGN_ALL 		NO"
    puts $OFILE "setenv DP_FLAT_DESIGN_ALL 		NO"
} else {
    puts $OFILE "\n# DRC Check with uncolored M2\n"
    puts $OFILE "setenv DP_OFF_ALL 					NO"
    puts $OFILE "setenv DP_GENERATION_TOOL_ALL	YES"
    puts $OFILE "setenv DP_CHECK_DESIGN_ALL 		YES"
    puts $OFILE "setenv DP_FLAT_DESIGN_ALL 		YES"
	 puts $OFILE "setenv DP_APPLY_BALANCING		YES"
	 puts $OFILE "setenv DP_DECOMP_PREVIEW 		NO"
}
close $OFILE
