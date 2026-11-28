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
  logic L_new_cel, L_write_enable, L_toggle_read, L_copying;
  logic bounded_board;
  logic [1:0] ripple_meta, ripple_sync, rule_sel;
  logic q1_in, q1_out, L_new_q1;
  logic [row_bits - 1:0] L_row;
  logic [col_bits - 1:0] L_col;
  logic next_iter_allowed;
  logic data_in, active_board_read, active_board_write, toggle_read, write_enable, data_out;
  logic [row_bits-1:0] read_address_row, write_address_row, vga_row_idx;
  logic [col_bits-1:0] read_address_col, write_address_col, vga_col_idx;
  logic [7:0] neighbour_out;
  mode_pkg::mode_e L_mode;

  logic reset_rise, reset_pending;
  logic load_init, seed_running, fill_en, fill_bit;

  // Finish any grid write already in progress before resetting the grid.
  assign manual_reset = (reset_rise || reset_pending) && !next_iter_busy;
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) reset_pending <= 1'b0;
    else if (manual_reset) reset_pending <= 1'b0;
    else if (reset_rise) reset_pending <= 1'b1;
  end

  // Random start pattern: after power-on and after every reset button press (soft_reset),
  // game_of_life_ctrl shifts row_count * col_count random bits into board1 (fill_en / fill_bit,
  // through the idle write path below) and then copies board1 into board0 (load_init). Its
  // `running` output is the game's running state, held low while a board is being made, so no
  // generation starts meanwhile (board1 is free then). Its static bounded_board output isn't
  // used: the board mode comes from the bounded/torus button.
  game_of_life_ctrl #(
      .N_CELLS(row_count * col_count)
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

  L_main #(
      .row_count(row_count),
      .col_count(col_count)
  ) u_L_main (
      .clk(clk),
      .reset_n(reset_n),
      .L_reset(L_reset),
      .L_next_iter(next_iter),
      .L_mode(L_mode),
      .old_cel(data_out), .old_q1(q1_out), .L_rule_sel(rule_sel),
      .neighbours(neighbour_out),

      .L_idle(L_idle),
      .L_row(L_row),
      .L_col(L_col),
      .L_new_cel(L_new_cel), .L_new_q1(L_new_q1),
      .L_write_enable(L_write_enable),
      .L_copying(L_copying),
      .L_toggle_read(L_toggle_read)
  );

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

  always_comb begin
    if (next_iter_busy) begin
      read_address_row = L_row;
      read_address_col = L_col;

      write_enable = L_write_enable;

      write_address_row = L_row;
      write_address_col = L_col;

      q1_in = L_new_q1;
      if (L_copying) data_in = data_out;
      else data_in = L_new_cel;

      active_board_read = !L_copying;
      active_board_write = L_copying;

      toggle_read = L_toggle_read;

    end else begin
      read_address_row = vga_row_idx;
      read_address_col = vga_col_idx;
      // Not iterating: the VGA reads board0, and game_of_life_ctrl can shift a random start
      // pattern into board1 (write_enable && active_board_write shifts data_in into board1).
      write_enable = fill_en;
      write_address_row = '0;
      write_address_col = '0;
      data_in = fill_bit;
      q1_in = 1'b0;

      active_board_read = 1'b0;
      active_board_write = fill_en;

      toggle_read = 1'b0;
    end
  end

  register_board #(
      .row_count(row_count),
      .col_count(col_count)
  ) u_register_board (
      .clk(clk),
      .reset_n(reset_n),
      .data_in(data_in), .q1_in(q1_in), .q1_out(q1_out),
      .read_address_row(read_address_row),
      .read_address_col(read_address_col),
      .write_address_row(write_address_row),
      .write_address_col(write_address_col),
      .active_board_read(active_board_read),
      .active_board_write(active_board_write),
      .toggle_read(toggle_read),
      .write_enable(write_enable),
      .neighbour_out(neighbour_out),
      .load_init(load_init),

      .data_out(data_out)
  );

  vga #(
      .NUM_ROWS(row_count),
      .NUM_COLS(col_count)
  ) u_vga (
      .clk(clk),
      .reset_n(reset_n),
      .uo_out(uo_out),
      .cell_memory(data_out),
      .col_idx(vga_col_idx),
      .row_idx(vga_row_idx),
      .next_iter_allowed(next_iter_allowed)
  );

endmodule
