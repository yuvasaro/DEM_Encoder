// First-Order Low-Pass Sequencing Logic

module sequencing_logic(clk, reset, odd, q, q_b);

  input clk;
  input reset;
  input odd;
  output q;	// symbol type
  output q_b;	// q_b = !q

  reg seq_q;

  assign q = seq_q;
  assign q_b = !seq_q;

  always @(posedge clk) begin
    if (reset) seq_q <= 0;
    else begin
      if (odd) seq_q <= !seq_q;
    end
  end

endmodule
