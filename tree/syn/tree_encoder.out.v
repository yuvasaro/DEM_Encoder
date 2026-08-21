/////////////////////////////////////////////////////////////
// Created by: Synopsys DC Ultra(TM) in wire load mode
// Version   : V-2023.12-SP5
// Date      : Tue Jun 16 10:56:56 2026
/////////////////////////////////////////////////////////////


module tree_encoder ( clk, reset, bin_in, therm_out );
  input [3:0] bin_in;
  output [7:0] therm_out;
  input clk, reset;
  wire   s3_1_q, s2_2_q, s1_4_q, s2_1_q, s1_1_q, s1_2_q, s1_3_q,
         s3_1_sequencing_logic_inst_N4, s1_1_sequencing_logic_inst_N4,
         s1_2_sequencing_logic_inst_N4, s1_3_sequencing_logic_inst_N4,
         s1_4_sequencing_logic_inst_N4, s2_1_sequencing_logic_inst_N4,
         s2_2_sequencing_logic_inst_N4, n25, n26, n27, n28, n29, n30, n31, n32,
         n33, n34, n35, n36, n37, n38, n39, n40, n41, n42, n43, n44, n45, n46,
         n47, n48, n49, n50;

  HDBLVT20_FDPQ_V2_1 s2_1_sequencing_logic_inst_seq_q_reg ( .D(
        s2_1_sequencing_logic_inst_N4), .CK(clk), .Q(s2_1_q) );
  HDBLVT20_FDPQ_V2_1 s1_2_sequencing_logic_inst_seq_q_reg ( .D(
        s1_2_sequencing_logic_inst_N4), .CK(clk), .Q(s1_2_q) );
  HDBLVT20_FDPQ_V2_1 s1_1_sequencing_logic_inst_seq_q_reg ( .D(
        s1_1_sequencing_logic_inst_N4), .CK(clk), .Q(s1_1_q) );
  HDBLVT20_FDPQ_V2_1 s2_2_sequencing_logic_inst_seq_q_reg ( .D(
        s2_2_sequencing_logic_inst_N4), .CK(clk), .Q(s2_2_q) );
  HDBLVT20_FDPQ_V2_1 s1_4_sequencing_logic_inst_seq_q_reg ( .D(
        s1_4_sequencing_logic_inst_N4), .CK(clk), .Q(s1_4_q) );
  HDBLVT20_FDPQ_V2_1 s1_3_sequencing_logic_inst_seq_q_reg ( .D(
        s1_3_sequencing_logic_inst_N4), .CK(clk), .Q(s1_3_q) );
  HDBLVT20_FDPQ_V2_1 s3_1_sequencing_logic_inst_seq_q_reg ( .D(
        s3_1_sequencing_logic_inst_N4), .CK(clk), .Q(s3_1_q) );
  HDBLVT20_OAI21_0P5 U34 ( .A1(s3_1_q), .A2(n30), .B(n28), .X(n34) );
  HDBLVT20_ND2_MM_0P5 U35 ( .A1(bin_in[1]), .A2(bin_in[0]), .X(n28) );
  HDBLVT20_NR2B_0P5 U36 ( .A(n39), .B(reset), .X(s1_3_sequencing_logic_inst_N4) );
  HDBLVT20_NR2_MM_0P75 U37 ( .A1(reset), .A2(n36), .X(
        s1_4_sequencing_logic_inst_N4) );
  HDBLVT20_NR2B_0P5 U38 ( .A(n33), .B(reset), .X(s1_1_sequencing_logic_inst_N4) );
  HDBLVT20_NR2_MM_0P75 U39 ( .A1(reset), .A2(n35), .X(
        s1_2_sequencing_logic_inst_N4) );
  HDBLVT20_NR2B_0P5 U40 ( .A(n31), .B(reset), .X(s2_2_sequencing_logic_inst_N4) );
  HDBLVT20_NR2B_0P5 U41 ( .A(n27), .B(reset), .X(s2_1_sequencing_logic_inst_N4) );
  HDBLVT20_INV_0P75 U42 ( .A(s1_2_q), .X(n40) );
  HDBLVT20_INV_0P75 U43 ( .A(s3_1_q), .X(n29) );
  HDBLVT20_INV_0P75 U44 ( .A(s1_4_q), .X(n42) );
  HDBLVT20_INV_0P75 U45 ( .A(s2_2_q), .X(n37) );
  HDBLVT20_INV_0P75 U46 ( .A(s2_1_q), .X(n32) );
  HDBLVT20_NR2_MM_0P75 U47 ( .A1(bin_in[1]), .A2(bin_in[0]), .X(n30) );
  HDBLVT20_NR2B_0P5 U48 ( .A(n28), .B(n30), .X(n26) );
  HDBLVT20_INV_0P75 U49 ( .A(n26), .X(n25) );
  HDBLVT20_AOI221_0P5 U50 ( .A1(s3_1_q), .A2(n26), .B1(n29), .B2(n25), .C(
        reset), .X(s3_1_sequencing_logic_inst_N4) );
  HDBLVT20_OAI21_MM_0P5 U51 ( .A1(n30), .A2(n29), .B(n28), .X(n38) );
  HDBLVT20_INV_0P75 U52 ( .A(bin_in[3]), .X(n49) );
  HDBLVT20_MAJI3_1 U53 ( .A1(bin_in[2]), .A2(n34), .A3(n32), .X(n47) );
  HDBLVT20_ADDF_V1_0P5 U54 ( .A(s2_1_q), .B(bin_in[2]), .CI(n34), .CO(n44), 
        .S(n27) );
  HDBLVT20_ADDF_V1_0P5 U55 ( .A(bin_in[2]), .B(s2_2_q), .CI(n38), .CO(n45), 
        .S(n31) );
  HDBLVT20_MAJI3_1 U56 ( .A1(bin_in[2]), .A2(n38), .A3(n37), .X(n50) );
  HDBLVT20_ADDF_V1_0P5 U57 ( .A(n40), .B(bin_in[3]), .CI(n44), .CO(
        therm_out[2]), .S(n35) );
  HDBLVT20_ADDF_V1_0P5 U58 ( .A(s1_1_q), .B(n49), .CI(n47), .CO(n41), .S(n33)
         );
  HDBLVT20_INV_0P75 U59 ( .A(n41), .X(therm_out[0]) );
  HDBLVT20_ADDF_V1_0P5 U60 ( .A(bin_in[3]), .B(n42), .CI(n45), .CO(
        therm_out[6]), .S(n36) );
  HDBLVT20_ADDF_V1_0P5 U61 ( .A(s1_3_q), .B(n49), .CI(n50), .CO(n43), .S(n39)
         );
  HDBLVT20_INV_0P75 U62 ( .A(n43), .X(therm_out[4]) );
  HDBLVT20_MAJ3_0P5 U63 ( .A1(bin_in[3]), .A2(s1_2_q), .A3(n44), .X(
        therm_out[3]) );
  HDBLVT20_MAJ3_0P5 U64 ( .A1(bin_in[3]), .A2(s1_4_q), .A3(n45), .X(
        therm_out[7]) );
  HDBLVT20_INV_0P75 U65 ( .A(s1_1_q), .X(n46) );
  HDBLVT20_MAJI3_1 U66 ( .A1(n47), .A2(n49), .A3(n46), .X(therm_out[1]) );
  HDBLVT20_INV_0P75 U67 ( .A(s1_3_q), .X(n48) );
  HDBLVT20_MAJI3_1 U68 ( .A1(n50), .A2(n49), .A3(n48), .X(therm_out[5]) );
endmodule

