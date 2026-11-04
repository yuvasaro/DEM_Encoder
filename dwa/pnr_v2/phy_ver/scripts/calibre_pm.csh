#!/bin/tcsh
#assuming $PDK_HOME is set properly

source ./RUN_LN22FDX_PM_add

cp -p $TECHDIR_DFM_DRCPLUS/RUN_LN22FDX_PM .
tclsh ../scripts/gen_calibre_pmenv.tcl
echo "INFO-DRCPLUS: Changing RUN_LN22FDX_PM file that was copied from PDK"
fgrep -v "csh" 		  				RUN_LN22FDX_PM > RUN_LN22FDX_PM.mod
fgrep -v '""'		  					RUN_LN22FDX_PM.mod > RUN_LN22FDX_PM.mod1
fgrep -v "LAYOUT_PRIMARY" 			RUN_LN22FDX_PM.mod1 > RUN_LN22FDX_PM.mod
grep -P -v "\tPM_RULE_SCORING" 	RUN_LN22FDX_PM.mod > RUN_LN22FDX_PM.mod1
fgrep -v "BEOL_STACK"	  			RUN_LN22FDX_PM.mod1 > RUN_LN22FDX_PM.mod
fgrep -v "AUTO"	  					RUN_LN22FDX_PM.mod > RUN_LN22FDX_PM.mod1

chmod +w RUN_LN22FDX_PM
## updating PM run script from PDK
cat RUN_LN22FDX_PM_add RUN_LN22FDX_PM.mod1 > RUN_LN22FDX_PM

## removing temp files
\rm RUN_LN22FDX_PM.mod1
\rm RUN_LN22FDX_PM_add
\rm RUN_LN22FDX_PM.mod

./RUN_LN22FDX_PM
