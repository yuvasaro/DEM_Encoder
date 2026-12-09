// Medium-Speed Switching Block

module switching_block(clk, reset, x_in, x_out_top, x_out_bot);

  parameter k = 3; // column number: input is k+1 bits, output is k bits

  input clk;
  input reset;
  input [k:0] x_in;

  output [k-1:0] x_out_top;
  output [k-1:0] x_out_bot;

  wire odd;
  wire q;
  wire q_b;
  wire lsb_top;
  wire lsb_bot;

  assign odd = x_in[1] ^ x_in[0];

  assign lsb_top = (x_in[1] & x_in[0]) | (x_in[1] & q) | (x_in[0] & q);
  assign lsb_bot = (x_in[1] & x_in[0]) | (x_in[1] & q_b) | (x_in[0] & q_b);

  generate
    if (k == 1) begin
      assign x_out_top = lsb_top;
      assign x_out_bot = lsb_bot;
    end else begin
      assign x_out_top = {x_in[k:2], lsb_top};
      assign x_out_bot = {x_in[k:2], lsb_bot};
    end
  endgenerate

  sequencing_logic sequencing_logic_inst(
    .clk(clk),
    .reset(reset),
    .odd(odd),
    .q(q),
    .q_b(q_b)
  );

endmodule
