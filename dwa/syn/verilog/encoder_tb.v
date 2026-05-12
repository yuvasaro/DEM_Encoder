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

  assign therm_in = bin_to_therm(bin_in);

  initial clk = 0;
  always #(T/2) clk = ~clk;

  integer i;

  initial begin
    $dumpfile("encoder_tb.vcd");
    $dumpvars(0, encoder_tb);

    reset = 1;
    bin_in = 0;

    #(T*2) reset = 0;
    repeat (5) @(posedge clk);

    for (i = 0; i <= 8; i = i + 1) begin
      bin_in = i;
      #1;
      if (count_ones(therm_out) !== i) begin
        $display("ERROR: input=%0d therm_in=%b therm_out=%b ones=%0d", i, therm_in, therm_out, count_ones(therm_out));
        $finish;
      end
      repeat (5) @(posedge clk);
    end

    $display("PASS: tested all %0d DWA encoder levels", lvl);
    $finish;
  end

endmodule
