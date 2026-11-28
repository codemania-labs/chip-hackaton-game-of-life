`timescale 1ns / 1ps
`default_nettype none

module game_of_life_ctrl #(
    parameter bit BOUNDED_BOARD = 1'b0,  // 0 = wrap-around, 1 = dead borders
    parameter int N_CELLS       = 100    // board size: rows * cols bits
) (
    input  logic        clk,             // System clock
    input  logic        reset_n,         // Active-low hardware power-on reset
    input  logic        stop,            // External stop: 1 = freeze game, 0 = run
    input  logic        soft_reset,      // External board reset: uploads pre-computed board

    // Outputs to teammate's Game of Life block
    output logic [N_CELLS-1:0] init_grid, // N_CELLS-bit parallel random board pattern
    output logic        load_init,       // 1-cycle strobe: load init_grid into board
    output logic        running,         // 1 = game evolves, 0 = frozen (during stop or load)
    output logic        bounded_board    // Static board boundary mode
);

    logic [N_CELLS-1:0] rand_bits;
    logic        rng_en;
    logic        soft_reset_prev;
    logic        soft_reset_rise;

    typedef enum logic [1:0] {
        S_BOOT_GEN  = 2'd0,  // Extra cycle after power-on reset_n to generate first pattern
        S_UPLOAD    = 2'd1,  // Pulse load_init = 1 to upload current pattern to board
        S_PREFETCH  = 2'd2,  // Advance LFSR 1 cycle right after upload to pre-compute next board
        S_READY     = 2'd3   // LFSR frozen; game runs/stops freely until next soft_reset
    } state_t;

    state_t state;

    assign bounded_board = BOUNDED_BOARD;
    assign init_grid     = rand_bits;

    // Edge-detect external soft_reset so holding it high doesn't repeatedly reload
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            soft_reset_prev <= 1'b0;
        else
            soft_reset_prev <= soft_reset;
    end

    assign soft_reset_rise = soft_reset & ~soft_reset_prev;

    // 1. N_CELLS-Bit LFSR (advances only during S_BOOT_GEN and S_PREFETCH)
    random_bits #(.WIDTH(N_CELLS)) rng_inst (
        .clk       (clk),
        .reset_n   (reset_n),
        .enable    (rng_en),
        .rand_bits (rand_bits)
    );

    // 2. State Machine & Control Outputs
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= S_BOOT_GEN;
        end else if (soft_reset_rise) begin
            // Jump straight to S_UPLOAD because the next pattern is already pre-computed!
            state <= S_UPLOAD;
        end else begin
            case (state)
                S_BOOT_GEN: state <= S_UPLOAD;    // First pattern generated -> upload it
                S_UPLOAD:   state <= S_PREFETCH;  // Uploaded -> pre-compute next pattern
                S_PREFETCH: state <= S_READY;     // Pre-computed -> freeze LFSR & wait
                S_READY:    state <= S_READY;     // Stay here until soft_reset_rise
                default:    state <= S_BOOT_GEN;
            endcase
        end
    end

    // Combinational output decode
    always_comb begin
        rng_en    = (state == S_BOOT_GEN) || (state == S_PREFETCH);
        load_init = (state == S_UPLOAD);
        // Freeze the game whenever external stop is active or while uploading a new board
        running   = ~stop && (state != S_BOOT_GEN) && (state != S_UPLOAD);
    end

endmodule

`default_nettype wire
