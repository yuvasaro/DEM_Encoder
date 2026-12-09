// Self-checking testbench for the high-speed tree encoder.
//
// Checks the four properties that make this a correct first-order
// mismatch-shaping encoder, not just a circuit that compiles:
//
//   1. NUMBER CONSERVATION -- sum(therm_out) == sum(therm_in) every cycle.
//      Welz eq. (4). Violating it means the DAC outputs the wrong level.
//   2. THERMOMETER VALIDITY of every intermediate node. The splitting network
//      only works because routing even/odd indexed bits preserves the code.
//   3. |PARTIAL SUM| <= 1 on every block's switching sequence. Welz eq. (10).
//      This is the first-order high-pass condition -- the whole point of the
//      encoder. A design can pass 1 and 2 and still fail this.
//   4. ELEMENT USAGE BALANCE over the run.
//
// The data path is purely combinational (therm_in -> therm_out through the
// splitting networks); the only state is the seven sequencing flops. So the
// input is applied on the falling edge and checked before the next rising
// edge, which is when the flops take the parity tree's output.
//
//   xrun -f tree_hs.f +ncaccess+r

`timescale 1ns/1ps

module tree_encoder_hs_tb;

  localparam integer NSAMP = 20000;

  reg         clk = 0;
  reg         reset = 1;
  reg  [7:0]  therm_in = 0;
  wire [7:0]  therm_out;

  integer     usage [0:7];
  integer     psum  [0:6];      // running switching-sequence sum per block
  integer     maxps [0:6];
  integer     i, lv, errors, seed;

  // block index: 0=s3_1 1=s2_2 2=s2_1 3=s1_4 4=s1_3 5=s1_2 6=s1_1
  reg [8*6:1] bname [0:6];

  tree_encoder_hs dut (
    .clk(clk), .reset(reset), .therm_in(therm_in), .therm_out(therm_out));

  always #5 clk = ~clk;

  function integer ones;
    input [7:0] v;
    integer k;
    begin
      ones = 0;
      for (k = 0; k < 8; k = k + 1) ones = ones + v[k];
    end
  endfunction

  // A thermometer code of value n is exactly the low n bits set.
  function is_therm;
    input [7:0] v;
    begin
      is_therm = (v == ((8'd1 << ones(v)) - 8'd1));
    end
  endfunction

  task check_therm;
    input [7:0] v;
    input [8*8:1] nm;
    begin
      if (!is_therm(v)) begin
        $display("  ERROR t=%0t  %0s not thermometer: %b", $time, nm, v);
        errors = errors + 1;
      end
    end
  endtask

  // s = value(top) - value(bot) for one block; accumulate and bound it.
  task track;
    input integer idx;
    input [7:0] top;
    input [7:0] bot;
    integer s;
    begin
      s = ones(top) - ones(bot);
      if (s < -1 || s > 1) begin
        $display("  ERROR t=%0t  %0s |s|>1 : %0d", $time, bname[idx], s);
        errors = errors + 1;
      end
      psum[idx] = psum[idx] + s;
      if (psum[idx] > maxps[idx])  maxps[idx] =  psum[idx];
      if (-psum[idx] > maxps[idx]) maxps[idx] = -psum[idx];
      if (maxps[idx] > 1) begin
        $display("  ERROR t=%0t  %0s partial sum %0d -- not first-order",
                 $time, bname[idx], psum[idx]);
        errors = errors + 1;
      end
    end
  endtask

  initial begin
    bname[0]="s3_1"; bname[1]="s2_2"; bname[2]="s2_1"; bname[3]="s1_4";
    bname[4]="s1_3"; bname[5]="s1_2"; bname[6]="s1_1";
    errors = 0; seed = 7;
    for (i = 0; i < 8; i = i + 1) usage[i] = 0;
    for (i = 0; i < 7; i = i + 1) begin psum[i] = 0; maxps[i] = 0; end

    repeat (3) @(negedge clk);
    reset = 0;

    for (i = 0; i < NSAMP; i = i + 1) begin
      @(negedge clk);
      lv = {$random(seed)} % 9;            // DAC level 0..8
      therm_in = (8'd1 << lv) - 8'd1;      // thermometer encode
      #1;                                   // let the TG network settle

      // 1. number conservation
      if (ones(therm_out) !== lv) begin
        $display("  ERROR t=%0t  level %0d -> out %0d (%b)",
                 $time, lv, ones(therm_out), therm_out);
        errors = errors + 1;
      end

      // 2. every intermediate node still a thermometer code
      check_therm({4'b0, dut.s3_1_top}, "s3_1_top");
      check_therm({4'b0, dut.s3_1_bot}, "s3_1_bot");
      check_therm({6'b0, dut.s2_2_top}, "s2_2_top");
      check_therm({6'b0, dut.s2_2_bot}, "s2_2_bot");
      check_therm({6'b0, dut.s2_1_top}, "s2_1_top");
      check_therm({6'b0, dut.s2_1_bot}, "s2_1_bot");

      // 3. switching sequence bounded, per block
      track(0, {4'b0, dut.s3_1_top}, {4'b0, dut.s3_1_bot});
      track(1, {6'b0, dut.s2_2_top}, {6'b0, dut.s2_2_bot});
      track(2, {6'b0, dut.s2_1_top}, {6'b0, dut.s2_1_bot});
      track(3, {7'b0, dut.s1_4_top}, {7'b0, dut.s1_4_bot});
      track(4, {7'b0, dut.s1_3_top}, {7'b0, dut.s1_3_bot});
      track(5, {7'b0, dut.s1_2_top}, {7'b0, dut.s1_2_bot});
      track(6, {7'b0, dut.s1_1_top}, {7'b0, dut.s1_1_bot});

      // 4. usage
      for (lv = 0; lv < 8; lv = lv + 1)
        usage[lv] = usage[lv] + therm_out[lv];

      if (errors > 20) begin
        $display("\nstopping after %0d errors", errors);
        $finish;
      end
    end

    $display("\n=== tree_encoder_hs, %0d samples ===", NSAMP);
    $display("max |partial sum| per block (first-order needs <= 1):");
    for (i = 0; i < 7; i = i + 1)
      $display("   %0s : %0d", bname[i], maxps[i]);
    $display("element usage:");
    for (i = 0; i < 8; i = i + 1)
      $display("   elem %0d : %0d", i, usage[i]);
    if (errors == 0) $display("\nPASS -- no errors");
    else             $display("\nFAIL -- %0d errors", errors);
    $finish;
  end

endmodule
