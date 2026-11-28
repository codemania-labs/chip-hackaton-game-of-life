`default_nettype none
`timescale 1ns / 1ps

/*
Deel Logica
L_decider gets a cell and its 8 neighbours and computes the cell's next state with one of two rules:
  rule_sel = 0: Brian's Brain   (3 states: ready, firing, dying)
  rule_sel = 1: organic ripple  (2 states, D = (Q ^ N) & (W | ~SE))

Cell state = {q1, q0}:
  q0 = firing (Brian's Brain) / alive (ripple)
  q1 = dying  (Brian's Brain only, always 0 in ripple mode)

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
    input logic rule_sel,  // 0 = Brian's Brain, 1 = organic ripple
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
  // Ripple: q1 is cleared, so switching rules never leaves cells stuck in "dying"
  assign L_new_cel = rule_sel ? rp_next : bb_next;
  assign L_new_q1  = cel & ~rule_sel;

endmodule

`default_nettype wire
