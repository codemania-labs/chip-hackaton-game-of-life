/*

Calculates the cell index position (col_idx and row_idx) based on pixel position (hpos and vpos). Depends on vga_hvsync_generator.sv
Parameters: number of columns and number of rows of the grid

Cells are always square: CELL_SIZE is the largest size at which the whole grid fits on the 640x480
screen, and the grid is centred, with black bars where it doesn't fill the screen (for 15x15:
32x32 px cells, a 480x480 grid and 80 px bars left and right). in_grid is low outside the grid, so
those pixels are drawn black and col_idx/row_idx never go out of range.

Created by Mathias Van Nuland

*/

`timescale 1ns / 1ps

module vga_get_cell_idx #(
    parameter  int NUM_COLS    = 10,
    parameter  int NUM_ROWS    = 10,
    localparam int H_DISPLAY   = 640,
    localparam int V_DISPLAY   = 480,
    localparam int CELL_SIZE   = (H_DISPLAY / NUM_COLS < V_DISPLAY / NUM_ROWS) ?
                                 H_DISPLAY / NUM_COLS : V_DISPLAY / NUM_ROWS,
    localparam int GRID_X      = (H_DISPLAY - NUM_COLS * CELL_SIZE) / 2,  // left edge of the grid
    localparam int GRID_Y      = (V_DISPLAY - NUM_ROWS * CELL_SIZE) / 2   // top edge of the grid
) (
    input logic [9:0] hpos,
    input logic [9:0] vpos,
    input logic display_on,

    output logic [$clog2(NUM_COLS)-1:0] col_idx,
    output logic [$clog2(NUM_ROWS)-1:0] row_idx,
    output logic [$clog2(CELL_SIZE)-1:0] pixel_col_offset,
    output logic [$clog2(CELL_SIZE)-1:0] pixel_row_offset,
    output logic in_grid  // pixel is on the grid (not blanking, not a side/top bar)
);

  initial begin
    if (NUM_COLS <= 0 || NUM_ROWS <= 0) $fatal(1, "NUM_COLS and NUM_ROWS must be > 0");
  end

  // Position relative to the top-left corner of the grid. Left of / above the grid the 10-bit
  // subtraction wraps around to a large value, so one "<" check per axis covers both edges.
  logic [9:0] grid_x, grid_y;
  assign grid_x = hpos - 10'(GRID_X);
  assign grid_y = vpos - 10'(GRID_Y);

  always_comb begin
    // Make sure col_idx and row_idx never get out of bounds, failsafe for display_on
    in_grid = display_on && (32'(grid_x) < NUM_COLS * CELL_SIZE) && (32'(grid_y) < NUM_ROWS * CELL_SIZE);
    if (in_grid) begin
      col_idx = $bits(col_idx)'(32'(grid_x) / CELL_SIZE);
      row_idx = $bits(row_idx)'(32'(grid_y) / CELL_SIZE);
      pixel_col_offset = $bits(pixel_col_offset)'(32'(grid_x) % CELL_SIZE);
      pixel_row_offset = $bits(pixel_row_offset)'(32'(grid_y) % CELL_SIZE);
    end else begin
      col_idx = 0;
      row_idx = 0;
      pixel_col_offset = 0;
      pixel_row_offset = 0;
    end
  end


endmodule
