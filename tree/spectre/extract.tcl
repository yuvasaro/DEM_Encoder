set design tree_encoder
set outdir ../spectre/extracted

file mkdir $outdir

restoreDesign route.enc.dat $design

setExtractRCMode -engine postRoute
extractRC

write_parasitics -format SPF -output $outdir/${design}.spf
rcOut -spef $outdir/${design}.spef
saveNetlist $outdir/${design}.pnr.v
defOut -netlist -routing $outdir/${design}.def
streamOut $outdir/${design}.gds2

exit
