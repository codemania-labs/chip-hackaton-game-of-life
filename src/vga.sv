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

  logic       hsync, vsync, display_on;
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
      .row_idx    (row_idx)
  );

  
  vga_get_pixel_color #(
      .COLOR_BITS(COLOR_BITS)
  ) um_vga_get_pixel_color (
      .clk         (clk),
      .reset_n     (reset_n),
      .display_on  (display_on),
      .cell_memory (cell_memory),
      .R           (R),
      .G           (G),
      .B           (B)
  );