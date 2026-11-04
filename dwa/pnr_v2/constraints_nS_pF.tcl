# Units: ns, pF.
# Production clock is 3.030 GHz (0.330 ns period).
# sync_inputs / outputs / async_inputs come from setup.tcl helpers
# (clock_port, sync_input_globs).

create_clock -name core_clk -period 0.330 -waveform {0.000 0.165} [get_ports $clock_port]
set_clock_transition 0.030 [get_clocks core_clk]
set_clock_uncertainty -setup 0.030 [get_clocks core_clk]
set_clock_uncertainty -hold  0.030 [get_clocks core_clk]

# The only synchronous data inputs approved for interface characterization.
set sync_inputs [get_sync_input_names]
if {$sync_inputs eq ""} {
	error "No $sync_input_globs ports found; refusing to run with an unconstrained interface"
}

# Seed point for implementation, based on the pnr_v7_input_delay_50ps hold-clean run.
# These are separate assertions so the final asymmetric window can be swept on the
# routed database. They are not the final characterized interface limits.
set_input_delay -min 0.050 -clock core_clk -reference_pin $clock_port $sync_inputs
set_input_delay -max 0.050 -clock core_clk -reference_pin $clock_port $sync_inputs

set outputs [get_output_port_names]
if {$outputs eq ""} {
	error "No output ports found; refusing to run without output constraints"
}

# Zero-setup/zero-hold external receiver seed. The final capture-clock contract
# requires the custom receiver setup/hold values and is characterized separately.
set_output_delay -min -0.160 -clock core_clk -reference_pin $clock_port $outputs
set_output_delay -max -0.160 -clock core_clk -reference_pin $clock_port $outputs
set_load 0.030 $outputs

# All other non-clock inputs are approved as asynchronous/configuration paths.
set async_inputs [get_async_input_names]
if {$async_inputs ne ""} {
	set_false_path -from $async_inputs
}
