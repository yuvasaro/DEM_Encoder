// 8-bit barrel rotator built from preset transmission-gate selectors.
//
// out[i] = in[(i - shift) mod 8]
//
// Three stages rotating by 1, 2 and 4, so the data path crosses exactly THREE
// transmission gates -- versus an 8:1 static CMOS mux tree, which is three
// restoring stages of ~30 ps each. Measured at depth 3 and 4 fF:
//
//   3x TMUX2       42.3 / 39.7 ps   3.02 fJ/edge
//   3x MUXI2_V2_2  48.9 / 46.9 ps   4.96 fJ/edge   (library TG mux)
//   3x MUX2_2      77.9 / 70.2 ps   5.00 fJ/edge   (library static mux)
//
// shift[] comes straight off the pointer register, so every select is stable
// long before therm_in moves. sn[] is that register's QN -- do not synthesize
// an inverter for it.
//
// 24 tmux2 instances = 48 transistors, the same count as the high-speed tree.

module rotator_hs (
  input  wire [7:0] data_in,
  input  wire [2:0] shift,       // from the pointer register's Q
  input  wire [2:0] shift_n,     // that register's QN; unused by the RTL, present
                                 // so the port list matches the schematic
  output wire [7:0] data_out
);

  /* verilator lint_off UNUSED */
  wire [2:0] unused_shift_n = shift_n;
  /* verilator lint_on UNUSED */

  wire [7:0] s0;   // after rotate-by-1
  wire [7:0] s1;   // after rotate-by-2

  genvar i;
  generate
    // Stage 0: rotate by 1 when shift[0].
    for (i = 0; i < 8; i = i + 1) begin : stage0
      tmux2 u (.a(data_in[(i + 7) % 8]), .b(data_in[i]), .s(shift[0]), .q(s0[i]));
    end
    // Stage 1: rotate by 2 when shift[1].
    for (i = 0; i < 8; i = i + 1) begin : stage1
      tmux2 u (.a(s0[(i + 6) % 8]),      .b(s0[i]),      .s(shift[1]), .q(s1[i]));
    end
    // Stage 2: rotate by 4 when shift[2].
    for (i = 0; i < 8; i = i + 1) begin : stage2
      tmux2 u (.a(s1[(i + 4) % 8]),      .b(s1[i]),      .s(shift[2]), .q(data_out[i]));
    end
  endgenerate

endmodule
