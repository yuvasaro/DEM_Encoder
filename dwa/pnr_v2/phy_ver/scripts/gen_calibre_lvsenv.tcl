## Compliant with PDK-EXT V1.0_2.0a

source ../../signoff_setup.tcl

set OFILE [open ./lvsenv_sourceme w]

# Flow variables
puts $OFILE "\n# Flow Variables\n"
puts $OFILE "setenv PDK_HOME 					$GFVAR_PDK_HOME"
puts $OFILE "setenv TECHDIR_LVS 				$GFVAR_CALIBRE_LVS_TECHDIR"
puts $OFILE "setenv CALIBRE_LVS_DECK 		$GFVAR_CALIBRE_LVS_DECK\n"
puts $OFILE "setenv BLOCK 						$GFVAR_DESIGN(name)"
puts $OFILE "setenv STDCELL_LIB_TYPE 		$GFVAR_STDCELL_LIB_TYPE"
puts $OFILE "setenv LAYOUT_FILE_TYPE_EXT 	${GFVAR_CALIBRE_LAYOUT_EXT}"
puts $OFILE "setenv CPU_COUNT 				$GFVAR_NUM_CPUS(calibre)"

# LVS Mandatory Variables
puts $OFILE "\n# LVS Mandatory Variables\n"
puts $OFILE "setenv BEOL_STACK 			$GFVAR_STACK"
puts $OFILE "setenv PKG_OPTION 			LBthick"
puts $OFILE "setenv SOURCE_SYSTEM 		SPICE"
puts $OFILE "setenv SOURCE_PRIMARY 		${GFVAR_DESIGN(name)}"
puts $OFILE "setenv SOURCE_PATH 			../run_v2lvs/${GFVAR_DESIGN(name)}.v2lvs.net\n"
puts $OFILE "setenv SOURCE_LVS_NETLIST ../design_data/verilog/${GFVAR_DESIGN(name)}.routed.lvs.v"
puts $OFILE "setenv LVS_REPORT 			${GFVAR_DESIGN(name)}.lvs.report"
puts $OFILE "setenv LAYOUT_SYSTEM		${GFVAR_CALIBRE_LAYOUT_SYSTEM}"
puts $OFILE "setenv LAYOUT_PRIMARY 		${GFVAR_DESIGN(name)}"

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

foreach hfile [array names GFVAR_STDCELL_HCELL] {
	exec cat $GFVAR_STDCELL_HCELL($hfile) >> HCELL_LIST
}

exec /bin/sed "/#/d" HCELL_LIST > HCELL_LIST_WITHOUT_COMMENTS 
exec /bin/sed -i "1i $GFVAR_DESIGN(name) $GFVAR_DESIGN(name)" HCELL_LIST_WITHOUT_COMMENTS

# LVS Optional Variables required for batch mode run
puts $OFILE "\n# LVS Optional Variables\n"
puts $OFILE "setenv HCELL_LIST 			\"HCELL_LIST_WITHOUT_COMMENTS\"\n"
puts $OFILE "setenv INCLUDE_FILE 		$GFVAR_LVS_INCLUDE_LIST"

close $OFILE
