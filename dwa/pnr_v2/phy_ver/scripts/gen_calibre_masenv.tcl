source ../../signoff_setup.tcl

set OFILE [open  mas_parameters.config w]

# Flow variables
puts $OFILE "\n# Flow Variables\n"
puts $OFILE "setenv PDK_HOME 					$GFVAR_PDK_HOME"
puts $OFILE "setenv STDCELL_LIB_TYPE 		$GFVAR_STDCELL_LIB_TYPE"
puts $OFILE "setenv LAYOUT_FILE_TYPE_EXT 	${GFVAR_CALIBRE_LAYOUT_EXT}"
puts $OFILE "setenv CPU_COUNT 				$GFVAR_NUM_CPUS(calibre)"

# MAS Mandatory Variables
puts $OFILE "\n# Mandatory MAS Variables\n"
puts $OFILE "setenv MAS_TOP_CELL 		$GFVAR_DESIGN(name)"
puts $OFILE "setenv BEOL_STACK 			${GFVAR_STACK}"
puts $OFILE "setenv AUTO 					${GFVAR_CALIBRE_AUTO_RULES}"
puts $OFILE "setenv MAS_TOOL 				DFM"
puts $OFILE "setenv MAS_DRC_OUT			ALL"
puts $OFILE "setenv DESIGN_TYPE 			STDCELL"
puts $OFILE "setenv POTFIX_GUIDE 		TRUE"
puts $OFILE "setenv GEN_POTFIX_LAYOUT	TRUE"
puts $OFILE "setenv EXCLUDE_CELL			OFF"
puts $OFILE "setenv MAS_EXC_CELL_FILE  \" \""

if {[file exists ../run_decomp_dp_merge/${GFVAR_DESIGN(name)}.final.${GFVAR_CALIBRE_LAYOUT_EXT}]} {
	puts $OFILE "# Setting the LAYOUT PATH for Final DFM Checks"
	puts $OFILE "setenv LAYOUT_PATH ../run_decomp_dp_merge/${GFVAR_DESIGN(name)}.final.${GFVAR_CALIBRE_LAYOUT_EXT}"
} else {
	puts "ERROR: Final Colored GDS is not available. It is mandatory for final DFM checks. Kindly check your previous flow steps"
	exit
}
close $OFILE

