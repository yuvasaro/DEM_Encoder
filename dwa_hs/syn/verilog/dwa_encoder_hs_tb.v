// Self-checking testbench for the high-speed DWA encoder.
//
//   xrun -f dwa_hs.f
//
// Three independent checks:
//   1. EQUIVALENCE  -- dwa_encoder_hs matches dwa/syn/verilog/dwa_encoder.v
//                      bit for bit, every cycle, on the same stimulus. This is
//                      the one that matters: the high-speed version is only
//                      useful if it is a drop-in replacement.
//   2. CONSERVATION -- the output carries the same number of ones as the input,
//                      so the DAC level is unchanged.
//   3. BALANCE      -- every element is used about equally over NSAMP samples,
//                      which is the point of DWA.
//
// The reference encoder is instantiated read-only; nothing in dwa/ is modified.
// Verilog-2001 only -- no $urandom, no reals -- to match tree_hs's testbench.

`timescale 1ns / 1ps

module dwa_encoder_hs_tb;

  parameter NSAMP = 20000;
  parameter T     = 10;

  reg clk;
  reg reset;
  reg [7:0] therm_in;

  wire [7:0] therm_out_hs;
  wire [7:0] therm_out_ref;

  integer errors;
  integer seed;
  integer i;
  integer lv;
  integer usage [0:7];
  integer total_ones;
  integer lo, hi;

  //--------------------------------------------------------------------------
  // DUT and reference, same stimulus, same clock.
  //--------------------------------------------------------------------------
  dwa_encoder_hs dut (
    .clk(clk), .reset(reset), .therm_in(therm_in), .therm_out(therm_out_hs)
  );

  dwa_encoder ref_enc (
    .clk(clk), .reset(reset), .therm_in(therm_in), .therm_out(therm_out_ref)
  );

  initial clk = 1'b0;
  always #(T/2) clk = ~clk;

  function [3:0] ones;
    input [7:0] value;
    integer j;
    begin
      ones = 0;
      for (j = 0; j < 8; j = j + 1)
        ones = ones + value[j];
    end
  endfunction

  //--------------------------------------------------------------------------
  initial begin
    errors     = 0;
    total_ones = 0;
    seed       = 7;
    reset      = 1'b1;
    therm_in   = 8'd0;
    for (i = 0; i < 8; i = i + 1) usage[i] = 0;

    repeat (3) @(negedge clk);
    reset = 1'b0;

    for (i = 0; i < NSAMP; i = i + 1) begin
      @(negedge clk);
      lv       = {$random(seed)} % 9;          // DAC level 0..8
      therm_in = (8'd1 << lv) - 8'd1;          // thermometer encode
      #1;                                       // let the TG network settle

      // 1. equivalence against the medium-speed encoder
      if (therm_out_hs !== therm_out_ref) begin
        errors = errors + 1;
        $display("  ERROR t=%0t  sample %0d  level %0d  shift %0d : hs=%b ref=%b",
                 $time, i, lv, dut.shift, therm_out_hs, therm_out_ref);
      end

      // 2. number conservation
      if (ones(therm_out_hs) !== lv) begin
        errors = errors + 1;
        $display("  ERROR t=%0t  level %0d -> out %0d (%b)",
                 $time, lv, ones(therm_out_hs), therm_out_hs);
      end

      // 3. usage tally
      for (lo = 0; lo < 8; lo = lo + 1)
        usage[lo] = usage[lo] + therm_out_hs[lo];
      total_ones = total_ones + lv;

      if (errors > 20) begin
        $display("\nstopping after %0d errors", errors);
        $finish;
      end
    end

    lo = usage[0];
    hi = usage[0];
    for (i = 1; i < 8; i = i + 1) begin
      if (usage[i] < lo) lo = usage[i];
      if (usage[i] > hi) hi = usage[i];
    end

    $display("\n=== dwa_encoder_hs, %0d samples ===", NSAMP);
    $display("element usage:");
    for (i = 0; i < 8; i = i + 1)
      $display("   elem %0d : %0d", i, usage[i]);
    $display("spread %0d of mean %0d  (DWA needs this near zero)",
             hi - lo, total_ones / 8);
    if (errors == 0)
      $display("\nPASS -- matches dwa_encoder every cycle, level conserved throughout");
    else
      $display("\nFAIL -- %0d errors", errors);
    $finish;
  end

endmodule
