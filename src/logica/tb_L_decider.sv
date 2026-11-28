`default_nettype none
`timescale 1ns/1ps

/*
Deel Logica
Testbench for L_decider: exhaustive check of both rules against a behavioural reference.
  - torus mode:   all 256 neighbour patterns x 3 cell states (ready, firing, dying) x 2 rules
  - bounded mode: all 256 patterns x 3 states x 2 rules x 16 edge combinations (row_0, row_max, col_0, col_max)
Neighbour bits: 0=N 1=NE 2=E 3=SE 4=S 5=SW 6=W 7=NW
*/

module tb_L_decider ();

    logic clk, reset_n, cel, cel_q1, row_0, row_max, col_0, col_max;
    logic [1:0] rule_sel;
    logic [7:0] neighbours;
    mode_pkg::mode_e d_mode;
    logic L_new_cel, L_new_q1;

    int errors = 0;
    int checked = 0;

    L_decider dut (
        .clk(clk),
        .reset_n(reset_n),
        .cel(cel),
        .cel_q1(cel_q1),
        .neighbours(neighbours),
        .rule_sel(rule_sel),
        .d_mode(d_mode),
        .row_0(row_0),
        .row_max(row_max),
        .col_0(col_0),
        .col_max(col_max),
        .L_new_cel(L_new_cel),
        .L_new_q1(L_new_q1)
    );

    // Waveform
    initial begin
        $dumpfile("tb_L_decider.vcd");
        $dumpvars(0, tb_L_decider);
    end

    // Behavioural reference, written independently of the gate-level NAND netlists
    function automatic logic [1:0] ref_next(input logic q0, input logic q1, input logic [7:0] nb_in,
                                            input logic [1:0] rule, input logic bounded,
                                            input logic r0, input logic rmax, input logic c0, input logic cmax);
        logic [7:0] nb;
        int count;
        nb = nb_in;
        if (bounded) begin
            if (r0)   begin nb[0] = 0; nb[1] = 0; nb[7] = 0; end
            if (rmax) begin nb[3] = 0; nb[4] = 0; nb[5] = 0; end
            if (c0)   begin nb[5] = 0; nb[6] = 0; nb[7] = 0; end
            if (cmax) begin nb[1] = 0; nb[2] = 0; nb[3] = 0; end
        end
        if (rule == 2'b10) begin
            return {q0, q1 ^ (r0 ? q0 : nb_in[0]) ^ (rmax ? q0 : nb_in[4]) ^
                        (c0 ? q0 : nb_in[6]) ^ (cmax ? q0 : nb_in[2])};
        end else if (rule == 2'b11) begin
            return {1'b0, (nb[0] ^ nb[4]) | (nb[2] ^ nb[6])};
        end else if (rule == 2'b00) begin  // Brian's Brain, returns {q1, q0}
            count = 0;
            for (int i = 0; i < 8; i++) count += nb[i];
            if (q0) return 2'b10;                   // firing -> dying
            if (q1) return 2'b00;                   // dying  -> ready
            return {1'b0, (count == 2)};            // ready  -> firing if exactly 2
        end else begin           // organic ripple: (Q ^ N) & (W | ~SE)
            return {1'b0, (q0 ^ nb[0]) & (nb[6] | ~nb[3])};
        end
    endfunction

    task automatic run(input logic bounded, input logic [3:0] edges);
        logic [1:0] exp;
        if (bounded) d_mode = mode_pkg::BOUNDED;
        else d_mode = mode_pkg::TORUS;
        {row_0, row_max, col_0, col_max} = edges;
        for (int rule = 0; rule < 4; rule++) begin
            for (int state = 0; state < 4; state++) begin  // 0 ready, 1 firing, 2 dying
                for (int n = 0; n < 256; n++) begin
                    rule_sel = rule[1:0];
                    cel = state[0];
                    cel_q1 = state[1];
                    neighbours = n[7:0];
                    #1;
                    exp = ref_next(cel, cel_q1, neighbours, rule_sel, bounded, row_0, row_max, col_0, col_max);
                    checked++;
                    if ({L_new_q1, L_new_cel} !== exp) begin
                        errors++;
                        if (errors < 10)
                            $error("rule=%0d state=%0d nb=%b bounded=%0d edges=%b: got %b%b expected %b",
                                   rule, state, neighbours, bounded, edges, L_new_q1, L_new_cel, exp);
                    end
                end
            end
        end
    endtask

    initial begin
        clk = 0;
        reset_n = 1;
        run(1'b0, 4'b0000);
        for (int e = 0; e < 16; e++) run(1'b1, e[3:0]);

        if (errors == 0) begin
            $display("=== PASS === (%0d combinations)", checked);
            $finish;
        end
        else begin
            $fatal(1, "=== FAIL: %0d fout(en) ===", errors);
        end
    end

endmodule

`default_nettype wire
