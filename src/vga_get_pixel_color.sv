/*

Calculates the pixel color based on cell type and if the pixel is in visible range.
cell_type[1] = cursor on/off, cell_type[0] = cell alive/dead (per updated vga_get_cell_type.sv)

- cell_type: 2 bits
--> [1]=0, [0]=0: dead, no cursor       -> black/grey
--> [1]=0, [0]=1: alive, no cursor      -> white
--> [1]=1, [0]=0: dead, cursor present  -> diamond blue overlay on dead background
--> [1]=1, [0]=1: alive, cursor present -> diamond blue overlay on alive background

R, G, and B are registered (1 clock cycle delay). This is because hsync and vsync also come from a register in
vga_hvsync_generator.sv, and therefore lag 1 cycle behind hpos/vpos.
Without this register, the color would appear on the pins 1 pixel too early relative to the sync signals,
causing the image to shift 1 pixel to the left and making the first column 39 pixels wide instead of 40.

Created by Mathias Van Nuland

*/

`timescale 1ns / 1ps

`default_nettype none

module vga_get_pixel_color (
    input  logic       clk,
    input  logic       reset_n,
    input  logic       display_on,
    input  logic       cell_memory,
    output logic [1:0] R,
    output logic [1:0] G,
    output logic [1:0] B
);

  always_comb begin
    if (cell_memory) begin
        // alive, white
        R_next = 2'b11;
        G_next = 2'b11;
        B_next = 2'b11;
    end else begin
        // dead, black
        R_next = 2'b00;
        G_next = 2'b00;
        B_next = 2'b00;
    end
  end

  // Make RGB sync to clock cycles, see comments above.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      R <= 2'b00;
      G <= 2'b00;
      B <= 2'b00;
    end else begin
      R <= R_next;
      G <= G_next;
      B <= B_next;
    end
  end

endmodule