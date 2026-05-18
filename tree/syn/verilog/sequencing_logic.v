// First-Order Low-Pass Sequencing Logic

module sequencing_logic(clk, odd, q, q_b);

  input clk;
  input odd;
  output q;
  output q_b;

  reg seq_q;

  assign q = seq_q;
  assign q_b = !seq_q;

  always @(posedge clk) begin
    if (odd) seq_q <= !seq_q;
  end

endmodule
