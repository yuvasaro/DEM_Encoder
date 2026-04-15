// Medium-Speed Switching Block

module switching_block(clk, reset, x_in, x_out_top, x_out_bot);

  parameter k = 3; // default: outermost switching block for 9-level DEM encoder

  input clk;
  input reset;
  input [k+1:0] x_in; // k-bit value with (k+1)th bit as second LSB

  output [k+1:0] x_out_top;
  output [k+1:0] x_out_bot;

  wire odd;
  wire q;
  wire q_b;
  wire lsb_top;
  wire lsb_bot;

  assign odd = x_in[1] ^ x_in[0];

  assign lsb_top = odd ? q : x_in[1];
  assign lsb_bot = odd ? q_b : x_in[1];

  assign x_out_top = {1'b0, x_in[k+1:2], lsb_top};
  assign x_out_bot = {1'b0, x_in[k+1:2], lsb_bot};

  sequencing_logic sequencing_logic_inst(
    .clk(clk),
    .reset(reset),
    .odd(odd),
    .q(q),
    .q_b(q_b)
  );

endmodule
