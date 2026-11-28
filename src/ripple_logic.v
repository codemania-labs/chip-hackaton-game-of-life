// Generated from groupmate/LOGIC_ORGANIC_RIPPLE.sch (xschem) -- one assign per NAND gate in the schematic.
// Do not edit by hand: regenerate from the schematic instead.
`default_nettype none
module logic_organic_ripple (
    input  wire Q,
    input  wire N,
    input  wire W,
    input  wire SE,
    output wire D
);
    wire D_bar, W_OR_SE_bar, W_bar, XOR_Q_N, n_210_0, n_220_m120, n_30_m10;
    assign n_30_m10 = ~(Q & N);  // x1 NAND2
    assign n_220_m120 = ~(Q & n_30_m10);  // x2 NAND2
    assign n_210_0 = ~(n_30_m10 & N);  // x3 NAND2
    assign W_OR_SE_bar = ~(W_bar & SE);  // x4 NAND2
    assign D_bar = ~(XOR_Q_N & W_OR_SE_bar);  // x5 NAND2
    assign D = ~(D_bar & D_bar);  // x6 NAND2
    assign W_bar = ~(W & W);  // x7 NAND2
    assign XOR_Q_N = ~(n_220_m120 & n_210_0);  // x8 NAND2
endmodule

`default_nettype wire
