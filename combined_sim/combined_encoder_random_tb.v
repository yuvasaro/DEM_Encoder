// Combined random-sequence verification for DWA and tree DEM encoders
`timescale 1ns / 1ps

module combined_encoder_random_tb;

  parameter k = 3;
  parameter T = 10;
  parameter NUM_RANDOM_SAMPLES = 1024;

  reg clk;
  reg reset;
  reg [3:0] bin_value;
  reg [2:0] ref_shift;
  reg [8:0] seen_levels;

  wire [7:0] dwa_therm_in;
  wire [3:0] tree_bin_in;
  wire [7:0] dwa_therm_out;
  wire [7:0] tree_therm_out;
  wire [7:0] mapped_tree_out;
  wire [7:0] expected_dwa_out;
  wire [3:0] dwa_ones_count;
  wire [2:0] ref_shift_inc;

  integer sample_idx;
  integer coverage_idx;
  integer seed;
  integer random_level;

  dwa_encoder dwa_encoder_inst(
    .clk(clk),
    .reset(reset),
    .therm_in(dwa_therm_in),
    .therm_out(dwa_therm_out)
  );

  tree_encoder tree_encoder_inst(
    .clk(clk),
    .reset(reset),
    .bin_in(tree_bin_in),
    .therm_out(tree_therm_out)
  );

  function [7:0] bin_to_therm;
    input [k:0] bin;
    integer j;
    begin
      for (j = 0; j < 8; j = j + 1)
        bin_to_therm[j] = (bin > j);
    end
  endfunction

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

  function [7:0] rotate_left;
    input [7:0] value;
    input [2:0] shift;
    begin
      case (shift)
        3'd0: rotate_left = value;
        3'd1: rotate_left = {value[6:0], value[7]};
        3'd2: rotate_left = {value[5:0], value[7:6]};
        3'd3: rotate_left = {value[4:0], value[7:5]};
        3'd4: rotate_left = {value[3:0], value[7:4]};
        3'd5: rotate_left = {value[2:0], value[7:3]};
        3'd6: rotate_left = {value[1:0], value[7:2]};
        default: rotate_left = {value[0], value[7:1]};
      endcase
    end
  endfunction

  assign dwa_therm_in = bin_to_therm(bin_value);
  assign tree_bin_in = bin_to_extra_lsb(bin_value);
  assign dwa_ones_count = count_ones(dwa_therm_in);
  assign ref_shift_inc = dwa_ones_count[k-1:0];
  assign expected_dwa_out = rotate_left(dwa_therm_in, ref_shift);

  // Permutation expected by the tree encoder bit order. DWA output sequence
  // index 1 maps to Verilog bit [0], while tree output sequence index 1 maps
  // to Verilog bit [7] in the checked-in tree RTL.
  // DWA_1=TS_1, DWA_2=TS_5, DWA_3=TS_3, DWA_4=TS_7,
  // DWA_5=TS_2, DWA_6=TS_6, DWA_7=TS_4, DWA_8=TS_8.
  assign mapped_tree_out[0] = tree_therm_out[7];
  assign mapped_tree_out[1] = tree_therm_out[3];
  assign mapped_tree_out[2] = tree_therm_out[5];
  assign mapped_tree_out[3] = tree_therm_out[1];
  assign mapped_tree_out[4] = tree_therm_out[6];
  assign mapped_tree_out[5] = tree_therm_out[2];
  assign mapped_tree_out[6] = tree_therm_out[4];
  assign mapped_tree_out[7] = tree_therm_out[0];

  initial clk = 0;
  always #(T/2) clk = ~clk;

  always @(posedge clk) begin
    if (reset)
      ref_shift <= 0;
    else if (ref_shift_inc != 0)
      ref_shift <= ref_shift + ref_shift_inc;
  end

  task check_outputs;
    begin
      #1;

      if (^dwa_therm_out === 1'bx || ^tree_therm_out === 1'bx) begin
        $display("ERROR: sample=%0d input=%0d contains unknowns dwa=%b tree=%b",
                 sample_idx, bin_value, dwa_therm_out, tree_therm_out);
        $finish;
      end

      if (dwa_therm_out !== expected_dwa_out) begin
        $display("ERROR: sample=%0d input=%0d therm_in=%b shift=%0d expected_dwa=%b actual_dwa=%b",
                 sample_idx, bin_value, dwa_therm_in, ref_shift,
                 expected_dwa_out, dwa_therm_out);
        $finish;
      end

      if (mapped_tree_out !== dwa_therm_out) begin
        $display("ERROR: sample=%0d input=%0d therm_in=%b shift=%0d dwa=%b tree=%b mapped_tree=%b",
                 sample_idx, bin_value, dwa_therm_in, ref_shift,
                 dwa_therm_out, tree_therm_out, mapped_tree_out);
        $finish;
      end
    end
  endtask

  task drive_sample;
    input [3:0] level;
    begin
      @(negedge clk);
      bin_value = level;
      seen_levels[level] = 1'b1;
      check_outputs;
      sample_idx = sample_idx + 1;
    end
  endtask

  initial begin
    $dumpfile("combined_encoder_random_tb.vcd");
    $dumpvars(0, combined_encoder_random_tb);

    reset = 1;
    bin_value = 0;
    ref_shift = 0;
    seen_levels = 0;
    sample_idx = 0;
    seed = 32'h5eed1234;

    repeat (2) @(posedge clk);
    @(negedge clk);
    reset = 0;

    while (sample_idx < NUM_RANDOM_SAMPLES) begin
      random_level = $random(seed);
      random_level = random_level & 32'h7fffffff;
      random_level = random_level % 9;
      drive_sample(random_level[3:0]);
    end

    for (coverage_idx = 0; coverage_idx <= 8; coverage_idx = coverage_idx + 1) begin
      if (!seen_levels[coverage_idx]) begin
        $display("ERROR: random sequence did not include input level %0d", coverage_idx);
        $finish;
      end
    end

    $display("PASS: compared DWA and tree encoders for %0d random samples covering input levels 0 through 8",
             NUM_RANDOM_SAMPLES);
    $finish;
  end

endmodule
