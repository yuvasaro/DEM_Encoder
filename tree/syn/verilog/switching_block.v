// Medium-Speed Switching Block

module switching_block(clk, reset, x_in, x_out_top, x_out_bot);

  parameter k = 3; // layer level: input is k+2 bits, output is k+1 bits

  input clk;
  input reset;
  input [k+1:0] x_in;

  output [k:0] x_out_top;
  output [k:0] x_out_bot;

  wire odd;
  wire q;
  wire q_b;
  wire lsb_top;
  wire lsb_bot;

  assign odd = x_in[1] ^ x_in[0];

  assign lsb_top = odd ? q : x_in[1];
  assign lsb_bot = odd ? q_b : x_in[1];

  assign x_out_top = {x_in[k+1:2], lsb_top};
  assign x_out_bot = {x_in[k+1:2], lsb_bot};

  sequencing_logic sequencing_logic_inst(
    .clk(clk),
    .reset(reset),
    .odd(odd),
    .q(q),
    .q_b(q_b)
  );

endmodule
