`default_nettype none
`timescale 1ns / 1ps
/*
Button inputs. All six buttons share one debounce timer: every debounce period (about 10 ms,
10 clock cycles in testing mode) the synchronized buttons are sampled into `clean`. A bounce is
shorter than one period, so it can cause at most one sampled change, which debounces the buttons
with one 18-bit counter instead of one per button (about 7,400 um2 less on IHP SG13G2).
A rise of a sampled button gives a one-cycle pulse.
*/
module Input (
    input logic clk, reset_n, testing,
    input logic button_start, button_stop, button_bounded_board,
    input logic button_speed_sim_up, button_speed_sim_down, button_reset,
    output logic start_rise, stop_rise, speed_sim_up_rise, speed_sim_down_rise,
    output logic bounded_board, manual_reset
);
  logic [5:0] buttons, sync0, sync1, clean, clean_prev, rises;
  logic [17:0] tick_count;
  logic tick;
  assign buttons = {button_reset, button_speed_sim_down, button_speed_sim_up,
                    button_bounded_board, button_stop, button_start};
  assign tick = tick_count == (testing ? 18'd9 : 18'd251749);  // period 10 / 251750 cycles
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      sync0 <= '0;
      sync1 <= '0;
      clean <= '0;
      clean_prev <= '0;
      tick_count <= '0;
    end else begin
      sync0 <= buttons;  // two-flop synchronizer
      sync1 <= sync0;
      tick_count <= tick ? '0 : tick_count + 1'b1;
      if (tick) clean <= sync1;
      clean_prev <= clean;
    end
  end
  assign rises = clean & ~clean_prev;
  assign manual_reset = rises[5];
  assign speed_sim_down_rise = rises[4];
  assign speed_sim_up_rise = rises[3];
  assign stop_rise = rises[1];
  assign start_rise = rises[0];
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) bounded_board <= 1'b0;
    else if (rises[2]) bounded_board <= ~bounded_board;
  end
endmodule
