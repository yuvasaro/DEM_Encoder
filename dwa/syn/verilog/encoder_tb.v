// DEM Encoder Testbench
`timescale 1ns / 1ps

module encoder_tb;

  parameter lvl = 9; // default: 9-level encoder (0-8)
  parameter k = $clog2(lvl - 1); // log2 of #bits in thermometer output
  parameter T = 10; // clock period (ns)

  reg clk;
  reg reset;
  reg [k:0] bin_in;
  wire [2**k-1:0] therm_in;
  wire [2**k-1:0] therm_out;

  dwa_encoder dwa_encoder_inst(
    .clk(clk),
    .reset(reset),
    .therm_in(therm_in),
    .therm_out(therm_out)
  );

  // Convert binary to thermometer code input
  function [2**k-1:0] bin_to_therm;
    input [k:0] bin;

    integer i;
    for (i = 0; i < 2**k; i++) begin
      if (bin > i)
        bin_to_therm[i] = 1'b1;
      else
        bin_to_therm[i] = 1'b0;
    end
  endfunction

  assign therm_in = bin_to_therm(bin_in);

  // Clock is always running
  initial clk = 0;
  always #(T/2) clk = ~clk;

  integer i;

  initial begin
    $dumpfile("encoder_tb.vcd");
    $dumpvars(0, encoder_tb);

    reset = 1;
    bin_in = 0;

    #(T*2) reset = 0; // reset after 2 clock cycles

    // Wait 5 clock cycles
    repeat (5) @(posedge clk);

    for (i = 1; i <= 8; i = i + 1) begin
      bin_in = i;
      repeat (5) @(posedge clk);
    end

    $finish;
  end

endmodule
