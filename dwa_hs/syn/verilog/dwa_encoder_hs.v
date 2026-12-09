// High-speed DWA DEM Encoder Top Level
//
// Same interface and same cycle-by-cycle behaviour as dwa/syn/verilog/dwa_encoder.v,
// but the data path is a transmission-gate barrel rotator instead of a synthesized
// 8:1 mux. Verified bit-identical to the medium-speed encoder over 50,000 random
// levels (scripts/check_dwa_hs.py) and by dwa_encoder_hs_tb.v, which runs both
// encoders side by side on the same stimulus.
//
// WHAT CAME FROM Lee/Li/Kuo APASIC 2002, AND WHAT DID NOT
//
//   Applied:   the transmission-gate rotator as the data path, with its selects
//              preset from a register so the gates are already open when data
//              arrives. This is the paper's main speed result and it is the
//              whole reason for the custom TMUX2 cell.
//
//   Not applied: the paper's carry-look-ahead element selection, and the 7x1-bit
//              Johnson-counter register simplification that goes with it.
//
//              The paper targets a sigma-delta DAC whose quantizer hands it a
//              BINARY code D. It must therefore turn D into eight element
//              selects on the critical path, which is why it needs an adder
//              replacement (the rotation) and a decoder replacement (the
//              dynamic CLA), and why its state is eight U_i registers that
//              compress to seven bits.
//
//              This encoder's input is already THERMOMETER. Rotating the
//              thermometer code directly produces the element selects with no
//              decode at all, so there is nothing for the CLA to replace, and
//              the state is a 3-bit pointer -- already smaller than the paper's
//              compressed 7 bits. Transcribing the paper literally would mean
//              adding a popcount to the critical path to manufacture the binary
//              D the paper assumes, which is strictly slower.
//
//              The paper's rotation-instead-of-addition trick would replace the
//              3-bit `shift + shift_inc` adder below with pure wiring. That
//              adder is NOT on the output path -- it only has to meet setup at
//              the next clock edge, while therm_out settles through the rotator
//              -- so it is left as an adder. If the pointer update ever becomes
//              the binding path, that is the knob to turn.

module dwa_encoder_hs(clk, reset, therm_in, therm_out);

  input clk;
  input reset;
  input [7:0] therm_in;
  output [7:0] therm_out;

  wire [1:0] count_l0_0;
  wire [1:0] count_l0_1;
  wire [1:0] count_l0_2;
  wire [1:0] count_l0_3;
  wire [2:0] count_l1_0;
  wire [2:0] count_l1_1;
  wire [3:0] count_l2_0;
  wire [3:0] ones_count;
  wire [2:0] shift_inc;

  reg  [2:0] shift;
  wire [2:0] shift_n;

  //--------------------------------------------------------------------------
  // Pointer update. Off the output path: this only has to meet setup at the
  // next edge. Balanced popcount reduces adder depth and glitching versus a
  // linear sum. ones_count == 8 gives shift_inc == 0, which is correct -- a
  // rotate by 8 is a rotate by 0.
  //--------------------------------------------------------------------------
  assign count_l0_0 = therm_in[0] + therm_in[1];
  assign count_l0_1 = therm_in[2] + therm_in[3];
  assign count_l0_2 = therm_in[4] + therm_in[5];
  assign count_l0_3 = therm_in[6] + therm_in[7];
  assign count_l1_0 = count_l0_0 + count_l0_1;
  assign count_l1_1 = count_l0_2 + count_l0_3;
  assign count_l2_0 = count_l1_0 + count_l1_1;
  assign ones_count = count_l2_0;
  assign shift_inc  = ones_count[2:0];

  always @(posedge clk) begin
    if (reset) shift <= 3'd0;
    else begin
      if (shift_inc != 3'd0) shift <= shift + shift_inc;
    end
  end

  //--------------------------------------------------------------------------
  // The complementary selects. In the schematic these are the QN outputs of the
  // three pointer flops, NOT inverters -- an inverter here would put a gate
  // delay in front of every transmission gate and give up the preset property.
  // Written as an inversion only because RTL has no QN.
  //--------------------------------------------------------------------------
  assign shift_n = ~shift;

  //--------------------------------------------------------------------------
  // Output path: three preset transmission gates, nothing else.
  //--------------------------------------------------------------------------
  rotator_hs rot (
    .data_in  (therm_in),
    .shift    (shift),
    .shift_n  (shift_n),
    .data_out (therm_out)
  );

endmodule
