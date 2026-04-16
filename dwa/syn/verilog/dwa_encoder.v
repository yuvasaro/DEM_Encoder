// DWA DEM Encoder Top Level

module dwa_encoder(clk, reset, bin_in, therm_out);

  parameter k = 3; // default: 9-level encoder (0-8)

  input clk;
  input reset;
  input [k:0] bin_in;
  output [2**k-1:0] therm_out;

  

endmodule
