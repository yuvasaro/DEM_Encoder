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
  wire [7:0] expected_therm_out;
  reg ref_s3_1_q;
  wire ref_s3_1_odd;
  wire [2:0] ref_s3_1_top;
  wire [2:0] ref_s3_1_bot;
  reg ref_s2_2_q;
  wire ref_s2_2_odd;
  wire [1:0] ref_s2_2_top;
  wire [1:0] ref_s2_2_bot;
  reg ref_s2_1_q;
  wire ref_s2_1_odd;
  wire [1:0] ref_s2_1_top;
  wire [1:0] ref_s2_1_bot;
  reg ref_s1_4_q;
  wire ref_s1_4_odd;
  wire [0:0] ref_s1_4_top;
  wire [0:0] ref_s1_4_bot;
  reg ref_s1_3_q;
  wire ref_s1_3_odd;
  wire [0:0] ref_s1_3_top;
  wire [0:0] ref_s1_3_bot;
  reg ref_s1_2_q;
  wire ref_s1_2_odd;
  wire [0:0] ref_s1_2_top;
  wire [0:0] ref_s1_2_bot;
  reg ref_s1_1_q;
  wire ref_s1_1_odd;
  wire [0:0] ref_s1_1_top;
  wire [0:0] ref_s1_1_bot;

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

  // Behavioral reference model for the generated tree.
  assign ref_s3_1_odd = bin_in[1] ^ bin_in[0];
  assign ref_s3_1_top = {bin_in[3:2], (ref_s3_1_odd ? ref_s3_1_q : bin_in[1])};
  assign ref_s3_1_bot = {bin_in[3:2], (ref_s3_1_odd ? !ref_s3_1_q : bin_in[1])};
  assign ref_s2_2_odd = ref_s3_1_top[1] ^ ref_s3_1_top[0];
  assign ref_s2_2_top = {ref_s3_1_top[2:2], (ref_s2_2_odd ? ref_s2_2_q : ref_s3_1_top[1])};
  assign ref_s2_2_bot = {ref_s3_1_top[2:2], (ref_s2_2_odd ? !ref_s2_2_q : ref_s3_1_top[1])};
  assign ref_s2_1_odd = ref_s3_1_bot[1] ^ ref_s3_1_bot[0];
  assign ref_s2_1_top = {ref_s3_1_bot[2:2], (ref_s2_1_odd ? ref_s2_1_q : ref_s3_1_bot[1])};
  assign ref_s2_1_bot = {ref_s3_1_bot[2:2], (ref_s2_1_odd ? !ref_s2_1_q : ref_s3_1_bot[1])};
  assign ref_s1_4_odd = ref_s2_2_top[1] ^ ref_s2_2_top[0];
  assign ref_s1_4_top = (ref_s1_4_odd ? ref_s1_4_q : ref_s2_2_top[1]);
  assign ref_s1_4_bot = (ref_s1_4_odd ? !ref_s1_4_q : ref_s2_2_top[1]);
  assign ref_s1_3_odd = ref_s2_2_bot[1] ^ ref_s2_2_bot[0];
  assign ref_s1_3_top = (ref_s1_3_odd ? ref_s1_3_q : ref_s2_2_bot[1]);
  assign ref_s1_3_bot = (ref_s1_3_odd ? !ref_s1_3_q : ref_s2_2_bot[1]);
  assign ref_s1_2_odd = ref_s2_1_top[1] ^ ref_s2_1_top[0];
  assign ref_s1_2_top = (ref_s1_2_odd ? ref_s1_2_q : ref_s2_1_top[1]);
  assign ref_s1_2_bot = (ref_s1_2_odd ? !ref_s1_2_q : ref_s2_1_top[1]);
  assign ref_s1_1_odd = ref_s2_1_bot[1] ^ ref_s2_1_bot[0];
  assign ref_s1_1_top = (ref_s1_1_odd ? ref_s1_1_q : ref_s2_1_bot[1]);
  assign ref_s1_1_bot = (ref_s1_1_odd ? !ref_s1_1_q : ref_s2_1_bot[1]);
  assign expected_therm_out[0] = ref_s1_4_top;
  assign expected_therm_out[1] = ref_s1_4_bot;
  assign expected_therm_out[2] = ref_s1_3_top;
  assign expected_therm_out[3] = ref_s1_3_bot;
  assign expected_therm_out[4] = ref_s1_2_top;
  assign expected_therm_out[5] = ref_s1_2_bot;
  assign expected_therm_out[6] = ref_s1_1_top;
  assign expected_therm_out[7] = ref_s1_1_bot;

  initial clk = 0;
  always #(T/2) clk = ~clk;

  integer i;

  always @(posedge clk) begin
    if (reset) begin
      ref_s3_1_q <= 0;
      ref_s2_2_q <= 0;
      ref_s2_1_q <= 0;
      ref_s1_4_q <= 0;
      ref_s1_3_q <= 0;
      ref_s1_2_q <= 0;
      ref_s1_1_q <= 0;
    end else begin
      if (ref_s3_1_odd) ref_s3_1_q <= !ref_s3_1_q;
      if (ref_s2_2_odd) ref_s2_2_q <= !ref_s2_2_q;
      if (ref_s2_1_odd) ref_s2_1_q <= !ref_s2_1_q;
      if (ref_s1_4_odd) ref_s1_4_q <= !ref_s1_4_q;
      if (ref_s1_3_odd) ref_s1_3_q <= !ref_s1_3_q;
      if (ref_s1_2_odd) ref_s1_2_q <= !ref_s1_2_q;
      if (ref_s1_1_odd) ref_s1_1_q <= !ref_s1_1_q;
    end
  end

  always @(negedge clk) begin
    if (!reset && therm_out !== expected_therm_out) begin
      $display("ERROR: input=%0d bin_in=%b expected=%b actual=%b",
               bin_value, bin_in, expected_therm_out, therm_out);
      $finish;
    end
  end

  initial begin
    $dumpfile("encoder_tb.vcd");
    $dumpvars(0, encoder_tb);

    reset = 1;
    bin_value = 0;
    ref_s3_1_q = 0;
    ref_s2_2_q = 0;
    ref_s2_1_q = 0;
    ref_s1_4_q = 0;
    ref_s1_3_q = 0;
    ref_s1_2_q = 0;
    ref_s1_1_q = 0;

    #(T*2) reset = 0;
    repeat (5) @(posedge clk);

    for (i = 0; i <= 8; i = i + 1) begin
      bin_value = i;
      #1;
      if (therm_out !== expected_therm_out) begin
        $display("ERROR: input=%0d bin_in=%b expected=%b actual=%b",
                 i, bin_in, expected_therm_out, therm_out);
        $finish;
      end
      repeat (5) @(posedge clk);
    end

    $display("PASS: tested all %0d tree encoder levels", lvl);
    $finish;
  end

endmodule
