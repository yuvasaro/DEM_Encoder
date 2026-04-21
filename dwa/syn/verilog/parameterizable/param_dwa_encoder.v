// DWA DEM Encoder Top Level

module dwa_encoder(clk, reset, therm_in, therm_out);

  parameter k = 3; // default: 9-level encoder (0-8)

  input clk;
  input reset;
  input [2**k-1:0] therm_in;
  output [2**k-1:0] therm_out;

  wire [3:0] ones_count;
  reg [2:0] shift;

  // Decimal value of input
  // Note: I did not find a way to parameterize ones_count (for any value of k)
  assign ones_count = therm_in[0] + therm_in[1] 
                    + therm_in[2] + therm_in[3]
                    + therm_in[4] + therm_in[5]
                    + therm_in[6] + therm_in[7];

  assign therm_out = (therm_in << shift) | (therm_in >> 2**k-shift);
    
  always @(posedge clk) begin
    if (reset) shift <= 0;
    else begin
      shift <= shift + ones_count;
    end
  end

endmodule
