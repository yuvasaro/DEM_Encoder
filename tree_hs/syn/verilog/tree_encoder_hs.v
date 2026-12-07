// High-speed tree DEM encoder, 8 elements, 3 layers.
//
// Welz et al., TCAS-II Nov 2001, Figs. 12 and 13. Thermometer in, thermometer
// out. The equivalent medium-speed design is tree/syn/verilog/tree_encoder.v,
// which takes a 4-bit extra-LSB code instead.
//
// THREE THINGS MOVED, relative to the medium-speed version:
//
//  1. Input encoding is thermometer, so no binary-to-thermometer conversion is
//     needed ahead of it -- a flash ADC's output drives this directly.
//  2. Parity left the switching block. It is now an XOR tree over the encoder
//     OUTPUTS: parity(x) = parity(x_top) ^ parity(x_bot), applied recursively,
//     with layer-1 outputs being single bits so their parity is the bit
//     itself. N_elements-1 = 7 XOR gates.
//  3. The critical path is therefore 3 preset transmission gates and nothing
//     else. The parity tree hangs off the outputs and the sequencing logic
//     settles before the next sample, so neither is in the input-to-output
//     path.
//
// Block naming follows tree_encoder.v: layer 3 is the root.

module tree_encoder_hs (
  input  wire        clk,
  input  wire        reset,
  input  wire [7:0]  therm_in,
  output wire [7:0]  therm_out
);

  // ---- layer outputs -------------------------------------------------
  wire [3:0] s3_1_top, s3_1_bot;
  wire [1:0] s2_2_top, s2_2_bot, s2_1_top, s2_1_bot;
  wire       s1_4_top, s1_4_bot, s1_3_top, s1_3_bot;
  wire       s1_2_top, s1_2_bot, s1_1_top, s1_1_bot;

  // ---- per-block select, from that block's sequencing logic ----------
  wire q3_1, q2_2, q2_1, q1_4, q1_3, q1_2, q1_1;
  wire qb3_1, qb2_2, qb2_1, qb1_4, qb1_3, qb1_2, qb1_1;  // to the PFET gates

  // ---- parity of each block's INPUT, from the output-side XOR tree ---
  wire p3_1, p2_2, p2_1, p1_4, p1_3, p1_2, p1_1;

  // ====================================================================
  // Splitting networks. This is the whole data path: 24 selectors.
  // ====================================================================
  switching_block_hs #(.N(8)) s3_1 (
    .x_in(therm_in), .sel(q3_1), .x_out_top(s3_1_top), .x_out_bot(s3_1_bot));

  switching_block_hs #(.N(4)) s2_2 (
    .x_in(s3_1_top), .sel(q2_2), .x_out_top(s2_2_top), .x_out_bot(s2_2_bot));
  switching_block_hs #(.N(4)) s2_1 (
    .x_in(s3_1_bot), .sel(q2_1), .x_out_top(s2_1_top), .x_out_bot(s2_1_bot));

  switching_block_hs #(.N(2)) s1_4 (
    .x_in(s2_2_top), .sel(q1_4), .x_out_top(s1_4_top), .x_out_bot(s1_4_bot));
  switching_block_hs #(.N(2)) s1_3 (
    .x_in(s2_2_bot), .sel(q1_3), .x_out_top(s1_3_top), .x_out_bot(s1_3_bot));
  switching_block_hs #(.N(2)) s1_2 (
    .x_in(s2_1_top), .sel(q1_2), .x_out_top(s1_2_top), .x_out_bot(s1_2_bot));
  switching_block_hs #(.N(2)) s1_1 (
    .x_in(s2_1_bot), .sel(q1_1), .x_out_top(s1_1_top), .x_out_bot(s1_1_bot));

  // ====================================================================
  // Parity XOR tree (Fig. 13). Bottom-up: a block's input parity is the XOR
  // of its two children's input parities, and a layer-1 block's input parity
  // is the XOR of its own two output bits.
  //
  // Off the critical path by construction -- it reads the outputs.
  // ====================================================================
  assign p1_1 = s1_1_top ^ s1_1_bot;
  assign p1_2 = s1_2_top ^ s1_2_bot;
  assign p1_3 = s1_3_top ^ s1_3_bot;
  assign p1_4 = s1_4_top ^ s1_4_bot;

  assign p2_1 = p1_1 ^ p1_2;          // children of s2_1 are s1_2 and s1_1
  assign p2_2 = p1_3 ^ p1_4;          // children of s2_2 are s1_4 and s1_3

  assign p3_1 = p2_1 ^ p2_2;

  // ====================================================================
  // Sequencing logic, unchanged from the medium-speed design -- it is the
  // same first-order low-pass element. Only its parity source changed.
  // ====================================================================
  sequencing_logic sl3_1 (.clk(clk), .reset(reset), .odd(p3_1), .q(q3_1), .q_b(qb3_1));
  sequencing_logic sl2_2 (.clk(clk), .reset(reset), .odd(p2_2), .q(q2_2), .q_b(qb2_2));
  sequencing_logic sl2_1 (.clk(clk), .reset(reset), .odd(p2_1), .q(q2_1), .q_b(qb2_1));
  sequencing_logic sl1_4 (.clk(clk), .reset(reset), .odd(p1_4), .q(q1_4), .q_b(qb1_4));
  sequencing_logic sl1_3 (.clk(clk), .reset(reset), .odd(p1_3), .q(q1_3), .q_b(qb1_3));
  sequencing_logic sl1_2 (.clk(clk), .reset(reset), .odd(p1_2), .q(q1_2), .q_b(qb1_2));
  sequencing_logic sl1_1 (.clk(clk), .reset(reset), .odd(p1_1), .q(q1_1), .q_b(qb1_1));

  // ---- leaf mapping, same convention as tree_encoder.v ---------------
  assign therm_out[0] = s1_1_bot;
  assign therm_out[1] = s1_1_top;
  assign therm_out[2] = s1_2_bot;
  assign therm_out[3] = s1_2_top;
  assign therm_out[4] = s1_3_bot;
  assign therm_out[5] = s1_3_top;
  assign therm_out[6] = s1_4_bot;
  assign therm_out[7] = s1_4_top;

endmodule
