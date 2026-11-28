`timescale 1ns / 1ps
`default_nettype none

/*
WIDTH-bit pseudo-random generator for game_of_life_ctrl (one bit per cell of the board).

A WIDTH-bit Fibonacci LFSR with a maximal-length trinomial x^WIDTH + x^k + 1 (period 2^WIDTH - 1):
  WIDTH = 100: x^100 + x^63 + 1   (10 x 10 board)
  WIDTH = 225: x^225 + x^32 + 1   (15 x 15 board)
Both were checked to be primitive (x has order exactly 2^WIDTH - 1 modulo the polynomial). For
another board size, add its trinomial to TAP below; elaboration stops if there is none.

Every cycle with enable = 1 it jumps WIDTH LFSR steps at once, so each new pattern is made of fresh
bits instead of the previous pattern shifted by one cell. The jump is plain combinational XOR logic
(the loop below is unrolled by synthesis).

The seed is a fixed non-zero constant, so the first board after power-on is always the same; the
reset button then walks through new boards. Its low 100 bits are the original 10 x 10 seed.
*/

module random_bits #(
    parameter int WIDTH = 100
) (
    input  logic             clk,
    input  logic             reset_n,
    input  logic             enable,
    output logic [WIDTH-1:0] rand_bits
);

  // Feedback tap: new bit = state[WIDTH-1] ^ state[TAP], for the polynomial x^WIDTH + x^(TAP+1) + 1.
  localparam int TAP = (WIDTH == 100) ? 62 : (WIDTH == 225) ? 31 : -1;
  if (TAP < 0) begin : no_polynomial
    $error("random_bits: no maximal-length polynomial for this WIDTH, add one to TAP");
  end

  localparam logic [255:0] SEED_ALL =
      256'h8824_04a6_212d_913c_ac14_7ecd_0f3c_b4d2_b081_b08C_5A3F_1E97_B204_6D8C_33A1_F0E5;
  localparam logic [WIDTH-1:0] SEED = SEED_ALL[WIDTH-1:0];

  logic [WIDTH-1:0] state, jumped;

  always_comb begin
    jumped = state;
    for (int i = 0; i < WIDTH; i++)
      jumped = {jumped[WIDTH-2:0], jumped[WIDTH-1] ^ jumped[(TAP < 0) ? 0 : TAP]};
  end

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) state <= SEED;
    else if (enable) state <= jumped;
  end

  assign rand_bits = state;

endmodule

`default_nettype wire
