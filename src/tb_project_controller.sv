`timescale 1ns/1ps
module tb_project_controller;
  logic clk = 0, reset_n = 0, next_iter = 0, L_idle = 0, manual_reset = 0;
  logic start_rise = 0, stop_rise = 0;
  logic seed_done = 0;
  wire reseed;
  wire L_reset, nic_reset, reset_speed, running, next_iter_busy;
  project_controller dut (.*);
  always #5 clk = ~clk;
  task step; @(negedge clk); endtask
  initial begin
    step; reset_n = 1; step;
    if (running) $fatal(1, "must start paused");
    start_rise = 1; step; start_rise = 0; step;
    if (!reseed || running) $fatal(1, "first Start must wait for a seed");
    seed_done = 1; step; seed_done = 0; step;
    if (!running) $fatal(1, "start failed");
    next_iter = 1; step; next_iter = 0; step;
    if (!next_iter_busy) $fatal(1, "iteration failed to start");
    stop_rise = 1; step; stop_rise = 0; step;
    if (!next_iter_busy || !running) $fatal(1, "stopped before iteration finished");
    L_idle = 1; step; L_idle = 0; step;
    if (running || next_iter_busy) $fatal(1, "deferred stop failed");
    stop_rise = 1; step; stop_rise = 0; step;
    if (running) $fatal(1, "stop must not resume");
    start_rise = 1; step; start_rise = 0; step;
    if (!reseed || running) $fatal(1, "restart must wait for a new seed");
    seed_done = 1; step; seed_done = 0; step;
    if (!running) $fatal(1, "restart failed");
    stop_rise = 1; next_iter = 1; step; stop_rise = 0; next_iter = 0; step;
    if (running) $fatal(1, "stop must take priority");
    $display("PASS"); $finish;
  end
endmodule
