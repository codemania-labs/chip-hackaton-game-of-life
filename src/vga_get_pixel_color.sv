// Generate registered monochrome RGB, including black during blanking.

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

  logic [1:0] R_next, G_next, B_next;
  always_comb begin
    R_next = (display_on && cell_memory) ? 2'b11 : 2'b00;
    G_next = R_next;
    B_next = R_next;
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