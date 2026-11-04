# Keep the intentional reset-tree and write-value replica flops from being merged by
# Genus (GLO-42 merged ~90 r_local_reset_n flops into 4 in pnr_v34). Source after
# init_design and before syn_generic. Do not use preserve/dont_touch here: Innovus
# must still be able to resize these flops.
set no_merge_seq_insts [get_db insts -if {.name == *r_local_reset_n* || .name == *rst_tree* || .name == *write_value_rep_q* || .name == *mnc_mode_dem_q* || .name == *in_fg_row_q* || .name == *mnc_cal_chan_row_q* || .name == *in_fg_cc_q*}]
puts "INFO: optimize_merge_seq false on [llength $no_merge_seq_insts] reset-tree/replica instance(s)"
if {[llength $no_merge_seq_insts] == 0} {
	puts "ERROR: no reset-tree/replica instances matched; check naming"
	exit 1
}
set_db $no_merge_seq_insts .optimize_merge_seq false
