# Full-design check that no_merge_reset_tree.tcl keeps the reset-tree and replica
# flops through syn_generic (where pnr_v34 merged them). Same setup as script_genus.tcl,
# stops after syn_generic. Run: genus -files test_merge_attr_genus.tcl -log test_merge_attr
source setup.tcl
set_multi_cpu_usage -local_cpu $cpu_usage_num
set_db init_hdl_search_path [list $rtl_root]

read_mmmc mmmc_setup.tcl
read_physical -lefs $init_lef_file
read_hdl -sv $rtl_list
elaborate $rtl_top
delete_unloaded_undriven -all [get_db designs]
init_design

set_db [get_db designs] .max_fanout 15
set_db [get_db designs] .max_transition 0.040
set_db syn_global_effort high
if {[file readable apply_timing_derates.tcl]} {
	source apply_timing_derates.tcl
}
source ban_scan_flops_genus.tcl
set sync_insts [get_db insts *u_sync*]
if {[llength $sync_insts] > 0} {
	set_db $sync_insts .preserve true
	set_db $sync_insts .dont_touch true
}
set buf_insts [get_db insts *u_out_buf*]
if {[llength $buf_insts] > 0} {
	set_db $buf_insts .preserve true
	set_db $buf_insts .dont_touch true
}

source no_merge_reset_tree.tcl

proc count_seq {pattern} {
	set n 0
	foreach i [get_db insts -if ".name == $pattern"] {
		if {[get_db $i .is_sequential] eq "true"} { incr n }
	}
	return $n
}
set patterns {*rst_tree* *r_local_reset_n_reg* *r_local_reset_n_leaf* *r_local_reset_n_ctl* *write_value_rep_q*}
foreach p $patterns { puts "COUNT pre_generic  $p : [count_seq $p]" }

syn_generic

foreach p $patterns { puts "COUNT post_generic $p : [count_seq $p]" }
exit
