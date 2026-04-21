// Tree DEM Encoder Top Level

module tree_encoder(clk, reset, bin_in, therm_out);

  parameter k = 3; // default: 9-level encoder (0-8)

  input clk;
  input reset;
  input [k:0] bin_in;
  output [2**k-1:0] therm_out;

  wire [(2**(k+1)-1)*(k+2)-1:0] x; // connections between switching blocks 

  // Second lsb for medium speed switching block
  assign x[k+1:0] = {bin_in, 1'b0};

  // Generate all switching blocks based on parameter k
  genvar i, j;
  generate
    // 2**i rows for ith column of switching blocks
    // Start from i=k since first column has S_k
    // Cumulative offset = 2**col - 1 + row
    for (i = k; i > 0; i = i - 1) begin : gen_sw_blocks
      for (j = 0; j < 2**(k-i); j = j + 1) begin : gen_rows
        localparam in_ind = 2**(k-i) - 1 + j;
        localparam top_ind = in_ind*2+1;
        localparam bot_ind = in_ind*2+2;	
	
        switching_block #(.k(k)) switching_block_inst(
          .clk(clk),
          .reset(reset),
          .x_in( x[(in_ind+1)*(k+2)-1 : in_ind*(k+2)] ),
          .x_out_top( x[(top_ind+1)*(k+2)-1 : top_ind*(k+2)] ),
          .x_out_bot( x[(bot_ind+1)*(k+2)-1 : bot_ind*(k+2)] )
        );
      end 
    end

    // Assign therm_out to outputs of rightmost switching blocks
    for (i = 0; i < 2**k; i = i + 1) begin
      assign therm_out[i] = x[(2**k-1+i)*(k+2)] ^ x[(2**k-1+i)*(k+2)+1];
    end
  endgenerate

endmodule
