// Behavioural zero-delay models of the sky130_fd_sc_hd cells used by the netlists (generated from the liberty functions)
`timescale 1ns/1ps

module sky130_fd_sc_hd__a211o_1(A1, A2, B1, C1, X);
  input A1;
  input A2;
  input B1;
  input C1;
  output X;
  assign X = (A1&A2) | (B1) | (C1);
endmodule

module sky130_fd_sc_hd__a211oi_1(A1, A2, B1, C1, Y);
  input A1;
  input A2;
  input B1;
  input C1;
  output Y;
  assign Y = (~A1&~B1&~C1) | (~A2&~B1&~C1);
endmodule

module sky130_fd_sc_hd__a21o_1(A1, A2, B1, X);
  input A1;
  input A2;
  input B1;
  output X;
  assign X = (A1&A2) | (B1);
endmodule

module sky130_fd_sc_hd__a21oi_1(A1, A2, B1, Y);
  input A1;
  input A2;
  input B1;
  output Y;
  assign Y = (~A1&~B1) | (~A2&~B1);
endmodule

module sky130_fd_sc_hd__a221o_1(A1, A2, B1, B2, C1, X);
  input A1;
  input A2;
  input B1;
  input B2;
  input C1;
  output X;
  assign X = (B1&B2) | (A1&A2) | (C1);
endmodule

module sky130_fd_sc_hd__a31oi_1(A1, A2, A3, B1, Y);
  input A1;
  input A2;
  input A3;
  input B1;
  output Y;
  assign Y = (~A1&~B1) | (~A2&~B1) | (~A3&~B1);
endmodule

module sky130_fd_sc_hd__and2_0(A, B, X);
  input A;
  input B;
  output X;
  assign X = (A&B);
endmodule

module sky130_fd_sc_hd__and4_1(A, B, C, D, X);
  input A;
  input B;
  input C;
  input D;
  output X;
  assign X = (A&B&C&D);
endmodule

module sky130_fd_sc_hd__and4b_1(A_N, B, C, D, X);
  input A_N;
  input B;
  input C;
  input D;
  output X;
  assign X = (~A_N&B&C&D);
endmodule

module sky130_fd_sc_hd__clkinv_1(A, Y);
  input A;
  output Y;
  assign Y = (~A);
endmodule

module sky130_fd_sc_hd__conb_1(HI, LO);
  output HI;
  output LO;
  assign HI = 1;
  assign LO = 0;
endmodule

module sky130_fd_sc_hd__dfrtp_1(CLK, D, RESET_B, Q);
  input CLK;
  input D;
  input RESET_B;
  output Q;
  reg q;
  assign Q = q;
  always @(posedge CLK or negedge RESET_B) if(!RESET_B) q <= 1'b0; else q <= D;
endmodule

module sky130_fd_sc_hd__dfstp_2(CLK, D, SET_B, Q);
  input CLK;
  input D;
  input SET_B;
  output Q;
  reg q;
  assign Q = q;
  always @(posedge CLK or negedge SET_B) if(!SET_B) q <= 1'b1; else q <= D;
endmodule

module sky130_fd_sc_hd__dfxtp_1(CLK, D, Q);
  input CLK;
  input D;
  output Q;
  reg q;
  assign Q = q;
  always @(posedge CLK) q <= D;
endmodule

module sky130_fd_sc_hd__mux2_1(A0, A1, S, X);
  input A0;
  input A1;
  input S;
  output X;
  assign X = (A0&~S) | (A1&S);
endmodule

module sky130_fd_sc_hd__mux2i_1(A0, A1, S, Y);
  input A0;
  input A1;
  input S;
  output Y;
  assign Y = (~A0&~S) | (~A1&S);
endmodule

module sky130_fd_sc_hd__nand2_1(A, B, Y);
  input A;
  input B;
  output Y;
  assign Y = (~A) | (~B);
endmodule

module sky130_fd_sc_hd__nand2b_1(A_N, B, Y);
  input A_N;
  input B;
  output Y;
  assign Y = (A_N) | (~B);
endmodule

module sky130_fd_sc_hd__nand3_1(A, B, C, Y);
  input A;
  input B;
  input C;
  output Y;
  assign Y = (~A) | (~B) | (~C);
endmodule

module sky130_fd_sc_hd__nand3b_1(A_N, B, C, Y);
  input A_N;
  input B;
  input C;
  output Y;
  assign Y = (A_N) | (~B) | (~C);
endmodule

module sky130_fd_sc_hd__nand4_1(A, B, C, D, Y);
  input A;
  input B;
  input C;
  input D;
  output Y;
  assign Y = (~A) | (~B) | (~C) | (~D);
endmodule

module sky130_fd_sc_hd__nand4b_1(A_N, B, C, D, Y);
  input A_N;
  input B;
  input C;
  input D;
  output Y;
  assign Y = (A_N) | (~B) | (~C) | (~D);
endmodule

module sky130_fd_sc_hd__nor2_1(A, B, Y);
  input A;
  input B;
  output Y;
  assign Y = (~A&~B);
endmodule

module sky130_fd_sc_hd__nor2b_1(A, B_N, Y);
  input A;
  input B_N;
  output Y;
  assign Y = (~A&B_N);
endmodule

module sky130_fd_sc_hd__nor3_1(A, B, C, Y);
  input A;
  input B;
  input C;
  output Y;
  assign Y = (~A&~B&~C);
endmodule

module sky130_fd_sc_hd__nor3b_1(A, B, C_N, Y);
  input A;
  input B;
  input C_N;
  output Y;
  assign Y = (~A&~B&C_N);
endmodule

module sky130_fd_sc_hd__nor4_1(A, B, C, D, Y);
  input A;
  input B;
  input C;
  input D;
  output Y;
  assign Y = (~A&~B&~C&~D);
endmodule

module sky130_fd_sc_hd__o221ai_1(A1, A2, B1, B2, C1, Y);
  input A1;
  input A2;
  input B1;
  input B2;
  input C1;
  output Y;
  assign Y = (~B1&~B2) | (~A1&~A2) | (~C1);
endmodule

module sky130_fd_sc_hd__or2_0(A, B, X);
  input A;
  input B;
  output X;
  assign X = (A) | (B);
endmodule

module sky130_fd_sc_hd__or3_1(A, B, C, X);
  input A;
  input B;
  input C;
  output X;
  assign X = (A) | (B) | (C);
endmodule

module sky130_fd_sc_hd__sdfrtp_1(CLK, D, RESET_B, SCD, SCE, Q);
  input CLK;
  input D;
  input RESET_B;
  input SCD;
  input SCE;
  output Q;
  reg q;
  assign Q = q;
  always @(posedge CLK or negedge RESET_B) if(!RESET_B) q <= 1'b0; else q <= (SCE ? SCD : D);
endmodule

module sky130_fd_sc_hd__sdfstp_2(CLK, D, SCD, SCE, SET_B, Q);
  input CLK;
  input D;
  input SCD;
  input SCE;
  input SET_B;
  output Q;
  reg q;
  assign Q = q;
  always @(posedge CLK or negedge SET_B) if(!SET_B) q <= 1'b1; else q <= (SCE ? SCD : D);
endmodule

module sky130_fd_sc_hd__sdfxtp_1(CLK, D, SCD, SCE, Q);
  input CLK;
  input D;
  input SCD;
  input SCE;
  output Q;
  reg q;
  assign Q = q;
  always @(posedge CLK) q <= (SCE ? SCD : D);
endmodule

module sky130_fd_sc_hd__xnor2_1(A, B, Y);
  input A;
  input B;
  output Y;
  assign Y = (~A&~B) | (A&B);
endmodule

module sky130_fd_sc_hd__xnor3_1(A, B, C, X);
  input A;
  input B;
  input C;
  output X;
  assign X = (~A&~B&~C) | (A&B&~C) | (A&~B&C) | (~A&B&C);
endmodule

module sky130_fd_sc_hd__xor2_1(A, B, X);
  input A;
  input B;
  output X;
  assign X = (A&~B) | (~A&B);
endmodule

module sky130_fd_sc_hd__xor3_1(A, B, C, X);
  input A;
  input B;
  input C;
  output X;
  assign X = (A&~B&~C) | (~A&B&~C) | (~A&~B&C) | (A&B&C);
endmodule
