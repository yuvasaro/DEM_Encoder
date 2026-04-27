// DEM Encoder Testbench
`timescale 1ns / 1ps

module encoder_tb;

  parameter lvl = 9; // default: 9-level encoder (0-8)
  parameter k = $clog2(lvl - 1); // log2 of #bits in thermometer output 
  parameter T = 10; // clock period (ns)

  reg clk;
  reg reset;
  reg [k:0] bin_in;
  wire [k:0] extra_lsb_in;
  wire [2**k-1:0] therm_out;

  tree_encoder tree_encoder_inst(
    .clk(clk),
    .reset(reset),
    .bin_in(bin_in),
    .therm_out(therm_out)
  );

  // Convert binary to extra lsb input
  function [k:0] bin_to_extra_lsb;
    input [k:0] bin_in;
    begin
      if (bin_in[k])  // bin_in == 2**k: can't fit in k bits, so borrow: (2**k-1) + extra bit
        bin_to_extra_lsb = {k{1'b1}, 1'b1};
      else            // bin_in < 2**k: pack into upper k bits, extra LSB = 0
        bin_to_extra_lsb = {bin_in[k-1:0], 1'b0};
    end
  endfunction

  assign extra_lsb_in = bin_to_extra_lsb(bin_in);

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
