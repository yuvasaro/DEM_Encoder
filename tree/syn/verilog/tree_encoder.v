// Tree DEM Encoder Top Level

module tree_encoder(clk, reset, bin_in, therm_out);

  input clk;
  input reset;
  // Extra-LSB encoded input: c = a0 + a1 + 2*a2 + 4*a3.
  input [3:0] bin_in;
  output [7:0] therm_out;

  // Layer 3 outputs (3 bits each)
  wire [2:0] s3_1_top, s3_1_bot;

  // Layer 2 outputs (2 bits each)
  wire [1:0] s2_2_top, s2_2_bot;
  wire [1:0] s2_1_top, s2_1_bot;

  // Layer 1 outputs (1 bits each)
  wire [0:0] s1_4_top, s1_4_bot;
  wire [0:0] s1_3_top, s1_3_bot;
  wire [0:0] s1_2_top, s1_2_bot;
  wire [0:0] s1_1_top, s1_1_bot;

  // Layer 3
  switching_block #(.k(3)) s3_1(
    .clk(clk),
    .reset(reset),
    .x_in(bin_in),
    .x_out_top(s3_1_top),
    .x_out_bot(s3_1_bot)
  );

  // Layer 2
  switching_block #(.k(2)) s2_2(
    .clk(clk),
    .reset(reset),
    .x_in(s3_1_top),
    .x_out_top(s2_2_top),
    .x_out_bot(s2_2_bot)
  );

  switching_block #(.k(2)) s2_1(
    .clk(clk),
    .reset(reset),
    .x_in(s3_1_bot),
    .x_out_top(s2_1_top),
    .x_out_bot(s2_1_bot)
  );

  // Layer 1
  switching_block #(.k(1)) s1_4(
    .clk(clk),
    .reset(reset),
    .x_in(s2_2_top),
    .x_out_top(s1_4_top),
    .x_out_bot(s1_4_bot)
  );

  switching_block #(.k(1)) s1_3(
    .clk(clk),
    .reset(reset),
    .x_in(s2_2_bot),
    .x_out_top(s1_3_top),
    .x_out_bot(s1_3_bot)
  );

  switching_block #(.k(1)) s1_2(
    .clk(clk),
    .reset(reset),
    .x_in(s2_1_top),
    .x_out_top(s1_2_top),
    .x_out_bot(s1_2_bot)
  );

  switching_block #(.k(1)) s1_1(
    .clk(clk),
    .reset(reset),
    .x_in(s2_1_bot),
    .x_out_top(s1_1_top),
    .x_out_bot(s1_1_bot)
  );

  // Assign therm_out from lowest to highest leaf switching block.
  assign therm_out[0] = s1_1_bot;
  assign therm_out[1] = s1_1_top;
  assign therm_out[2] = s1_2_bot;
  assign therm_out[3] = s1_2_top;
  assign therm_out[4] = s1_3_bot;
  assign therm_out[5] = s1_3_top;
  assign therm_out[6] = s1_4_bot;
  assign therm_out[7] = s1_4_top;

endmodule
