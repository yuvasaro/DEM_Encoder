/////////////////////////////////////////////////////////////
// Created by: Synopsys DC Ultra(TM) in wire load mode
// Version   : V-2023.12-SP5
// Date      : Fri Jun  5 13:59:15 2026
/////////////////////////////////////////////////////////////


module tree_encoder ( clk, reset, bin_in, therm_out );
  input [3:0] bin_in;
  output [7:0] therm_out;
  input clk, reset;
  wire   s3_1_q, s2_2_q, s1_4_q, s2_1_q, s1_1_q, s1_2_q, s1_3_q,
         s3_1_sequencing_logic_inst_N5, s1_1_sequencing_logic_inst_N5,
         s1_2_sequencing_logic_inst_N5, s1_3_sequencing_logic_inst_N5,
         s1_4_sequencing_logic_inst_N5, s2_1_sequencing_logic_inst_N5,
         s2_2_sequencing_logic_inst_N5, n1, n2, n3, n4, n5, n6, n7, n50, n51,
         n52, n53, n54, n55, n56, n57, n58, n59, n60, n61, n62, n63, n64, n65,
         n66, n67, n68, n69, n70, n71, n72, n73, n74, n75, n76, n77, n78, n79,
         n80, n81, n82, n83;

  HDBLVT20_FDPHQ_1 s3_1_sequencing_logic_inst_seq_q_reg ( .D(
        s3_1_sequencing_logic_inst_N5), .EN(n7), .CK(clk), .Q(s3_1_q) );
  HDBLVT20_FDPHQ_1 s2_1_sequencing_logic_inst_seq_q_reg ( .D(
        s2_1_sequencing_logic_inst_N5), .EN(n6), .CK(clk), .Q(s2_1_q) );
  HDBLVT20_FDPHQ_1 s1_2_sequencing_logic_inst_seq_q_reg ( .D(
        s1_2_sequencing_logic_inst_N5), .EN(n5), .CK(clk), .Q(s1_2_q) );
  HDBLVT20_FDPHQ_1 s1_1_sequencing_logic_inst_seq_q_reg ( .D(
        s1_1_sequencing_logic_inst_N5), .EN(n4), .CK(clk), .Q(s1_1_q) );
  HDBLVT20_FDPHQ_1 s2_2_sequencing_logic_inst_seq_q_reg ( .D(
        s2_2_sequencing_logic_inst_N5), .EN(n3), .CK(clk), .Q(s2_2_q) );
  HDBLVT20_FDPHQ_1 s1_4_sequencing_logic_inst_seq_q_reg ( .D(
        s1_4_sequencing_logic_inst_N5), .EN(n2), .CK(clk), .Q(s1_4_q) );
  HDBLVT20_FDPHQ_1 s1_3_sequencing_logic_inst_seq_q_reg ( .D(
        s1_3_sequencing_logic_inst_N5), .EN(n1), .CK(clk), .Q(s1_3_q) );
  HDBLVT20_NR2_MM_1 U65 ( .A1(n57), .A2(n55), .X(n79) );
  HDBLVT20_NR4_0P5 U66 ( .A1(reset), .A2(n74), .A3(n73), .A4(s1_1_q), .X(
        s1_1_sequencing_logic_inst_N5) );
  HDBLVT20_NR4_0P5 U67 ( .A1(n72), .A2(n71), .A3(s1_3_q), .A4(reset), .X(
        s1_3_sequencing_logic_inst_N5) );
  HDBLVT20_ND2_1 U68 ( .A1(bin_in[1]), .A2(bin_in[0]), .X(n83) );
  HDBLVT20_AOI21_0P75 U69 ( .A1(n75), .A2(n76), .B(reset), .X(n2) );
  HDBLVT20_OA21B_0P5 U70 ( .A1(n72), .A2(n71), .B(reset), .X(n1) );
  HDBLVT20_OA21B_0P5 U71 ( .A1(n74), .A2(n73), .B(reset), .X(n4) );
  HDBLVT20_ND2_MM_1 U72 ( .A1(n55), .A2(n57), .X(n76) );
  HDBLVT20_AOI21_0P75 U73 ( .A1(n61), .A2(n77), .B(reset), .X(n5) );
  HDBLVT20_AOI21_0P75 U74 ( .A1(n58), .A2(n54), .B(reset), .X(n3) );
  HDBLVT20_NR2_1 U75 ( .A1(bin_in[3]), .A2(n59), .X(n71) );
  HDBLVT20_ND2_MM_1 U76 ( .A1(bin_in[3]), .A2(n59), .X(n69) );
  HDBLVT20_NR4_0P5 U77 ( .A1(n66), .A2(s2_2_q), .A3(n65), .A4(reset), .X(
        s2_2_sequencing_logic_inst_N5) );
  HDBLVT20_INV_0P75 U78 ( .A(n81), .X(n61) );
  HDBLVT20_INV_0P75 U79 ( .A(n65), .X(n54) );
  HDBLVT20_INV_0P75 U80 ( .A(n58), .X(n66) );
  HDBLVT20_AN3B_0P5 U81 ( .B1(n68), .B2(n67), .A(reset), .X(
        s2_1_sequencing_logic_inst_N5) );
  HDBLVT20_AOI21_0P75 U82 ( .A1(n67), .A2(n62), .B(reset), .X(n6) );
  HDBLVT20_ND3_MM_0P5 U83 ( .A1(n57), .A2(n67), .A3(n56), .X(n77) );
  HDBLVT20_INV_0P75 U84 ( .A(n67), .X(n63) );
  HDBLVT20_NR2_1 U85 ( .A1(bin_in[2]), .A2(n53), .X(n65) );
  HDBLVT20_ND2_MM_1 U86 ( .A1(s2_1_q), .A2(n62), .X(n56) );
  HDBLVT20_NR2_MM_0P75 U87 ( .A1(bin_in[1]), .A2(bin_in[0]), .X(n82) );
  HDBLVT20_INV_0P75 U88 ( .A(bin_in[3]), .X(n57) );
  HDBLVT20_INV_0P75 U89 ( .A(n82), .X(n52) );
  HDBLVT20_AOI21_0P75 U90 ( .A1(n83), .A2(n52), .B(reset), .X(n7) );
  HDBLVT20_OAI21_MM_0P5 U91 ( .A1(n82), .A2(s3_1_q), .B(n83), .X(n50) );
  HDBLVT20_ND2_1 U92 ( .A1(bin_in[2]), .A2(n50), .X(n67) );
  HDBLVT20_INV_0P75 U93 ( .A(bin_in[2]), .X(n51) );
  HDBLVT20_OAI211_1 U94 ( .A1(n82), .A2(s3_1_q), .B1(n83), .B2(n51), .X(n62)
         );
  HDBLVT20_AO21B_1 U95 ( .A1(n52), .A2(s3_1_q), .B(n83), .X(n53) );
  HDBLVT20_ND2_1 U96 ( .A1(bin_in[2]), .A2(n53), .X(n58) );
  HDBLVT20_AOI21_1 U97 ( .A1(n54), .A2(s2_2_q), .B(n66), .X(n55) );
  HDBLVT20_INV_1 U98 ( .A(n79), .X(n75) );
  HDBLVT20_AOI21_1 U99 ( .A1(n67), .A2(n56), .B(n57), .X(n81) );
  HDBLVT20_OAI21_MM_0P5 U100 ( .A1(s2_2_q), .A2(n65), .B(n58), .X(n59) );
  HDBLVT20_OAI21_0P5 U101 ( .A1(n71), .A2(s1_3_q), .B(n69), .X(therm_out[3])
         );
  HDBLVT20_INV_0P75 U102 ( .A(s1_3_q), .X(n60) );
  HDBLVT20_OAI21_0P5 U103 ( .A1(n71), .A2(n60), .B(n69), .X(therm_out[2]) );
  HDBLVT20_ND2B_1 U104 ( .A(s1_4_q), .B(n76), .X(n78) );
  HDBLVT20_ND2_MM_0P5 U105 ( .A1(n75), .A2(n78), .X(therm_out[1]) );
  HDBLVT20_ND2B_1 U106 ( .A(s1_2_q), .B(n77), .X(n80) );
  HDBLVT20_ND2_MM_0P5 U107 ( .A1(n61), .A2(n80), .X(therm_out[5]) );
  HDBLVT20_NR2B_V1_1 U108 ( .A(n62), .B(s2_1_q), .X(n68) );
  HDBLVT20_NR3_0P75 U109 ( .A1(bin_in[3]), .A2(n63), .A3(n68), .X(n73) );
  HDBLVT20_OAI21_MM_0P5 U110 ( .A1(n63), .A2(n68), .B(bin_in[3]), .X(n70) );
  HDBLVT20_OAI21_0P5 U111 ( .A1(n73), .A2(s1_1_q), .B(n70), .X(therm_out[7])
         );
  HDBLVT20_INV_0P75 U112 ( .A(s1_1_q), .X(n64) );
  HDBLVT20_OAI21_0P5 U113 ( .A1(n73), .A2(n64), .B(n70), .X(therm_out[6]) );
  HDBLVT20_INV_0P75 U114 ( .A(n69), .X(n72) );
  HDBLVT20_INV_0P75 U115 ( .A(n70), .X(n74) );
  HDBLVT20_AO21B_0P75 U116 ( .A1(s1_4_q), .A2(n76), .B(n75), .X(therm_out[0])
         );
  HDBLVT20_AO21_0P5 U117 ( .A1(n77), .A2(s1_2_q), .B(n81), .X(therm_out[4]) );
  HDBLVT20_NR3_0P75 U118 ( .A1(n79), .A2(reset), .A3(n78), .X(
        s1_4_sequencing_logic_inst_N5) );
  HDBLVT20_NR3_0P75 U119 ( .A1(reset), .A2(n81), .A3(n80), .X(
        s1_2_sequencing_logic_inst_N5) );
  HDBLVT20_NR4B_1 U120 ( .A(n83), .B1(n82), .B2(s3_1_q), .B3(reset), .X(
        s3_1_sequencing_logic_inst_N5) );
endmodule

