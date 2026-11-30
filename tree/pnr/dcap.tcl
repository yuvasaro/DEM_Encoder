# Decoupling capacitors
addFiller -cell HDBLVT20_DCAP_V4_8 HDBLVT20_DCAP_V4_64 HDBLVT20_DCAP_V4_32 HDBLVT20_DCAP_V4_16 HDBLVT20_DCAP_V4_5 -prefix DCAP

# Fillers after the decaps, so the decaps take the wide gaps and the fillers
# only mop up what is left. Without this pass the rows have real gaps in them,
# which is a DRC problem (continuous-OD / well continuity) and leaves the
# utilisation figure in summaryReport meaningless next to dwa's.
addFiller -cell {HDBLVT20_FILL64 HDBLVT20_FILL32 HDBLVT20_FILL16 HDBLVT20_FILL8 HDBLVT20_FILL4 HDBLVT20_FILL2 HDBLVT20_FILL1} -prefix FILL -fitGap
