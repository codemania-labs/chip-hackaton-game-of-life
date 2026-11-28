`default_nettype none
`timescale 1ns / 1ps

/*
Deel Logica
L_decider gets a cell and its 8 neighbours and computes the cell's next state with one of four rules:
  rule_sel = 00: Brian's Brain   (3 states: ready, firing, dying)
  rule_sel = 01: organic ripple  (2 states, D = (Q ^ N) & (W | ~SE))

  rule_sel = 10: reflecting XOR wave
  rule_sel = 11: (N xor S) or (E xor W)

Cell state = {q1, q0}:
  q0 = firing (Brian's Brain) / alive (ripple)
  q1 = dying in Brain, previous q0 in wave, otherwise 0

The rule logic itself is gate-level Verilog generated from the xschem NAND schematics:
  brain_rc             (brain_logic.v):  out = ready & exactly-2-of-8-neighbours-firing
  logic_organic_ripple (ripple_logic.v): D   = (Q ^ N) & (W | ~SE)

Neighbour bit order (must match register_board.sv, positions matter for the ripple rule):
  0=N, 1=NE, 2=E, 3=SE, 4=S, 5=SW, 6=W, 7=NW   (N = row - 1, W = col - 1)
*/

module L_decider (
    input logic clk,
    input logic reset_n,
    input logic cel,     // q0 of the current cell
    input logic cel_q1,  // q1 of the current cell
    input logic [7:0] neighbours,  // q0 of the 8 neighbours
    input logic [1:0] rule_sel,  // 00 Brain, 01 ripple, 10 wave, 11 cross XOR
    input mode_pkg::mode_e d_mode,
    input logic row_max,
    input logic row_0,
    input logic col_max,
    input logic col_0,

    output logic L_new_cel,  // new q0
    output logic L_new_q1    // new q1
);

  logic [7:0] neighbour_mask, nb;
  logic bb_next, rp_next;

  always_comb begin
    neighbour_mask = '1;

    // bounded mode: neighbours outside the board count as ready / dead
    if (d_mode == mode_pkg::BOUNDED) begin
      if (row_0) {neighbour_mask[0], neighbour_mask[1], neighbour_mask[7]} = '0;
      if (row_max) {neighbour_mask[3], neighbour_mask[4], neighbour_mask[5]} = '0;
      if (col_0) {neighbour_mask[5], neighbour_mask[6], neighbour_mask[7]} = '0;
      if (col_max) {neighbour_mask[1], neighbour_mask[2], neighbour_mask[3]} = '0;
    end
    nb = neighbours & neighbour_mask;
  end

  brain_rc u_brain (
      .N(nb[0]),
      .N_bar(~nb[0]),
      .NE(nb[1]),
      .NE_bar(~nb[1]),
      .E(nb[2]),
      .E_bar(~nb[2]),
      .SE(nb[3]),
      .SE_bar(~nb[3]),
      .S(nb[4]),
      .S_bar(~nb[4]),
      .SW(nb[5]),
      .SW_bar(~nb[5]),
      .W(nb[6]),
      .W_bar(~nb[6]),
      .NW(nb[7]),
      .NW_bar(~nb[7]),
      .F_bar(~cel),
      .q1_bar(~cel_q1),
      .out(bb_next)
  );

  logic_organic_ripple u_ripple (
      .Q (cel),
      .N (nb[0]),
      .W (nb[6]),
      .SE(nb[3]),
      .D (rp_next)
  );

  // Brian's Brain: ready -> firing (if exactly 2 firing neighbours), firing -> dying, dying -> ready
  // Ripple and cross XOR clear q1.
  // The missing neighbour equals the current cell at a reflecting wall.
  wire wave_next = cel_q1 ^ (row_0 ? cel : neighbours[0]) ^
                   (row_max ? cel : neighbours[4]) ^
                   (col_0 ? cel : neighbours[6]) ^
                   (col_max ? cel : neighbours[2]);
  wire cross_next = (nb[0] ^ nb[4]) | (nb[2] ^ nb[6]);
  always_comb begin
    case (rule_sel)
      2'b00: begin L_new_cel = bb_next; L_new_q1 = cel; end
      2'b01: begin L_new_cel = rp_next; L_new_q1 = 1'b0; end
      2'b10: begin L_new_cel = wave_next; L_new_q1 = cel; end
      2'b11: begin L_new_cel = cross_next; L_new_q1 = 1'b0; end
      default: begin L_new_cel = 1'b0; L_new_q1 = 1'b0; end
    endcase
  end

endmodule

`default_nettype wire
