/////////////////////////////////////////////////////////////
// Created by: Synopsys DC Ultra(TM) in wire load mode
// Version   : V-2023.12-SP5
// Date      : Wed May 13 11:21:48 2026
/////////////////////////////////////////////////////////////


module SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_6 ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module sequencing_logic_6 ( clk, reset, odd, q, q_b );
  input clk, reset, odd;
  output q, q_b;
  wire   n_Logic0_, N5, net294, n1, n2;

  SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_6 clk_gate_seq_q_reg ( .CLK(clk), 
        .EN(n2), .ENCLK(net294), .TE(n_Logic0_) );
  HDBLVT20_FDPQB_V2_1 seq_q_reg ( .D(N5), .CK(net294), .QN(n1) );
  HDBLVT20_TIE0_1 U3 ( .X(n_Logic0_) );
  HDBLVT20_INV_1 U4 ( .A(n1), .X(q) );
  HDBLVT20_AN3B_0P5 U5 ( .B1(odd), .B2(n1), .A(reset), .X(N5) );
  HDBLVT20_OR2_0P75 U6 ( .A1(reset), .A2(odd), .X(n2) );
endmodule


module switching_block_k3 ( clk, reset, x_in, x_out_top, x_out_bot );
  input [3:0] x_in;
  output [2:0] x_out_top;
  output [2:0] x_out_bot;
  input clk, reset;
  wire   odd, q, n1, n2;

  sequencing_logic_6 sequencing_logic_inst ( .clk(clk), .reset(reset), .odd(
        odd), .q(q) );
  HDBLVT20_BUF_0P5 U1 ( .A(x_in[3]), .X(x_out_bot[2]) );
  HDBLVT20_BUF_0P5 U2 ( .A(x_in[3]), .X(x_out_top[2]) );
  HDBLVT20_OAI21_MM_0P5 U3 ( .A1(q), .A2(n1), .B(n2), .X(x_out_bot[0]) );
  HDBLVT20_BUF_1 U4 ( .A(x_in[2]), .X(x_out_bot[1]) );
  HDBLVT20_BUF_1 U5 ( .A(x_in[2]), .X(x_out_top[1]) );
  HDBLVT20_ND2_1 U6 ( .A1(x_in[1]), .A2(x_in[0]), .X(n2) );
  HDBLVT20_INV_1 U7 ( .A(odd), .X(n1) );
  HDBLVT20_EO2_V2_1 U8 ( .A1(x_in[1]), .A2(x_in[0]), .X(odd) );
  HDBLVT20_AO21B_1 U9 ( .A1(odd), .A2(q), .B(n2), .X(x_out_top[0]) );
endmodule


module SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_5 ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module sequencing_logic_5 ( clk, reset, odd, q, q_b );
  input clk, reset, odd;
  output q, q_b;
  wire   n_Logic0_, N5, net294, n3, n4;

  SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_5 clk_gate_seq_q_reg ( .CLK(clk), 
        .EN(n3), .ENCLK(net294), .TE(n_Logic0_) );
  HDBLVT20_FDPQB_V2_1 seq_q_reg ( .D(N5), .CK(net294), .QN(n4) );
  HDBLVT20_TIE0_1 U3 ( .X(n_Logic0_) );
  HDBLVT20_INV_1 U4 ( .A(n4), .X(q) );
  HDBLVT20_OR2_0P75 U5 ( .A1(reset), .A2(odd), .X(n3) );
  HDBLVT20_AN3B_0P5 U6 ( .B1(odd), .B2(n4), .A(reset), .X(N5) );
endmodule


module switching_block_k2_1 ( clk, reset, x_in, x_out_top, x_out_bot );
  input [2:0] x_in;
  output [1:0] x_out_top;
  output [1:0] x_out_bot;
  input clk, reset;
  wire   odd, q, n1, n2;

  sequencing_logic_5 sequencing_logic_inst ( .clk(clk), .reset(reset), .odd(
        odd), .q(q) );
  HDBLVT20_BUF_1 U1 ( .A(x_in[2]), .X(x_out_bot[1]) );
  HDBLVT20_INV_0P75 U2 ( .A(odd), .X(n1) );
  HDBLVT20_BUF_1 U3 ( .A(x_in[2]), .X(x_out_top[1]) );
  HDBLVT20_EO2_V2_1 U4 ( .A1(x_in[1]), .A2(x_in[0]), .X(odd) );
  HDBLVT20_ND2_1 U5 ( .A1(x_in[1]), .A2(x_in[0]), .X(n2) );
  HDBLVT20_OAI21_MM_0P5 U6 ( .A1(q), .A2(n1), .B(n2), .X(x_out_bot[0]) );
  HDBLVT20_AO21B_1 U7 ( .A1(odd), .A2(q), .B(n2), .X(x_out_top[0]) );
endmodule


module SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_3 ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module sequencing_logic_3 ( clk, reset, odd, q, q_b );
  input clk, reset, odd;
  output q, q_b;
  wire   n_Logic0_, N5, net294, n3, n4;

  SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_3 clk_gate_seq_q_reg ( .CLK(clk), 
        .EN(n3), .ENCLK(net294), .TE(n_Logic0_) );
  HDBLVT20_FDPQB_V2_1 seq_q_reg ( .D(N5), .CK(net294), .QN(n4) );
  HDBLVT20_TIE0_1 U3 ( .X(n_Logic0_) );
  HDBLVT20_OR2_0P75 U4 ( .A1(reset), .A2(odd), .X(n3) );
  HDBLVT20_INV_0P75 U5 ( .A(n4), .X(q) );
  HDBLVT20_AN3B_1 U6 ( .B1(odd), .B2(n4), .A(reset), .X(N5) );
endmodule


module switching_block_k1_3 ( clk, reset, x_in, x_out_top, x_out_bot );
  input [1:0] x_in;
  output [0:0] x_out_top;
  output [0:0] x_out_bot;
  input clk, reset;
  wire   odd, q, n1, n2;

  sequencing_logic_3 sequencing_logic_inst ( .clk(clk), .reset(reset), .odd(
        odd), .q(q) );
  HDBLVT20_ND2_1 U1 ( .A1(x_in[1]), .A2(x_in[0]), .X(n2) );
  HDBLVT20_INV_0P75 U2 ( .A(odd), .X(n1) );
  HDBLVT20_EO2_V2_1 U3 ( .A1(x_in[1]), .A2(x_in[0]), .X(odd) );
  HDBLVT20_OAI21_0P5 U4 ( .A1(q), .A2(n1), .B(n2), .X(x_out_bot[0]) );
  HDBLVT20_AO21B_0P75 U5 ( .A1(odd), .A2(q), .B(n2), .X(x_out_top[0]) );
endmodule


module SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_4 ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module sequencing_logic_4 ( clk, reset, odd, q, q_b );
  input clk, reset, odd;
  output q, q_b;
  wire   n_Logic0_, N5, net294, n3, n4;

  SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_4 clk_gate_seq_q_reg ( .CLK(clk), 
        .EN(n3), .ENCLK(net294), .TE(n_Logic0_) );
  HDBLVT20_FDPQB_V2_1 seq_q_reg ( .D(N5), .CK(net294), .QN(n4) );
  HDBLVT20_TIE0_1 U3 ( .X(n_Logic0_) );
  HDBLVT20_INV_1 U4 ( .A(n4), .X(q) );
  HDBLVT20_AN3B_0P5 U5 ( .B1(odd), .B2(n4), .A(reset), .X(N5) );
  HDBLVT20_OR2_0P75 U6 ( .A1(reset), .A2(odd), .X(n3) );
endmodule


module switching_block_k2_0 ( clk, reset, x_in, x_out_top, x_out_bot );
  input [2:0] x_in;
  output [1:0] x_out_top;
  output [1:0] x_out_bot;
  input clk, reset;
  wire   odd, q, n1, n2;

  sequencing_logic_4 sequencing_logic_inst ( .clk(clk), .reset(reset), .odd(
        odd), .q(q) );
  HDBLVT20_BUF_1 U1 ( .A(x_in[2]), .X(x_out_bot[1]) );
  HDBLVT20_BUF_2 U2 ( .A(x_in[2]), .X(x_out_top[1]) );
  HDBLVT20_ND2_1 U3 ( .A1(x_in[1]), .A2(x_in[0]), .X(n2) );
  HDBLVT20_INV_0P75 U4 ( .A(odd), .X(n1) );
  HDBLVT20_EO2_V2_1 U5 ( .A1(x_in[1]), .A2(x_in[0]), .X(odd) );
  HDBLVT20_OAI21_MM_0P5 U6 ( .A1(q), .A2(n1), .B(n2), .X(x_out_bot[0]) );
  HDBLVT20_AO21B_1 U7 ( .A1(odd), .A2(q), .B(n2), .X(x_out_top[0]) );
endmodule


module SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_0 ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module sequencing_logic_0 ( clk, reset, odd, q, q_b );
  input clk, reset, odd;
  output q, q_b;
  wire   n_Logic0_, N5, net294, n3, n4;

  SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_0 clk_gate_seq_q_reg ( .CLK(clk), 
        .EN(n3), .ENCLK(net294), .TE(n_Logic0_) );
  HDBLVT20_FDPQB_V2_1 seq_q_reg ( .D(N5), .CK(net294), .QN(n4) );
  HDBLVT20_TIE0_1 U3 ( .X(n_Logic0_) );
  HDBLVT20_OR2_0P75 U4 ( .A1(reset), .A2(odd), .X(n3) );
  HDBLVT20_INV_0P75 U5 ( .A(n4), .X(q) );
  HDBLVT20_AN3B_1 U6 ( .B1(odd), .B2(n4), .A(reset), .X(N5) );
endmodule


module switching_block_k1_0 ( clk, reset, x_in, x_out_top, x_out_bot );
  input [1:0] x_in;
  output [0:0] x_out_top;
  output [0:0] x_out_bot;
  input clk, reset;
  wire   odd, q, n1, n2;

  sequencing_logic_0 sequencing_logic_inst ( .clk(clk), .reset(reset), .odd(
        odd), .q(q) );
  HDBLVT20_INV_0P75 U1 ( .A(odd), .X(n1) );
  HDBLVT20_ND2_MM_1 U2 ( .A1(x_in[1]), .A2(x_in[0]), .X(n2) );
  HDBLVT20_EO2_V2_1 U3 ( .A1(x_in[1]), .A2(x_in[0]), .X(odd) );
  HDBLVT20_OAI21_0P5 U4 ( .A1(q), .A2(n1), .B(n2), .X(x_out_bot[0]) );
  HDBLVT20_AO21B_0P75 U5 ( .A1(odd), .A2(q), .B(n2), .X(x_out_top[0]) );
endmodule


module SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_1 ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module sequencing_logic_1 ( clk, reset, odd, q, q_b );
  input clk, reset, odd;
  output q, q_b;
  wire   n_Logic0_, N5, net294, n3, n4;

  SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_1 clk_gate_seq_q_reg ( .CLK(clk), 
        .EN(n3), .ENCLK(net294), .TE(n_Logic0_) );
  HDBLVT20_FDPQB_V2_1 seq_q_reg ( .D(N5), .CK(net294), .QN(n4) );
  HDBLVT20_TIE0_1 U3 ( .X(n_Logic0_) );
  HDBLVT20_OR2_0P75 U4 ( .A1(reset), .A2(odd), .X(n3) );
  HDBLVT20_INV_0P75 U5 ( .A(n4), .X(q) );
  HDBLVT20_AN3B_1 U6 ( .B1(odd), .B2(n4), .A(reset), .X(N5) );
endmodule


module switching_block_k1_1 ( clk, reset, x_in, x_out_top, x_out_bot );
  input [1:0] x_in;
  output [0:0] x_out_top;
  output [0:0] x_out_bot;
  input clk, reset;
  wire   odd, q, n1, n2;

  sequencing_logic_1 sequencing_logic_inst ( .clk(clk), .reset(reset), .odd(
        odd), .q(q) );
  HDBLVT20_ND2_1 U1 ( .A1(x_in[1]), .A2(x_in[0]), .X(n2) );
  HDBLVT20_INV_0P75 U2 ( .A(odd), .X(n1) );
  HDBLVT20_EO2_V2_1 U3 ( .A1(x_in[1]), .A2(x_in[0]), .X(odd) );
  HDBLVT20_OAI21_0P5 U4 ( .A1(q), .A2(n1), .B(n2), .X(x_out_bot[0]) );
  HDBLVT20_AO21B_0P75 U5 ( .A1(odd), .A2(q), .B(n2), .X(x_out_top[0]) );
endmodule


module SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_2 ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module sequencing_logic_2 ( clk, reset, odd, q, q_b );
  input clk, reset, odd;
  output q, q_b;
  wire   n_Logic0_, N5, net294, n3, n4;

  SNPS_CLOCK_GATE_HIGH_sequencing_logic_0_2 clk_gate_seq_q_reg ( .CLK(clk), 
        .EN(n3), .ENCLK(net294), .TE(n_Logic0_) );
  HDBLVT20_FDPQB_V2_1 seq_q_reg ( .D(N5), .CK(net294), .QN(n4) );
  HDBLVT20_TIE0_1 U3 ( .X(n_Logic0_) );
  HDBLVT20_OR2_0P75 U4 ( .A1(reset), .A2(odd), .X(n3) );
  HDBLVT20_INV_0P75 U5 ( .A(n4), .X(q) );
  HDBLVT20_AN3B_1 U6 ( .B1(odd), .B2(n4), .A(reset), .X(N5) );
endmodule


module switching_block_k1_2 ( clk, reset, x_in, x_out_top, x_out_bot );
  input [1:0] x_in;
  output [0:0] x_out_top;
  output [0:0] x_out_bot;
  input clk, reset;
  wire   odd, q, n1, n2;

  sequencing_logic_2 sequencing_logic_inst ( .clk(clk), .reset(reset), .odd(
        odd), .q(q) );
  HDBLVT20_INV_0P75 U1 ( .A(odd), .X(n1) );
  HDBLVT20_ND2_MM_1 U2 ( .A1(x_in[1]), .A2(x_in[0]), .X(n2) );
  HDBLVT20_EO2_V2_1 U3 ( .A1(x_in[1]), .A2(x_in[0]), .X(odd) );
  HDBLVT20_OAI21_0P5 U4 ( .A1(q), .A2(n1), .B(n2), .X(x_out_bot[0]) );
  HDBLVT20_AO21B_0P75 U5 ( .A1(odd), .A2(q), .B(n2), .X(x_out_top[0]) );
endmodule


module tree_encoder ( clk, reset, bin_in, therm_out );
  input [3:0] bin_in;
  output [7:0] therm_out;
  input clk, reset;

  wire   [2:0] s3_1_top;
  wire   [2:0] s3_1_bot;
  wire   [1:0] s2_2_top;
  wire   [1:0] s2_2_bot;
  wire   [1:0] s2_1_top;
  wire   [1:0] s2_1_bot;

  switching_block_k3 s3_1 ( .clk(clk), .reset(reset), .x_in(bin_in), 
        .x_out_top(s3_1_top), .x_out_bot(s3_1_bot) );
  switching_block_k2_1 s2_2 ( .clk(clk), .reset(reset), .x_in(s3_1_top), 
        .x_out_top(s2_2_top), .x_out_bot(s2_2_bot) );
  switching_block_k2_0 s2_1 ( .clk(clk), .reset(reset), .x_in(s3_1_bot), 
        .x_out_top(s2_1_top), .x_out_bot(s2_1_bot) );
  switching_block_k1_3 s1_4 ( .clk(clk), .reset(reset), .x_in(s2_2_top), 
        .x_out_top(therm_out[0]), .x_out_bot(therm_out[1]) );
  switching_block_k1_2 s1_3 ( .clk(clk), .reset(reset), .x_in(s2_2_bot), 
        .x_out_top(therm_out[2]), .x_out_bot(therm_out[3]) );
  switching_block_k1_1 s1_2 ( .clk(clk), .reset(reset), .x_in(s2_1_top), 
        .x_out_top(therm_out[4]), .x_out_bot(therm_out[5]) );
  switching_block_k1_0 s1_1 ( .clk(clk), .reset(reset), .x_in(s2_1_bot), 
        .x_out_top(therm_out[6]), .x_out_bot(therm_out[7]) );
endmodule

