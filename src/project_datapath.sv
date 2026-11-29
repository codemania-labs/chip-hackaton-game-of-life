`default_nettype none
`timescale 1ns / 1ps

module project_datapath #(
    parameter int row_count = 10,
    parameter int col_count = 10
) (
    input logic clk,
    input logic reset_n,
    input logic L_reset,
    input logic nic_reset,
    input logic reset_speed,
    input logic running,
    input logic next_iter_busy,
    input logic [1:0] switch_rule_sel,

    input logic button_start, button_stop, button_bounded_board,
    input logic button_speed_sim_up, button_speed_sim_down, button_reset,

    output logic [7:0] uo_out,  // Dedicated outputs
    input logic testing,

    output logic manual_reset,
    output logic start_rise,
    output logic stop_rise,
    output logic next_iter,
    output logic L_idle
);

  localparam int row_bits = $clog2(row_count);
  localparam int col_bits = $clog2(col_count);

  // Interne wires
  sim_speed_pkg::speed_e speed;
  logic reset_countdown, countdown_done, speed_sim_decrease, speed_sim_increase;

  sim_speed u_sim_speed (
      .clk(clk),
      .reset_n(reset_n),
      .reset(reset_speed),
      .increase(speed_sim_increase),
      .decrease(speed_sim_decrease),

      .speed(speed)
  );

  assign reset_countdown = nic_reset || next_iter;

  next_iter_countdown u_next_iter_countdown (
      .clk(clk),
      .reset_n(reset_n),
      .testing(testing),
      .reset(reset_countdown),
      .speed(speed),

      .countdown_done(countdown_done)
  );

  // nog interne wires
  logic bounded_board;
  logic [1:0] ripple_meta, ripple_sync, rule_sel;
  logic next_iter_allowed, cell_memory;
  logic [row_bits-1:0] vga_row_idx;
  logic [col_bits-1:0] vga_col_idx;
  mode_pkg::mode_e L_mode;

  logic reset_rise, reset_pending;
  logic load_init, seed_running, fill_en, fill_bit;

  // Finish any generation already in progress before resetting the grid.
  assign manual_reset = (reset_rise || reset_pending) && !next_iter_busy;
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) reset_pending <= 1'b0;
    else if (manual_reset) reset_pending <= 1'b0;
    else if (reset_rise) reset_pending <= 1'b1;
  end

  // Random start pattern: after power-on and after every reset button press (soft_reset),
  // game_of_life_ctrl sends row_count * col_count random (or EPFL logo) bits, one per clock cycle
  // (fill_en / fill_bit), which sram_board writes into the board row by row. Its `running` output
  // is the game's running state, held low while a board is being made, so no generation starts
  // meanwhile. Its static bounded_board output isn't used: the board mode comes from the
  // bounded/torus button.
  game_of_life_ctrl #(
      .N_CELLS(row_count * col_count),
      .ROWS(row_count),
      .COLS(col_count)
  ) u_seed (
      .clk(clk),
      .reset_n(reset_n),
      .stop(!running),
      .soft_reset(manual_reset),
      .fill_en(fill_en),
      .fill_bit(fill_bit),
      .load_init(load_init),
      .running(seed_running),
      .bounded_board()
  );

  assign next_iter = seed_running && !manual_reset && next_iter_allowed && countdown_done;

  // One rule applies to the whole generation, even if the pin changes mid-scan.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      ripple_meta <= 2'b00;
      ripple_sync <= 2'b00;
      rule_sel <= 2'b00;
    end else begin
      ripple_meta <= switch_rule_sel;
      ripple_sync <= ripple_meta;
      if (next_iter) rule_sel <= ripple_sync;
    end
  end

  always_comb begin
    if (bounded_board) L_mode = mode_pkg::BOUNDED;
    else L_mode = mode_pkg::TORUS;
  end

  Input u_input (
      .clk(clk), .reset_n(reset_n), .testing(testing),
      .button_start(button_start), .button_stop(button_stop),
      .button_bounded_board(button_bounded_board),
      .button_speed_sim_up(button_speed_sim_up),
      .button_speed_sim_down(button_speed_sim_down), .button_reset(button_reset),
      .manual_reset(reset_rise), .start_rise(start_rise), .stop_rise(stop_rise),
      .bounded_board(bounded_board), .speed_sim_down_rise(speed_sim_decrease),
      .speed_sim_up_rise(speed_sim_increase)
  );

  // The board: an SRAM macro plus the generation engine (see sram_board.sv)
  sram_board #(
      .row_count(row_count),
      .col_count(col_count)
  ) u_sram_board (
      .clk(clk),
      .reset_n(reset_n),
      .L_reset(L_reset),
      .next_iter(next_iter),
      .mode(L_mode),
      .rule_sel(rule_sel),
      .L_idle(L_idle),
      .clear_fill(manual_reset),
      .fill_en(fill_en),
      .fill_bit(fill_bit),
      .load_init(load_init),
      .vga_row(vga_row_idx),
      .vga_col(vga_col_idx),
      .cell_memory(cell_memory)
  );

  vga #(
      .NUM_ROWS(row_count),
      .NUM_COLS(col_count)
  ) u_vga (
      .clk(clk),
      .reset_n(reset_n),
      .uo_out(uo_out),
      .cell_memory(cell_memory),
      .col_idx(vga_col_idx),
      .row_idx(vga_row_idx),
      .next_iter_allowed(next_iter_allowed)
  );

endmodule
