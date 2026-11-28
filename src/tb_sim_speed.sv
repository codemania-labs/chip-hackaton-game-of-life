`default_nettype none
`timescale 1ns/1ps

import sim_speed_pkg::*;

module tb_sim_speed ();
    
    localparam int CLK_PERIOD = 10;   // ns

    logic clk, reset_n, reset_speed, increase, decrease;
    speed_e speed;

    int errors = 0;

    // initiatie dut ('Device Under Test')
    sim_speed dut (
        .clk(clk),
        .reset_n(reset_n),
        .reset(reset_speed),
        .increase(increase),
        .decrease(decrease),
        .speed(speed)
    );

    // Klok
    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // Waveform
    initial begin
        $dumpfile("tb_sim_speed.vcd");
        $dumpvars(0, tb_sim_speed);
    end

    // Watchdog
    initial begin
        #(CLK_PERIOD * 500);
        $error("TIMEOUT: testbench is niet klaargeraakt");
        $fatal(1, "TIMEOUT: testbench is niet klaargeraakt");
    end

    // Hulpfuncties
    task automatic step(input int n = 1);
        repeat (n) @(negedge clk);
    endtask

    task automatic check(input bit cond, input string msg);
        if (!cond) begin
            errors++;
            $error("[%0t] %s", $time, msg);
        end
    endtask

    // Tests
    initial begin
        // Initiële waardes
        reset_n = '0;
        reset_speed = '0;
        increase = '0;
        decrease = '0;

        step(2);
        reset_n = 1'b1;
        step(1);

        check(speed === FOUR_HZ, "reset must start at 4 Hz");
        increase = 1'b1;
        step(1);
        check(speed === EIGHT_HZ, "increase from 4 Hz");
        step(1);
        check(speed === TWENTY_HZ, "increase to 20 Hz");
        step(1);
        check(speed === TWENTY_HZ, "upper speed limit");
        increase = 1'b0;
        decrease = 1'b1;
        step(6);
        check(speed === QUARTER_HZ, "decrease to minimum");
        step(1);
        check(speed === QUARTER_HZ, "lower speed limit");
        decrease = 1'b0;
        reset_speed = 1'b1;
        step(1);
        check(speed === FOUR_HZ, "reset restores 4 Hz");

        // Einde
        if (errors == 0) begin
            $display("=== PASS ===");
            $finish;
        end
        else begin
            $fatal(1, "=== FAIL: %0d fout(en) ===", errors);
        end
    end

endmodule

`default_nettype wire
