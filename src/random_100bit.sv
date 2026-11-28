`timescale 1ns / 1ps
`default_nettype none

/*
100-bit pseudo-random generator for game_of_life_ctrl.

A 100-bit Fibonacci LFSR with the maximal-length polynomial x^100 + x^63 + 1 (period 2^100 - 1).
Every cycle with enable = 1 it jumps 100 LFSR steps at once, so each new 100-bit pattern is made of
fresh bits instead of the previous pattern shifted by one cell. The jump is plain combinational XOR
logic (the loop below is unrolled by synthesis).

The seed is a fixed non-zero constant, so the first board after power-on is always the same; the
reset button then walks through new boards.
*/

module random_100bit (
    input  logic        clk,
    input  logic        reset_n,
    input  logic        enable,
    output logic [99:0] rand_bits
);

  localparam logic [99:0] SEED = 100'hC_5A3F_1E97_B204_6D8C_33A1_F0E5;

  logic [99:0] state, jumped;

  always_comb begin
    jumped = state;
    for (int i = 0; i < 100; i++) jumped = {jumped[98:0], jumped[99] ^ jumped[62]};
  end

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) state <= SEED;
    else if (enable) state <= jumped;
  end

  assign rand_bits = state;

endmodule

`default_nettype wire
