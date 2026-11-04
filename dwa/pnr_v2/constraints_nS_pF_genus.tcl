# Units: ns, pF.
# Synthesis is intentionally overconstrained to 0.300 ns; production PnR/signoff
# uses 0.330 ns in constraints_nS_pF.tcl.
# Port lists from setup.tcl helpers (clock_port, sync_input_globs).

create_clock -name core_clk -period 0.300 -waveform {0.000 0.150} [get_ports $clock_port]
set_clock_transition 0.030 [get_clocks core_clk]
set_clock_uncertainty -setup 0.030 [get_clocks core_clk]
set_clock_uncertainty -hold  0.030 [get_clocks core_clk]

set sync_inputs [get_sync_input_names]
if {$sync_inputs eq ""} {
	error "No $sync_input_globs ports found; refusing to synthesize an unconstrained interface"
}
set_input_delay -min 0.050 -clock core_clk -reference_pin $clock_port $sync_inputs
set_input_delay -max 0.050 -clock core_clk -reference_pin $clock_port $sync_inputs

set outputs [get_output_port_names]
if {$outputs eq ""} {
	error "No output ports found; refusing to synthesize without output constraints"
}
set_output_delay -min -0.160 -clock core_clk -reference_pin $clock_port $outputs
set_output_delay -max -0.160 -clock core_clk -reference_pin $clock_port $outputs
set_load 0.030 $outputs

set async_inputs [get_async_input_names]
if {$async_inputs ne ""} {
	set_false_path -from $async_inputs
}
