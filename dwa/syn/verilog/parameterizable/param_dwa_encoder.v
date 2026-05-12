// DWA DEM Encoder Top Level

module dwa_encoder(clk, reset, therm_in, therm_out);

  parameter k = 3; // default: 9-level encoder (0-8)

  input clk;
  input reset;
  input [2**k-1:0] therm_in;
  output reg [2**k-1:0] therm_out;

  wire [1:0] count_01;
  wire [1:0] count_23;
  wire [1:0] count_45;
  wire [1:0] count_67;
  wire [2:0] count_03;
  wire [2:0] count_47;
  wire [3:0] ones_count;
  wire [2:0] shift_inc;
  reg [2:0] shift;

  // Balanced popcount reduces adder depth and glitching versus a linear sum.
  assign count_01 = therm_in[0] + therm_in[1];
  assign count_23 = therm_in[2] + therm_in[3];
  assign count_45 = therm_in[4] + therm_in[5];
  assign count_67 = therm_in[6] + therm_in[7];
  assign count_03 = count_01 + count_23;
  assign count_47 = count_45 + count_67;
  assign ones_count = count_03 + count_47;
  assign shift_inc = ones_count[2:0];

  always @(*) begin
    case (shift)
      3'd0: therm_out = therm_in;
      3'd1: therm_out = {therm_in[6:0], therm_in[7]};
      3'd2: therm_out = {therm_in[5:0], therm_in[7:6]};
      3'd3: therm_out = {therm_in[4:0], therm_in[7:5]};
      3'd4: therm_out = {therm_in[3:0], therm_in[7:4]};
      3'd5: therm_out = {therm_in[2:0], therm_in[7:3]};
      3'd6: therm_out = {therm_in[1:0], therm_in[7:2]};
      default: therm_out = {therm_in[0], therm_in[7:1]};
    endcase
  end
    
  always @(posedge clk) begin
    if (reset) shift <= 0;
    else begin
      if (shift_inc != 3'd0) shift <= shift + shift_inc;
    end
  end

endmodule
