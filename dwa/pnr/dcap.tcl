# Decoupling capacitors
addFiller -cell HDBLVT20_DCAP_V4_8 HDBLVT20_DCAP_V4_64 HDBLVT20_DCAP_V4_32 HDBLVT20_DCAP_V4_16 HDBLVT20_DCAP_V4_5 -prefix DCAP
addFiller -cell {HDBLVT20_FILL_64 HDBLVT20_FILL_32 HDBLVT20_FILL_16 HDBLVT20_FILL_8 HDBLVT20_FILL_4 HDBLVT20_FILL_2 HDBLVT20_FILL_1} -prefix FILL -fitGap

globalNetConnect VDD -type pgpin -pin VDD -inst * -verbose
globalNetConnect VSS -type pgpin -pin VSS -inst * -verbose
globalNetConnect VDD -type tiehi -pin VDD -inst *
globalNetConnect VSS -type tielo -pin VSS -inst *
globalNetConnect VDD -inst * -override -pin VNW_N -type pgpin
globalNetConnect VSS -inst * -override -pin VPW_P -type pgpin
applyGlobalNets

sroute
