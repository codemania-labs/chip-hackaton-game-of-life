`timescale 1ns/1ps
module tb_Input;
  logic clk = 0, reset_n = 0, testing = 1;
  logic button_start = 0, button_stop = 0, button_bounded_board = 0;
  logic button_speed_sim_up = 0, button_speed_sim_down = 0, button_reset = 0;
  wire start_rise, stop_rise, speed_sim_up_rise, speed_sim_down_rise, bounded_board, manual_reset;
  Input dut (.*);
  always #5 clk = ~clk;
  integer starts = 0, stops = 0;
  always @(posedge clk) begin
    if (start_rise) starts <= starts + 1;
    if (stop_rise) stops <= stops + 1;
  end
  initial begin
    repeat (3) @(negedge clk); reset_n = 1;
    button_start = 1; repeat (30) @(negedge clk); button_start = 0;
    repeat (20) @(negedge clk);
    button_stop = 1; repeat (30) @(negedge clk); button_stop = 0;
    repeat (20) @(negedge clk);
    if (starts != 1 || stops != 1) $fatal(1, "incorrect input pulses");
    button_bounded_board = 1; repeat (30) @(negedge clk);
    if (!bounded_board) $fatal(1, "bounded mode did not toggle");
    $display("PASS"); $finish;
  end
endmodule
