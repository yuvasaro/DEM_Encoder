editPin -pinWidth 0.1 -pinDepth 0.6 -fixedPin 1 -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Left -layer 3 -spreadType center -spacing 0.8 -pin {clk reset {therm_in[0]} {therm_in[1]} {therm_in[2]} {therm_in[3]} {therm_in[4]} {therm_in[5]} {therm_in[6]} {therm_in[7]}}

editPin -pinWidth 0.1 -pinDepth 0.6 -fixedPin 1 -fixOverlap 1 -unit MICRON -spreadDirection counterclockwise -side Right -layer 3 -spreadType center -spacing 0.8 -pin {{therm_out[0]} {therm_out[1]} {therm_out[2]} {therm_out[3]} {therm_out[4]} {therm_out[5]} {therm_out[6]} {therm_out[7]}}

