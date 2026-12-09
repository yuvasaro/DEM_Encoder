// Behavioural model of the hand-drawn transmission-gate selector in tg/cells/TMUX2.
//
// The cell is four transistors: two complementary pass gates sharing an output
// node. It has NO select inverter and NO output buffer, because both the Welz
// and the Lee high-speed designs preset the select from a register BEFORE the
// data edge arrives -- by the time data moves, one leg is already an open
// switch. The complementary select SN therefore comes from the driving flop's
// QN output, not from an inverter inside the cell.
//
// Port convention matches the schematic and tg/spectre/tmux2_tb.scs:
//   .subckt TMUX2 A B Q S SN VDD VNW_N VPW_P VSS
//   S high closes the A leg; SN high closes the B leg.
//
// Measured (tt_pre, 0.8 V, 4 fF load, tg/spectre/measure_tg.py):
//   tpLH 11.98 ps, tpHL 12.12 ps, ~2.3 ps/fF, ~2.9 ps intrinsic.
//
// This module exists so the RTL instance count IS the schematic instance
// count: rotator_hs instantiates it at 3 sites inside 8-iteration generate
// loops, so 24 of these cells get placed.

module tmux2 (
  input  wire a,
  input  wire b,
  input  wire s,     // s=1 -> q=a
  output wire q
);

  assign q = s ? a : b;

endmodule
