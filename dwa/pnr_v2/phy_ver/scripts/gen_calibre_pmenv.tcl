source ../../signoff_setup.tcl

set OFILE [open  RUN_LN22FDX_PM_add w]

puts $OFILE "#!/bin/csh -f"

puts $OFILE "\n# PM Flow variables\n"
puts $OFILE "setenv PROJECT_NAME 			${GFVAR_DESIGN(name)}"
puts $OFILE "setenv BLOCK			 			${GFVAR_DESIGN(name)}"
puts $OFILE "setenv LAYOUT_PRIMARY 			${GFVAR_DESIGN(name)}"
puts $OFILE "setenv TECHDIR_DFM_DRCPLUS	${GFVAR_PDK_HOME}/DFM/DRCplus/Calibre/PM"
puts $OFILE "setenv TECHDIR_DFM_SIGNOFF 	${GFVAR_PDK_HOME}/DFM/SIGN-OFF_Wrapper"
puts $OFILE "setenv CPU_COUNT 				${GFVAR_NUM_CPUS(calibre)}"
puts $OFILE "setenv AUTO 						${GFVAR_CALIBRE_AUTO_RULES}"
puts $OFILE "setenv PM_RULE_SCORING 		YES"
puts $OFILE "setenv SKIP_CELL 				\'\'"
puts $OFILE "setenv LAYOUT_SYSTEM			${GFVAR_CALIBRE_LAYOUT_SYSTEM}"

if {[file exists ../run_decomp_dp_merge/${GFVAR_DESIGN(name)}.final.${GFVAR_CALIBRE_LAYOUT_EXT}]} {
	puts $OFILE "# Setting the LAYOUT PATH for Final DFM Checks"
	puts $OFILE "setenv LAYOUT_PATH ../run_decomp_dp_merge/${GFVAR_DESIGN(name)}.final.${GFVAR_CALIBRE_LAYOUT_EXT}"
} else {
	puts "ERROR: Final Colored GDS is not available. It is mandatory for final DFM checks. Kindly check your previous flow steps"
	exit
}
close $OFILE
