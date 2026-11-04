# Resume: re-run reports, verification and output generation against the
# checkpoint saved at the end of the fill stage, without repeating place,
# CTS, route or fill.
#
#   innovus -no_gui -files script_innovus_resume_outputs.tcl
#
# Use chkpoint_innovus_postroute.enc.dat instead if the fill stage is the part
# you need to redo.

source setup.tcl
setMultiCpuUsage -localCpu $cpu_usage_num

set resume_checkpoint chkpoint_innovus_fill.enc.dat
if {![file isdirectory $resume_checkpoint]} {
	puts "ERROR: checkpoint $resume_checkpoint not found in [pwd]"
	puts "ERROR: available checkpoints: [glob -nocomplain chkpoint_innovus*.enc.dat]"
	exit 1
}
restoreDesign $resume_checkpoint $design

setDesignMode -process 22
setAnalysisMode -analysisType onChipVariation -cppr both

source script_innovus_outputs.tcl

exit
