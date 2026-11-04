# read in setup flow variables file
source ../../signoff_setup.tcl

set SOURCE_GDS ../design_data/gds/$GFVAR_DESIGN(name).routed.gds.gz

puts "\nINFO: reading in the gds from ../design_data/gds/$GFVAR_DESIGN(name).routed.gds.gz"
set IN_LAYOUT [layout create $SOURCE_GDS -dt_expand -preservePaths  -preserveProperties ]

# merge in user macros from 
foreach libgds [array names GFVAR_STDCELL_GDS] {
	if { ([file exists $GFVAR_STDCELL_GDS($libgds)] && [file readable $GFVAR_STDCELL_GDS($libgds)]) } {
		lappend LIB_GDS_LIST $GFVAR_STDCELL_GDS($libgds)
		puts "\nINFO: merging in user macro gds ${libgds}"
    		eval "\$IN_LAYOUT import layout $GFVAR_STDCELL_GDS($libgds) FALSE overwrite -dt_expand -preservePaths -preserveTextAttributes -preserveProperties"
    	}
}


## create water mark
#set TimeStamp [clock format [clock seconds] -gmt 1]
#set water_mark "$TimeStamp | $GFVAR_DESIGN(name)  $SOURCE_GDS, RUN_DIR : [exec pwd],  LIB_GDS_LIST : $LIB_GDS_LIST"
#set alpha_layer "62.20"
#
#if { ! [$IN_LAYOUT exists layer $alpha_layer] } then {
#    $IN_LAYOUT create layer $alpha_layer
#}
#
##puts "Adding water mark $water_mark to alpha layer $alpha_layer"   
#$IN_LAYOUT create text $GFVAR_DESIGN(name) $alpha_layer 0 -120 $water_mark

# uncolor M2 standard cell pins
puts "Uncoloring M2 standard cell pins"
set LAYER_MAPPING {}
foreach LAYER [$IN_LAYOUT layers] {
    # CELL Boundry:
    switch $LAYER { \
                        17.235 { append LAYER_MAPPING " -map ${LAYER} 17 0" } \
                        17.236 { append LAYER_MAPPING " -map ${LAYER} 17 0" } \
                        212.121 	{ append LAYER_MAPPING " -map ${LAYER} 62 21" } \
                        15     { append LAYER_MAPPING " -map ${LAYER} 15 20" } \
                        default { append LAYER_MAPPING " -map ${LAYER}"       }
    }
}

puts "\nlayer mapping ..."
puts "${LAYER_MAPPING}"

puts "\nINFO: Writing out merged ${GFVAR_CALIBRE_LAYOUT_SYSTEM}"
if {$GFVAR_CALIBRE_LAYOUT_SYSTEM == "OASIS"} {
   eval \$IN_LAYOUT oasisout $GFVAR_DESIGN(name)_stdcell_merged.${GFVAR_CALIBRE_LAYOUT_EXT} $GFVAR_DESIGN(name) ${LAYER_MAPPING}
   puts "\nINFO: Writing out merged gds oasis" 
 } else  {
   eval \$IN_LAYOUT gdsout $GFVAR_DESIGN(name)_stdcell_merged.${GFVAR_CALIBRE_LAYOUT_EXT} $GFVAR_DESIGN(name) ${LAYER_MAPPING}
   puts "\nINFO: Writing out merged gds done" 
 }


