/////////////////////////////////////////////////////////////
// Created by: Synopsys DC Ultra(TM) in wire load mode
// Version   : V-2023.12-SP5
// Date      : Tue Jun 16 10:56:45 2026
/////////////////////////////////////////////////////////////


module dwa_encoder ( clk, reset, therm_in, therm_out );
  input [7:0] therm_in;
  output [7:0] therm_out;
  input clk, reset;
  wire   N42, N43, N44, n1, n59, n60, n61, n62, n63, n64, n65, n66, n67, n68,
         n69, n70, n71, n72, n73, n74, n75, n76, n77, n78, n79, n80, n81, n82,
         n83, n84, n85, n86, n87, n88, n89, n90, n91, n92, n93, n94, n95, n96,
         n97, n98, n99, n100, n101, n102, n103, n104, n105, n106, n107, n108,
         n109, n110, n111, n112, n113, n114, n115;
  wire   [2:0] shift;

  HDBLVT20_FDPHQ_1 shift_reg_1_ ( .D(N43), .EN(n1), .CK(clk), .Q(shift[1]) );
  HDBLVT20_FDPHQ_1 shift_reg_2_ ( .D(N44), .EN(n1), .CK(clk), .Q(shift[2]) );
  HDBLVT20_FDPHQ_1 shift_reg_0_ ( .D(N42), .EN(n1), .CK(clk), .Q(shift[0]) );
  HDBLVT20_AOI211_0P5 U71 ( .A1(n84), .A2(n83), .B1(n82), .B2(n81), .X(N44) );
  HDBLVT20_AOI22_0P75 U72 ( .A1(shift[0]), .A2(n91), .B1(n94), .B2(n95), .X(
        n85) );
  HDBLVT20_AOI22_0P75 U73 ( .A1(shift[0]), .A2(n89), .B1(n92), .B2(n95), .X(
        n86) );
  HDBLVT20_AOI22_0P75 U74 ( .A1(shift[0]), .A2(n92), .B1(n91), .B2(n95), .X(
        n101) );
  HDBLVT20_AOI22_0P75 U75 ( .A1(shift[0]), .A2(n97), .B1(n96), .B2(n95), .X(
        n104) );
  HDBLVT20_AOI22_0P75 U76 ( .A1(shift[0]), .A2(n96), .B1(n90), .B2(n95), .X(
        n87) );
  HDBLVT20_AOI22_0P75 U77 ( .A1(shift[0]), .A2(n94), .B1(n93), .B2(n95), .X(
        n100) );
  HDBLVT20_AOI22_0P75 U78 ( .A1(shift[0]), .A2(n90), .B1(n89), .B2(n95), .X(
        n103) );
  HDBLVT20_AOI22_0P75 U79 ( .A1(shift[0]), .A2(n93), .B1(n97), .B2(n95), .X(
        n88) );
  HDBLVT20_AOI211_0P5 U80 ( .A1(n78), .A2(n95), .B1(n112), .B2(n82), .X(N42)
         );
  HDBLVT20_EO2_V2_0P5 U81 ( .A1(n109), .A2(n80), .X(n83) );
  HDBLVT20_AOI31_0P5 U82 ( .A1(n79), .A2(n84), .A3(n78), .B(reset), .X(n114)
         );
  HDBLVT20_NR2_MM_0P75 U83 ( .A1(n78), .A2(n95), .X(n112) );
  HDBLVT20_AOI22_0P75 U84 ( .A1(shift[1]), .A2(n85), .B1(n88), .B2(n102), .X(
        n98) );
  HDBLVT20_AOI22_0P75 U85 ( .A1(shift[1]), .A2(n101), .B1(n100), .B2(n102), 
        .X(n105) );
  HDBLVT20_AOI22_0P75 U86 ( .A1(shift[1]), .A2(n104), .B1(n103), .B2(n102), 
        .X(n106) );
  HDBLVT20_AOI22_0P75 U87 ( .A1(shift[1]), .A2(n103), .B1(n101), .B2(n102), 
        .X(n110) );
  HDBLVT20_AOI22_0P75 U88 ( .A1(shift[1]), .A2(n86), .B1(n85), .B2(n102), .X(
        n107) );
  HDBLVT20_AOI22_0P75 U89 ( .A1(shift[1]), .A2(n87), .B1(n86), .B2(n102), .X(
        n99) );
  HDBLVT20_AOI22_0P75 U90 ( .A1(shift[1]), .A2(n100), .B1(n104), .B2(n102), 
        .X(n111) );
  HDBLVT20_AOI22_0P75 U91 ( .A1(shift[1]), .A2(n88), .B1(n87), .B2(n102), .X(
        n108) );
  HDBLVT20_INV_0P75 U92 ( .A(shift[1]), .X(n102) );
  HDBLVT20_ND2_MM_0P5 U93 ( .A1(therm_in[6]), .A2(therm_in[7]), .X(n65) );
  HDBLVT20_OAI21_0P5 U94 ( .A1(therm_in[6]), .A2(therm_in[7]), .B(n65), .X(n67) );
  HDBLVT20_ND2_MM_0P5 U95 ( .A1(therm_in[4]), .A2(therm_in[5]), .X(n64) );
  HDBLVT20_OAI21_0P5 U96 ( .A1(therm_in[4]), .A2(therm_in[5]), .B(n64), .X(n66) );
  HDBLVT20_EO2_V2_0P5 U97 ( .A1(n67), .A2(n66), .X(n77) );
  HDBLVT20_ND2_MM_0P5 U98 ( .A1(therm_in[2]), .A2(therm_in[3]), .X(n60) );
  HDBLVT20_OAI21_0P5 U99 ( .A1(therm_in[2]), .A2(therm_in[3]), .B(n60), .X(n62) );
  HDBLVT20_ND2_MM_0P5 U100 ( .A1(therm_in[0]), .A2(therm_in[1]), .X(n59) );
  HDBLVT20_OAI21_0P5 U101 ( .A1(therm_in[0]), .A2(therm_in[1]), .B(n59), .X(
        n63) );
  HDBLVT20_EO2_V2_0P5 U102 ( .A1(n62), .A2(n63), .X(n76) );
  HDBLVT20_ND2_MM_0P5 U103 ( .A1(n77), .A2(n76), .X(n75) );
  HDBLVT20_NR2_MM_0P75 U104 ( .A1(n60), .A2(n59), .X(n74) );
  HDBLVT20_AOI21_0P75 U105 ( .A1(n60), .A2(n59), .B(n74), .X(n61) );
  HDBLVT20_OA21B_0P5 U106 ( .A1(n63), .A2(n62), .B(n61), .X(n70) );
  HDBLVT20_OR2_0P75 U107 ( .A1(n65), .A2(n64), .X(n73) );
  HDBLVT20_ND2_MM_0P5 U108 ( .A1(n65), .A2(n64), .X(n68) );
  HDBLVT20_OA2BB2_0P5 U109 ( .A1(n73), .A2(n68), .B1(n67), .B2(n66), .X(n69)
         );
  HDBLVT20_ADDF_V1_0P5 U110 ( .A(n75), .B(n70), .CI(n69), .CO(n71), .S(n79) );
  HDBLVT20_OAI21_0P5 U111 ( .A1(n74), .A2(n73), .B(n71), .X(n72) );
  HDBLVT20_AOI21_0P75 U112 ( .A1(n74), .A2(n73), .B(n72), .X(n84) );
  HDBLVT20_OAI21_0P5 U113 ( .A1(n77), .A2(n76), .B(n75), .X(n78) );
  HDBLVT20_NR2_MM_0P75 U114 ( .A1(reset), .A2(n114), .X(n1) );
  HDBLVT20_INV_1 U115 ( .A(shift[0]), .X(n95) );
  HDBLVT20_INV_0P75 U116 ( .A(n114), .X(n82) );
  HDBLVT20_INV_1 U117 ( .A(shift[2]), .X(n109) );
  HDBLVT20_INV_0P75 U118 ( .A(n79), .X(n113) );
  HDBLVT20_NR2_MM_0P75 U119 ( .A1(n84), .A2(n83), .X(n81) );
  HDBLVT20_INV_0P75 U120 ( .A(therm_in[1]), .X(n91) );
  HDBLVT20_INV_0P75 U121 ( .A(therm_in[2]), .X(n94) );
  HDBLVT20_INV_0P75 U122 ( .A(therm_in[3]), .X(n93) );
  HDBLVT20_INV_0P75 U123 ( .A(therm_in[4]), .X(n97) );
  HDBLVT20_INV_0P75 U124 ( .A(therm_in[5]), .X(n96) );
  HDBLVT20_INV_0P75 U125 ( .A(therm_in[6]), .X(n90) );
  HDBLVT20_INV_0P75 U126 ( .A(therm_in[7]), .X(n89) );
  HDBLVT20_INV_0P75 U127 ( .A(therm_in[0]), .X(n92) );
  HDBLVT20_AOI22_0P75 U128 ( .A1(shift[2]), .A2(n98), .B1(n99), .B2(n109), .X(
        therm_out[0]) );
  HDBLVT20_AOI22_0P75 U129 ( .A1(shift[2]), .A2(n107), .B1(n108), .B2(n109), 
        .X(therm_out[6]) );
  HDBLVT20_AOI22_0P75 U130 ( .A1(shift[2]), .A2(n110), .B1(n111), .B2(n109), 
        .X(therm_out[5]) );
  HDBLVT20_AOI22_0P75 U131 ( .A1(shift[2]), .A2(n99), .B1(n98), .B2(n109), .X(
        therm_out[4]) );
  HDBLVT20_AOI22_0P75 U132 ( .A1(shift[2]), .A2(n105), .B1(n106), .B2(n109), 
        .X(therm_out[7]) );
  HDBLVT20_AOI22_0P75 U133 ( .A1(shift[2]), .A2(n106), .B1(n105), .B2(n109), 
        .X(therm_out[3]) );
  HDBLVT20_AOI22_0P75 U134 ( .A1(shift[2]), .A2(n108), .B1(n107), .B2(n109), 
        .X(therm_out[2]) );
  HDBLVT20_AOI22_0P75 U135 ( .A1(shift[2]), .A2(n111), .B1(n110), .B2(n109), 
        .X(therm_out[1]) );
  HDBLVT20_ADDF_V1_0P5 U136 ( .A(shift[1]), .B(n113), .CI(n112), .CO(n80), .S(
        n115) );
  HDBLVT20_AN2_1 U137 ( .A1(n115), .A2(n114), .X(N43) );
endmodule

