// Generated from brain_cell.sch (xschem) -- one assign per NAND gate in the schematic.
// Do not edit by hand: regenerate from the schematic instead.
`default_nettype none
module brain_cell (
    input  wire N,
    input  wire N_bar,
    input  wire NE,
    input  wire NE_bar,
    input  wire E,
    input  wire E_bar,
    input  wire SE,
    input  wire SE_bar,
    input  wire S,
    input  wire S_bar,
    input  wire SW,
    input  wire SW_bar,
    input  wire W,
    input  wire W_bar,
    input  wire NW,
    input  wire NW_bar,
    output wire out
);
    wire P, T2, T3, Wa, Wb, Z, anyA, anyB, ge2A, ge2B, ge3A, ge3B, i2A, i2B, i3A, i3B, n12A, n12B, n34A, n34B, nT3, o12A, o12B, o34A, o34B, pA, pB, rA, rB, xA, xB;
    assign o12A = ~(N_bar & NE_bar);  // x1 nand2
    assign o34A = ~(E_bar & SE_bar);  // x2 nand2
    assign n12A = ~(N & NE);  // x3 nand2
    assign n34A = ~(E & SE);  // x4 nand2
    assign xA = ~(o12A & o34A);  // x5 nand2
    assign ge2A = ~(n12A & n34A & xA);  // x6 nand3
    assign anyA = ~(N_bar & NE_bar & E_bar & SE_bar);  // x7 nand4
    assign pA = ~(N & NE & o34A);  // x8 nand3
    assign rA = ~(E & SE & o12A);  // x9 nand3
    assign ge3A = ~(pA & rA);  // x10 nand2
    assign o12B = ~(S_bar & SW_bar);  // x11 nand2
    assign o34B = ~(W_bar & NW_bar);  // x12 nand2
    assign n12B = ~(S & SW);  // x13 nand2
    assign n34B = ~(W & NW);  // x14 nand2
    assign xB = ~(o12B & o34B);  // x15 nand2
    assign ge2B = ~(n12B & n34B & xB);  // x16 nand3
    assign anyB = ~(S_bar & SW_bar & W_bar & NW_bar);  // x17 nand4
    assign pB = ~(S & SW & o34B);  // x18 nand3
    assign rB = ~(W & NW & o12B);  // x19 nand3
    assign ge3B = ~(pB & rB);  // x20 nand2
    assign i2A = ~(ge2A & ge2A);  // x21 nand2
    assign i2B = ~(ge2B & ge2B);  // x22 nand2
    assign Z = ~(anyA & anyB);  // x23 nand2
    assign T2 = ~(i2A & i2B & Z);  // x24 nand3
    assign i3A = ~(ge3A & ge3A);  // x25 nand2
    assign i3B = ~(ge3B & ge3B);  // x26 nand2
    assign Wa = ~(ge2A & anyB);  // x27 nand2
    assign Wb = ~(anyA & ge2B);  // x28 nand2
    assign T3 = ~(i3A & i3B & Wa & Wb);  // x29 nand4
    assign nT3 = ~(T3 & T3);  // x30 nand2
    assign P = ~(T2 & nT3);  // x31 nand2
    assign out = ~(P & P);  // x32 nand2
endmodule

// Generated from brain_rc.sch (xschem) -- one assign per NAND gate in the schematic.
// Do not edit by hand: regenerate from the schematic instead.
`default_nettype none
module brain_rc (
    input  wire N,
    input  wire N_bar,
    input  wire NE,
    input  wire NE_bar,
    input  wire E,
    input  wire E_bar,
    input  wire SE,
    input  wire SE_bar,
    input  wire S,
    input  wire S_bar,
    input  wire SW,
    input  wire SW_bar,
    input  wire W,
    input  wire W_bar,
    input  wire NW,
    input  wire NW_bar,
    input  wire F_bar,
    input  wire q1_bar,
    output wire out
);
    wire rc, two;
    brain_cell x1 (.N(N), .N_bar(N_bar), .NE(NE), .NE_bar(NE_bar), .E(E), .E_bar(E_bar), .SE(SE), .SE_bar(SE_bar), .S(S), .S_bar(S_bar), .SW(SW), .SW_bar(SW_bar), .W(W), .W_bar(W_bar), .NW(NW), .NW_bar(NW_bar), .out(two));
    assign rc = ~(F_bar & q1_bar & two);  // x2 nand3
    assign out = ~(rc & rc);  // x3 nand2
endmodule

`default_nettype wire
