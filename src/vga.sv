`timescale 1ns / 1ps
/*

Connects the vga modules together. See diagram for more details.

Created by Mathias Van Nuland

*/

`default_nettype none

module vga #(
    parameter int NUM_COLS   = 10,
    parameter int NUM_ROWS   = 10
) (
    output logic [7:0]                  uo_out,
    input  logic                        clk,
    input  logic                        reset_n,
    input  logic                        cell_memory,
    output logic [$clog2(NUM_COLS)-1:0] col_idx,
    output logic [$clog2(NUM_ROWS)-1:0] row_idx,
    output logic                        next_iter_allowed
);

  logic       hsync, vsync, display_on, in_grid, in_grid_q;
  logic [1:0] R, G, B;
  logic [9:0] pix_x, pix_y;

  assign uo_out = {hsync, B[0], G[0], R[0], vsync, B[1], G[1], R[1]};

  vga_hvsync_generator um_vga_hvsync_generator (
      .clk               (clk),
      .reset_n           (reset_n),
      .hsync             (hsync),
      .vsync             (vsync),
      .display_on        (display_on),
      .hpos              (pix_x),
      .vpos              (pix_y),
      .next_iter_allowed (next_iter_allowed)
  );

  vga_get_cell_idx #(
      .NUM_COLS(NUM_COLS),
      .NUM_ROWS(NUM_ROWS)
  ) um_vga_get_cell_idx (
      .hpos       (pix_x),
      .vpos       (pix_y),
      .display_on (display_on),
      .col_idx    (col_idx),
      .row_idx    (row_idx),
      .pixel_col_offset (),
      .pixel_row_offset (),
      .in_grid    (in_grid)
  );

  // The board is in a synchronous SRAM: cell_memory arrives one clock cycle after col_idx/row_idx,
  // so in_grid is delayed by one cycle to stay aligned with it (the picture moves 1 px right).
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) in_grid_q <= 1'b0;
    else in_grid_q <= in_grid;
  end

  vga_get_pixel_color um_vga_get_pixel_color (
      .clk         (clk),
      .reset_n     (reset_n),
      .display_on  (in_grid_q),  // black outside the grid
      .cell_memory (cell_memory),
      .R           (R),
      .G           (G),
      .B           (B)
  );
endmodule
