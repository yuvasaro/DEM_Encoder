## Script to merge DP_Colored.gds with Chip GDS using overlay approach
# read in setup flow variables file
source ../../signoff_setup.tcl

set GFVAR_EXT [string tolower ${GFVAR_CALIBRE_LAYOUT_SYSTEM}]

set COLORED_FILE "./DP_colored.${GFVAR_EXT}"
set timesuf [clock seconds]
set DPT_SUFFIX "_${timesuf}"

if {[file exists $COLORED_FILE] } {
 puts "Info: Load Filled Layout"
 eval "\nlayout filemerge -infile { -name $COLORED_FILE -suffix $DPT_SUFFIX } -out temp.${GFVAR_CALIBRE_LAYOUT_EXT}"
 set IN_LAYOUT [layout create ../run_fill/$GFVAR_DESIGN(name).merged.${GFVAR_CALIBRE_LAYOUT_EXT} -dt_expand -preservePaths -preserveTextAttributes -preserveProperties ]
 set top_cell [$IN_LAYOUT topcell]
 puts "Info: Load DP Cell"
 eval "\$IN_LAYOUT import layout temp.${GFVAR_CALIBRE_LAYOUT_EXT} TRUE append -dt_expand -preservePaths -preserveTextAttributes -preserveProperties"
 
 puts "Info: Create reference"
 eval "\$IN_LAYOUT create ref $top_cell ${GFVAR_DESIGN(name)}${DPT_SUFFIX} 0 0 0 0 1.0" 
 #$IN_LAYOUT delete layer 136.103
 puts "Info: Non colored M2/M1 is not deleted, to avoid LVS label issue on M1 and M2"
# $IN_LAYOUT delete layer 17.0
# $IN_LAYOUT delete layer 15.0
 puts "Info: Write final GDS"
  file delete -force temp.${GFVAR_CALIBRE_LAYOUT_EXT}
 if {$GFVAR_CALIBRE_LAYOUT_SYSTEM == "OASIS"} {
  eval \$IN_LAYOUT oasisout $GFVAR_DESIGN(name).final.${GFVAR_CALIBRE_LAYOUT_EXT} $GFVAR_DESIGN(name)
 } else {
  eval \$IN_LAYOUT gdsout $GFVAR_DESIGN(name).final.${GFVAR_CALIBRE_LAYOUT_EXT} $GFVAR_DESIGN(name)
  }
} else { 
 puts "ERROR: Now $COLORED_FILE file found"
}
