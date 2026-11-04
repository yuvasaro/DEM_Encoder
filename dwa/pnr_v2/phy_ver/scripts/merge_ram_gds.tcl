## The Script is provided by GLOBALFOUNDRIES as an example and that need to be adjusted to the design needs by customers
## This Script is not an official deliverable
### Script for merging SRAM with Routed GDS
### Script V.02 from Nov. 9th 2017

# read in setup flow variables file
source ../../signoff_setup.tcl

if { [file exists  "../run_stdcell_merge/$GFVAR_DESIGN(name)_stdcell_merged.${GFVAR_CALIBRE_LAYOUT_EXT}" ] } {
 set SOURCE_GDS "../run_stdcell_merge/$GFVAR_DESIGN(name)_stdcell_merged.${GFVAR_CALIBRE_LAYOUT_EXT}"
 puts "\nINFO: Using assemble flow GDS \n"

 puts "\nINFO: reading in the gds from ${SOURCE_GDS}"


 # merge in user HM macros from 
 set LIB_GDS_LIST ""
 if { [info exists GFVAR_RAM_GDS] } {
 foreach libgds $GFVAR_RAM_GDS {
	if { ([file exists $libgds] && [file readable $libgds]) } {
		puts "\nINFO: Adding RAM gds ${libgds} to the list."
		append LIB_GDS_LIST " -in $libgds "
    	} else {
	        puts "\nWARN: RAM gds ${libgds} not found."
	}
   }
 ## 2 step merging approach. First all RAMs are merged into one file to maintain the RAM hierarchy and to
 ## avoid overwriting subckts. in a RAM GDS of another file.
 ## The merge ram.gds will be merged into the full chip in step 2
 puts "\nINFO: merging starts"
 ## RAM pre merge done to avoid overwriting SRAM subcircuits when doing top-level merge.
 eval "\nlayout filemerge ${LIB_GDS_LIST} -out ram.gds -mode rename -smartdiff -reportconflicts "

 eval "\nlayout filemerge -in ${SOURCE_GDS} -in ram.gds -out temp.${GFVAR_CALIBRE_LAYOUT_EXT} -mode overwrite -reportconflicts -topcell ${GFVAR_DESIGN(name)}"
 
 set IN_LAYOUT [layout create temp.${GFVAR_CALIBRE_LAYOUT_EXT} -dt_expand -preservePaths  -preserveProperties ]
 puts "\nINFO: RAM merging done"
 file delete -force temp.${GFVAR_CALIBRE_LAYOUT_EXT}
} else {
 
  puts "\nINFO: NO RAM merging needed loading $SOURCE_GDS"
  set IN_LAYOUT [layout create ${SOURCE_GDS} -dt_expand -preservePaths  -preserveProperties ]
 
}
 
 set LAYER_MAPPING {}
# foreach LAYER [$IN_LAYOUT layers] {
#    # CELL Boundry:
#    switch $LAYER { \
#			15     { append LAYER_MAPPING " -map ${LAYER} 15 20" } \
#			default { append LAYER_MAPPING " -map ${LAYER}"       }
#    }
# }

 puts "\nINFO: layer mapping ..."
 puts "${LAYER_MAPPING}"

puts "\nINFO: Writing out merged ${GFVAR_CALIBRE_LAYOUT_SYSTEM}"
if {$GFVAR_CALIBRE_LAYOUT_SYSTEM == "OASIS"} {
   eval \$IN_LAYOUT oasisout $GFVAR_DESIGN(name)_all_merged.${GFVAR_CALIBRE_LAYOUT_EXT} $GFVAR_DESIGN(name) ${LAYER_MAPPING}
   puts "\nINFO: Writing out merged oasis done" 
 } else  {
   eval \$IN_LAYOUT gdsout $GFVAR_DESIGN(name)_all_merged.${GFVAR_CALIBRE_LAYOUT_EXT} $GFVAR_DESIGN(name) ${LAYER_MAPPING}
   puts "\nINFO: Writing out merged gds done" 
 }

file delete -force temp.${GFVAR_CALIBRE_LAYOUT_EXT}
 
} else {
 puts "\nINFO: No Chip level layout with merged Std. Cells found \n"
}
