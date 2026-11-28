`default_nettype none
`timescale 1ns / 1ps
module Input (
    input logic clk, reset_n, testing,
    input logic button_start, button_stop, button_bounded_board,
    input logic button_speed_sim_up, button_speed_sim_down, button_reset,
    output logic start_rise, stop_rise, speed_sim_up_rise, speed_sim_down_rise,
    output logic bounded_board, manual_reset
);
  logic [5:0] buttons, clean, rises;
  logic [17:0] debounce_max;
  assign buttons = {button_reset, button_speed_sim_down, button_speed_sim_up,
                    button_bounded_board, button_stop, button_start};
  assign debounce_max = testing ? 18'd10 : 18'd251750;
  assign manual_reset = rises[5];
  assign speed_sim_down_rise = rises[4];
  assign speed_sim_up_rise = rises[3];
  assign stop_rise = rises[1];
  assign start_rise = rises[0];
  for (genvar i = 0; i < 6; i++) begin : controls
    Debouncer debounce (.clk(clk), .reset_n(reset_n), .noisy_in(buttons[i]),
                        .debounce_max(debounce_max), .clean_signal(clean[i]));
    Edge_detection edge_detector (.clk(clk), .reset_n(reset_n), .button(clean[i]),
                                 .button_rise(rises[i]), .button_fall());
  end
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) bounded_board <= 1'b0;
    else if (rises[2]) bounded_board <= ~bounded_board;
  end
endmodule
