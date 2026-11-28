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
    input logic preview, reseed, switch_rule_sel,
    output logic seed_ready, seed_done,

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
  logic bounded_board, ripple_meta, ripple_sync, rule_sel;
  logic q1_in, q1_out, L_new_q1;
  logic [row_bits - 1:0] L_row;
  logic [col_bits - 1:0] L_col;
  logic next_iter_allowed;
  logic data_in, active_board_read, active_board_write, toggle_read, write_enable, data_out;
  logic [row_bits-1:0] read_address_row, write_address_row, vga_row_idx;
  logic [col_bits-1:0] read_address_col, write_address_col, vga_col_idx;
  logic [7:0] neighbour_out;
  mode_pkg::mode_e L_mode;

  logic blank_previous, seed_busy, seed_valid, seed_last, seed_write;
  logic reset_rise, reset_pending;
  logic [row_bits-1:0] seed_row;
  logic [col_bits-1:0] seed_col;
  logic [22:0] random_state;

  assign seed_ready = seed_valid && !seed_busy;
  assign seed_write = seed_busy && !manual_reset;
  assign seed_done = seed_write && seed_last;
  assign next_iter = running && !manual_reset && next_iter_allowed && countdown_done;

  // Finish any grid write already in progress before resetting the preview.
  assign manual_reset = (reset_rise || reset_pending) && !seed_busy && !next_iter_busy;
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) reset_pending <= 1'b0;
    else if (manual_reset) reset_pending <= 1'b0;
    else if (reset_rise) reset_pending <= 1'b1;
  end

  // Write an entire preview during vertical blanking to avoid tearing.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      blank_previous <= 1'b0;
      seed_busy <= 1'b0;
      seed_valid <= 1'b0;
    end else begin
      blank_previous <= next_iter_allowed;
      if (manual_reset) begin
        seed_busy <= 1'b0;
        seed_valid <= 1'b0;
      end else if (seed_done) begin
        seed_busy <= 1'b0;
        seed_valid <= 1'b1;
      end else if (!seed_busy && next_iter_allowed && !blank_previous &&
                   (reseed || (preview && (!start_rise || !seed_valid)))) begin
        seed_busy <= 1'b1;
      end
    end
  end

  L_rowcol_counter #(.row_count(row_count), .col_count(col_count)) u_seed_address (
      .clk(clk), .reset_n(reset_n), .reset_address(manual_reset), .advance_grid(seed_write),
      .row(seed_row), .col(seed_col), .address_max(seed_last),
      .row_0(), .col_0(), .row_max(), .col_max()
  );

  // Manual reset and Start use the current phase of the free-running LFSR.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) random_state <= 23'd1;
    else random_state <= {random_state[21:0], random_state[22] ^ random_state[17]};
  end

  // One rule applies to the whole generation, even if the pin changes mid-scan.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      ripple_meta <= 1'b0;
      ripple_sync <= 1'b0;
      rule_sel <= 1'b0;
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
      write_enable = seed_write;
      write_address_row = seed_row;
      write_address_col = seed_col;
      data_in = random_state[22];
      q1_in = 1'b0;

      active_board_read = 1'b0;
      active_board_write = 1'b0;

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
      .manual_reset(1'b0),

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
