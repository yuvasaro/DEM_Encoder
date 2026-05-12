// DEM Encoder Testbench
`timescale 1ns / 1ps

module encoder_tb;

  parameter lvl = 9;
  parameter k = 3;
  parameter T = 10;

  reg clk;
  reg reset;
  reg [3:0] bin_in;
  wire [7:0] therm_in;
  wire [7:0] therm_out;
  wire [7:0] expected_therm_out;
  wire [3:0] therm_in_ones;
  wire [2:0] ref_shift_inc;
  reg [2:0] ref_shift;

  dwa_encoder dwa_encoder_inst(
    .clk(clk),
    .reset(reset),
    .therm_in(therm_in),
    .therm_out(therm_out)
  );

  function [7:0] bin_to_therm;
    input [k:0] bin;
    integer j;
    begin
      for (j = 0; j < 8; j = j + 1) begin
        if (bin > j)
          bin_to_therm[j] = 1'b1;
        else
          bin_to_therm[j] = 1'b0;
      end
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

  assign therm_in = bin_to_therm(bin_in);
  assign therm_in_ones = count_ones(therm_in);
  assign ref_shift_inc = therm_in_ones[k-1:0];
  assign expected_therm_out = rotate_left(therm_in, ref_shift);

  initial clk = 0;
  always #(T/2) clk = ~clk;

  integer i;

  always @(posedge clk) begin
    if (reset)
      ref_shift <= 0;
    else if (ref_shift_inc != 0)
      ref_shift <= ref_shift + ref_shift_inc;
  end

  always @(negedge clk) begin
    if (!reset && therm_out !== expected_therm_out) begin
      $display("ERROR: input=%0d therm_in=%b shift=%0d expected=%b actual=%b",
               bin_in, therm_in, ref_shift, expected_therm_out, therm_out);
      $finish;
    end
  end

  initial begin
    $dumpfile("encoder_tb.vcd");
    $dumpvars(0, encoder_tb);

    reset = 1;
    bin_in = 0;
    ref_shift = 0;

    #(T*2) reset = 0;
    repeat (5) @(posedge clk);

    for (i = 0; i <= 8; i = i + 1) begin
      bin_in = i;
      #1;
      if (therm_out !== expected_therm_out) begin
        $display("ERROR: input=%0d therm_in=%b shift=%0d expected=%b actual=%b",
                 i, therm_in, ref_shift, expected_therm_out, therm_out);
        $finish;
      end
      repeat (5) @(posedge clk);
    end

    $display("PASS: tested all %0d DWA encoder levels", lvl);
    $finish;
  end

endmodule
