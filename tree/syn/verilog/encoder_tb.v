// DEM Encoder Testbench
`timescale 1ns / 1ps

module encoder_tb;

  parameter lvl = 9;
  parameter k = 3;
  parameter T = 10;

  reg clk;
  reg reset;
  reg [3:0] bin_value;
  wire [3:0] bin_in;
  wire [7:0] therm_out;
  wire [7:0] expected_leaf_ordered_out;
  wire [3:0] therm_out_count;

  tree_encoder tree_encoder_inst(
    .clk(clk),
    .reset(reset),
    .bin_in(bin_in),
    .therm_out(therm_out)
  );

  function [k:0] bin_to_extra_lsb;
    input [k:0] bin;
    begin
      if (bin[k])
        bin_to_extra_lsb = {{k{1'b1}}, 1'b1};
      else
        bin_to_extra_lsb = {bin[k-1:0], 1'b0};
    end
  endfunction

  function [3:0] count_ones;
    input [7:0] value;
    integer j;
    begin
      count_ones = 0;
      for (j = 0; j < 8; j = j + 1)
        count_ones = count_ones + value[j];
    end
  endfunction

  assign bin_in = bin_to_extra_lsb(bin_value);
  assign therm_out_count = count_ones(therm_out);

  // Check that therm_out is laid out from lowest to highest leaf block.
  assign expected_leaf_ordered_out[0] = tree_encoder_inst.s1_1_bot;
  assign expected_leaf_ordered_out[1] = tree_encoder_inst.s1_1_top;
  assign expected_leaf_ordered_out[2] = tree_encoder_inst.s1_2_bot;
  assign expected_leaf_ordered_out[3] = tree_encoder_inst.s1_2_top;
  assign expected_leaf_ordered_out[4] = tree_encoder_inst.s1_3_bot;
  assign expected_leaf_ordered_out[5] = tree_encoder_inst.s1_3_top;
  assign expected_leaf_ordered_out[6] = tree_encoder_inst.s1_4_bot;
  assign expected_leaf_ordered_out[7] = tree_encoder_inst.s1_4_top;

  initial clk = 0;
  always #(T/2) clk = ~clk;

  integer i;
  integer pattern;

  task initialize_dut_state;
    input integer state;
    begin
      tree_encoder_inst.s3_1.sequencing_logic_inst.seq_q = state[0];
      tree_encoder_inst.s2_2.sequencing_logic_inst.seq_q = state[1];
      tree_encoder_inst.s2_1.sequencing_logic_inst.seq_q = state[2];
      tree_encoder_inst.s1_4.sequencing_logic_inst.seq_q = state[3];
      tree_encoder_inst.s1_3.sequencing_logic_inst.seq_q = state[4];
      tree_encoder_inst.s1_2.sequencing_logic_inst.seq_q = state[5];
      tree_encoder_inst.s1_1.sequencing_logic_inst.seq_q = state[6];
    end
  endtask

  always @(negedge clk) begin
    if (!reset && ^therm_out === 1'bx) begin
      $display("ERROR: input=%0d bin_in=%b actual=%b contains unknown bits",
               bin_value, bin_in, therm_out);
      $finish;
    end
    if (!reset && therm_out_count !== bin_value) begin
      $display("ERROR: input=%0d bin_in=%b expected_ones=%0d actual_ones=%0d actual=%b",
               bin_value, bin_in, bin_value, therm_out_count, therm_out);
      $finish;
    end
    if (!reset && therm_out !== expected_leaf_ordered_out) begin
      $display("ERROR: input=%0d bin_in=%b expected_leaf_ordered=%b actual=%b",
               bin_value, bin_in, expected_leaf_ordered_out, therm_out);
      $finish;
    end
  end

  initial begin
    $dumpfile("encoder_tb.vcd");
    $dumpvars(0, encoder_tb);

    reset = 1;
    bin_value = 0;

    repeat (2) @(posedge clk);
    reset = 0;
    repeat (2) @(posedge clk);

    for (pattern = 0; pattern < 8; pattern = pattern + 1) begin
      initialize_dut_state(pattern * 17);
      repeat (2) @(posedge clk);

      for (i = 0; i <= 8; i = i + 1) begin
        bin_value = i;
        #1;
        if (^therm_out === 1'bx) begin
          $display("ERROR: pattern=%0d input=%0d bin_in=%b actual=%b contains unknown bits",
                   pattern, i, bin_in, therm_out);
          $finish;
        end
        if (therm_out_count !== i) begin
          $display("ERROR: pattern=%0d input=%0d bin_in=%b expected_ones=%0d actual_ones=%0d actual=%b",
                   pattern, i, bin_in, i, therm_out_count, therm_out);
          $finish;
        end
        if (therm_out !== expected_leaf_ordered_out) begin
          $display("ERROR: pattern=%0d input=%0d bin_in=%b expected_leaf_ordered=%b actual=%b",
                   pattern, i, bin_in, expected_leaf_ordered_out, therm_out);
          $finish;
        end
        repeat (5) @(posedge clk);
      end
    end

    $display("PASS: tested output popcount for all %0d tree encoder levels", lvl);
    $finish;
  end

endmodule
