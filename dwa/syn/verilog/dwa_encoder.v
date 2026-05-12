// DWA DEM Encoder Top Level

module dwa_encoder(clk, reset, therm_in, therm_out);

  input clk;
  input reset;
  input [7:0] therm_in;
  output reg [7:0] therm_out;

  wire [1:0] count_l0_0;
  wire [1:0] count_l0_1;
  wire [1:0] count_l0_2;
  wire [1:0] count_l0_3;
  wire [2:0] count_l1_0;
  wire [2:0] count_l1_1;
  wire [3:0] count_l2_0;
  wire [3:0] ones_count;
  wire [2:0] shift_inc;
  reg [2:0] shift;

  // Balanced popcount reduces adder depth and glitching versus a linear sum.
  assign count_l0_0 = therm_in[0] + therm_in[1];
  assign count_l0_1 = therm_in[2] + therm_in[3];
  assign count_l0_2 = therm_in[4] + therm_in[5];
  assign count_l0_3 = therm_in[6] + therm_in[7];
  assign count_l1_0 = count_l0_0 + count_l0_1;
  assign count_l1_1 = count_l0_2 + count_l0_3;
  assign count_l2_0 = count_l1_0 + count_l1_1;
  assign ones_count = count_l2_0;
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
