## Compliant with PDK-EXT V1.0_2.0a

source ../../signoff_setup.tcl

set OFILE [open ./fillenv_sourceme w]

# Flow variables
puts $OFILE "\n# Flow Variables\n"
puts $OFILE "setenv PDK_HOME 					$GFVAR_PDK_HOME"
puts $OFILE "setenv BLOCK 						$GFVAR_DESIGN(name)"
puts $OFILE "setenv STDCELL_LIB_TYPE 		$GFVAR_STDCELL_LIB_TYPE"
puts $OFILE "setenv LAYOUT_FILE_TYPE_EXT 	${GFVAR_CALIBRE_LAYOUT_EXT}"
puts $OFILE "setenv CPU_COUNT 				$GFVAR_NUM_CPUS(calibre)"


# FILL Mandatory Variables
puts $OFILE "\n# FILL Mandatory Variables\n"
puts $OFILE "setenv TECHDIR_DRC 			$GFVAR_CALIBRE_DRC_TECHDIR"
puts $OFILE "setenv CALIBRE_DRC_DECK 	$GFVAR_CALIBRE_DRC_DECK"
puts $OFILE "setenv BEOL_STACK 			$GFVAR_STACK"
puts $OFILE "setenv LAYOUT_SYSTEM		${GFVAR_CALIBRE_LAYOUT_SYSTEM}"
puts $OFILE "setenv DESIGN_TYPE 			CELL"
puts $OFILE "setenv IOTYPE 				INLINE"
puts $OFILE "setenv CHIP_DIE_COUNT 		OVER_5CHIP_SHOT"

# FILL Optional Variables
puts $OFILE "\n# FILL Optional Variables\n"
puts $OFILE "setenv BATCH YES"

if {$GFVAR_CALIBRE_USE_FILL_GDS} {
	puts $OFILE "# Setting the LAYOUT PATH for DP Colored GDS generation and merge with FILL GDS in phy_ver/run_decomp_dp_merge directory"
	puts $OFILE "setenv LAYOUT_PATH ../run_fill/${GFVAR_DESIGN(name)}.merged.${GFVAR_CALIBRE_LAYOUT_EXT}"
} else {
	puts $OFILE "# Setting the LAYOUT PATH for DP Colored GDS generation and merge without FILL GDS in phy_ver/run_decomp_dp_merge directory"
	puts $OFILE "setenv LAYOUT_PATH ../run_stdcell_merge/${GFVAR_DESIGN(name)}_stdcell_merged.${GFVAR_CALIBRE_LAYOUT_EXT}"
}

puts $OFILE "setenv LAYOUT_PRIMARY 		${GFVAR_DESIGN(name)}"
close $OFILE

# Setup file for 22FDSOI BEOL fill in tcl
set OFILE [open ${GFVAR_DESIGN(name)}.cfill.setup w]
puts $OFILE "# Setup file for 22FDSOI BEOL"
puts $OFILE ""
puts $OFILE "set variables \{"
puts $OFILE "  \}"
puts $OFILE "set append_svrf \{"
puts $OFILE "  FRAME_REGION = (SIZE OPEN_FRAME BY -1.0) NOT (SIZE PROTECT BY 0.5)"
puts $OFILE "  PRIME_REGION = SIZE OUTLINE BY -1.0"
puts $OFILE "  \}"
puts $OFILE "set data_dir ${GFVAR_CALIBRE_FILL_TECHDIR}"
puts $OFILE "set tiles_gen_layer_override $GFVAR_CALIBRE_FILL_OPTION"
puts $OFILE "set boundary_layer_override OUTLINE"
puts $OFILE "set skip_cell_merge 0" 
puts $OFILE "set verbose 1"
puts $OFILE "set suffix_gen_tiles_output _gt"
puts $OFILE "set tech_node 22fdsoi"
puts $OFILE "set beol_only 0"
puts $OFILE "set pci_marker 0"
puts $OFILE "set nplus_select 0"
puts $OFILE "set nepi_max_dens 0.15"
puts $OFILE "set pepi_max_dens 0.17"
puts $OFILE "set beol_max_dens 0.68"
puts $OFILE "set ncpu $GFVAR_NUM_CPUS(calibre)"
puts $OFILE "# BEOL CFILLOPC effort level option"
puts $OFILE "# Note: Effort level must be an integer between 1 and 10"
puts $OFILE "set effort_level 2"

close $OFILE
