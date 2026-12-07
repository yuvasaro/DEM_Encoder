// High-speed switching block -- splitting network only.
//
// Welz, Galton & Fogleman, IEEE TCAS-II 48(11), Nov 2001, Section IV-B and
// Fig. 12. This is the THERMOMETER-coded block, not the extra-LSB coded
// medium-speed one in tree/syn/verilog/switching_block.v.
//
// The splitting network routes the EVEN-indexed bits of x_in to one output
// and the ODD-indexed bits to the other, swapping the two according to the
// switching sequence. Preserving bit order keeps both outputs thermometer
// coded.
//
// Why that implements the right arithmetic: for a thermometer x of value v,
// the even-indexed bits number ceil(v/2) and the odd-indexed bits floor(v/2).
// For odd v those are (v+1)/2 and (v-1)/2, which is exactly the +/-1 split
// the number conservation rule asks for (paper eqs. 27 and 28). For even v
// they are both v/2, so the switching sequence is forced to zero -- the
// parity constraint of eq. 6 falls out of the encoding for free rather than
// needing logic.
//
// NOTE WHAT IS NOT HERE: no parity XOR, and no sequencing logic. In the
// medium-speed block both live inside. Here the parity comes from a global
// XOR tree over the ENCODER OUTPUTS (Fig. 13), which is what takes it off the
// critical path. `sel` is driven by a flop and is stable before x_in arrives,
// so in silicon this module is nothing but preset transmission gates --
// one TMUX2 per output bit, 2 per input bit, exactly as the paper counts.

module switching_block_hs #(
  parameter N = 8                   // thermometer bits in; must be even
) (
  input  wire [N-1:0]     x_in,
  input  wire             sel,      // q from the sequencing logic
  output wire [N/2-1:0]   x_out_top,
  output wire [N/2-1:0]   x_out_bot
);

  genvar j;
  generate
    for (j = 0; j < N/2; j = j + 1) begin : split
      // sel=1: top takes the even-indexed bits, so top = ceil(x/2)
      // sel=0: the two outputs swap, so top = floor(x/2)
      assign x_out_top[j] = sel ? x_in[2*j]   : x_in[2*j+1];
      assign x_out_bot[j] = sel ? x_in[2*j+1] : x_in[2*j];
    end
  endgenerate

endmodule
