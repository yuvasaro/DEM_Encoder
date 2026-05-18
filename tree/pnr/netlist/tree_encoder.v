/////////////////////////////////////////////////////////////
// Created by: Synopsys DC Ultra(TM) in wire load mode
// Version   : V-2023.12-SP5
// Date      : Fri May 15 11:37:55 2026
/////////////////////////////////////////////////////////////


module tree_encoder ( clk, bin_in, therm_out );
  input [3:0] bin_in;
  output [7:0] therm_out;
  input clk;
  wire   s3_1_q, s2_2_q, s1_4_q, s2_1_q, s1_1_q, s1_2_q, s1_3_q, n1, n2, n11,
         n12, n13, n14, n16, n17, n18, n19, n20, n21, n22, n23, n24, n25, n26,
         n27, n28, n29, n30, n31, n32, n33, n34, n35, n36, n37, n38;

  HDBLVT20_FDPHQ_1 s3_1_sequencing_logic_inst_seq_q_reg ( .D(n17), .EN(n2), 
        .CK(clk), .Q(s3_1_q) );
  HDBLVT20_FDPHQ_1 s1_2_sequencing_logic_inst_seq_q_reg ( .D(n19), .EN(n14), 
        .CK(clk), .Q(s1_2_q) );
  HDBLVT20_FDPHQ_1 s1_1_sequencing_logic_inst_seq_q_reg ( .D(n18), .EN(n13), 
        .CK(clk), .Q(s1_1_q) );
  HDBLVT20_FDPHQ_1 s1_4_sequencing_logic_inst_seq_q_reg ( .D(n21), .EN(n12), 
        .CK(clk), .Q(s1_4_q) );
  HDBLVT20_FDPHQ_1 s1_3_sequencing_logic_inst_seq_q_reg ( .D(n20), .EN(n16), 
        .CK(clk), .Q(s1_3_q) );
  HDBLVT20_FDPHQ_1 s2_2_sequencing_logic_inst_seq_q_reg ( .D(n23), .EN(n11), 
        .CK(clk), .Q(s2_2_q) );
  HDBLVT20_FDPHQ_1 s2_1_sequencing_logic_inst_seq_q_reg ( .D(n22), .EN(n1), 
        .CK(clk), .Q(s2_1_q) );
  HDBLVT20_INV_0P75 U39 ( .A(n16), .X(n34) );
  HDBLVT20_INV_0P75 U40 ( .A(n13), .X(n37) );
  HDBLVT20_AOI21_0P75 U41 ( .A1(n1), .A2(n31), .B(n32), .X(n36) );
  HDBLVT20_AOI21_0P75 U42 ( .A1(n1), .A2(n33), .B(n32), .X(n13) );
  HDBLVT20_NR2_1 U43 ( .A1(n25), .A2(n31), .X(n26) );
  HDBLVT20_AOI22_0P75 U44 ( .A1(bin_in[3]), .A2(n23), .B1(s2_2_q), .B2(n38), 
        .X(n27) );
  HDBLVT20_INV_0P75 U45 ( .A(n33), .X(n31) );
  HDBLVT20_INV_0P75 U46 ( .A(s2_1_q), .X(n22) );
  HDBLVT20_INV_0P75 U47 ( .A(s3_1_q), .X(n17) );
  HDBLVT20_INV_0P75 U48 ( .A(s2_2_q), .X(n23) );
  HDBLVT20_INV_0P75 U49 ( .A(n28), .X(n2) );
  HDBLVT20_INV_0P75 U50 ( .A(s1_3_q), .X(n20) );
  HDBLVT20_EO2_V2_1 U51 ( .A1(bin_in[1]), .A2(bin_in[0]), .X(n28) );
  HDBLVT20_INV_1 U52 ( .A(bin_in[2]), .X(n24) );
  HDBLVT20_EN2_V2_1 U53 ( .A1(bin_in[1]), .A2(n24), .X(n30) );
  HDBLVT20_OAI221_1 U54 ( .A1(bin_in[2]), .A2(n17), .B1(n24), .B2(s3_1_q), .C(
        n28), .X(n29) );
  HDBLVT20_OAI21_MM_0P5 U55 ( .A1(n28), .A2(n30), .B(n29), .X(n11) );
  HDBLVT20_INV_1 U56 ( .A(n11), .X(n25) );
  HDBLVT20_INV_1 U57 ( .A(bin_in[3]), .X(n38) );
  HDBLVT20_OAI22_1 U58 ( .A1(n38), .A2(bin_in[2]), .B1(n24), .B2(bin_in[3]), 
        .X(n33) );
  HDBLVT20_AOI21_1 U59 ( .A1(n25), .A2(n27), .B(n26), .X(n16) );
  HDBLVT20_INV_0P75 U60 ( .A(s1_4_q), .X(n21) );
  HDBLVT20_OAI21B_1 U61 ( .A1(n11), .A2(n27), .B(n26), .X(n35) );
  HDBLVT20_INV_1 U62 ( .A(n35), .X(n12) );
  HDBLVT20_INV_0P75 U63 ( .A(s1_2_q), .X(n19) );
  HDBLVT20_AOI21B_1 U64 ( .A1(n30), .A2(n2), .B(n29), .X(n1) );
  HDBLVT20_AOI221_0P5 U65 ( .A1(bin_in[3]), .A2(n22), .B1(n38), .B2(s2_1_q), 
        .C(n1), .X(n32) );
  HDBLVT20_INV_1 U66 ( .A(n36), .X(n14) );
  HDBLVT20_INV_0P75 U67 ( .A(s1_1_q), .X(n18) );
  HDBLVT20_AOI22_0P75 U68 ( .A1(n16), .A2(n38), .B1(n20), .B2(n34), .X(
        therm_out[2]) );
  HDBLVT20_AOI22_0P75 U69 ( .A1(n16), .A2(n38), .B1(s1_3_q), .B2(n34), .X(
        therm_out[3]) );
  HDBLVT20_AOI22_0P75 U70 ( .A1(n12), .A2(n38), .B1(n21), .B2(n35), .X(
        therm_out[0]) );
  HDBLVT20_AOI22_0P75 U71 ( .A1(n12), .A2(n38), .B1(s1_4_q), .B2(n35), .X(
        therm_out[1]) );
  HDBLVT20_AOI22_0P75 U72 ( .A1(n36), .A2(n19), .B1(n38), .B2(n14), .X(
        therm_out[4]) );
  HDBLVT20_AOI22_0P75 U73 ( .A1(n36), .A2(s1_2_q), .B1(n38), .B2(n14), .X(
        therm_out[5]) );
  HDBLVT20_AOI22_0P75 U74 ( .A1(n13), .A2(n38), .B1(s1_1_q), .B2(n37), .X(
        therm_out[7]) );
  HDBLVT20_AOI22_0P75 U75 ( .A1(n13), .A2(n38), .B1(n18), .B2(n37), .X(
        therm_out[6]) );
endmodule

