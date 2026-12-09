set clock_cycle 1
set io_delay 0.2

set clock_port clk

create_clock -name clk -period $clock_cycle [get_ports $clock_port]

set data_inputs [remove_from_collection [all_inputs] [get_ports $clock_port]]
set data_inputs [remove_from_collection $data_inputs [get_ports reset]]

set_input_delay $io_delay -clock $clock_port $data_inputs
set_output_delay $io_delay -clock $clock_port [all_outputs]

set_false_path -from [get_ports reset]
