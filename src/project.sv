`timescale 1ns / 1ps
/*
 * Copyright (c) 2024 Mathias Van Nuland, Sander Vanlessen & Sieben De Witte
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_kul_conway (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // Unused
  assign uio_out = 0;
  assign uio_oe  = 0;

  localparam int ROWS = 10;
  localparam int COLS = 10;

  // ui_in[5] remains start; all controls use dedicated input pins.
  wire button_stop = ui_in[0];
  wire button_speed_sim_up = ui_in[1];
  wire button_speed_sim_down = ui_in[2];
  wire button_reset = ui_in[3];
  wire testing = ui_in[4];
  wire button_start = ui_in[5];
  wire switch_rule_sel = ui_in[6];
  wire button_bounded_board = ui_in[7];
  logic next_iter, L_idle, L_reset, nic_reset, reset_speed, running, next_iter_busy;
  logic start_rise, stop_rise, manual_reset;
  logic preview, reseed, seed_ready, seed_done;

  project_controller u_project_controller (
      .clk(clk),
      .reset_n(rst_n),
      .next_iter(next_iter),
      .L_idle(L_idle),
      .start_rise(start_rise),
      .stop_rise(stop_rise),
      .manual_reset(manual_reset),
      .seed_ready(seed_ready), .seed_done(seed_done),
      .preview(preview), .reseed(reseed),

      .L_reset(L_reset),
      .nic_reset(nic_reset),
      .reset_speed(reset_speed),
      .running(running),
      .next_iter_busy(next_iter_busy)
  );

  project_datapath #(
      .row_count(ROWS),
      .col_count(COLS)
  ) u_project_datapath (
      .clk(clk),
      .reset_n(rst_n),
      .L_reset(L_reset),
      .nic_reset(nic_reset),
      .reset_speed(reset_speed),
      .running(running),
      .next_iter_busy(next_iter_busy),

      .switch_rule_sel(switch_rule_sel),
      .preview(preview), .reseed(reseed),
      .seed_ready(seed_ready), .seed_done(seed_done),
      .button_start(button_start),
      .button_stop(button_stop),
      .button_bounded_board(button_bounded_board),
      .button_speed_sim_up(button_speed_sim_up),
      .button_speed_sim_down(button_speed_sim_down),
      .button_reset(button_reset),

      .uo_out (uo_out),
      .testing(testing),

      .manual_reset(manual_reset),
      .start_rise(start_rise),
      .stop_rise(stop_rise),
      .next_iter(next_iter),
      .L_idle(L_idle)
  );

endmodule
