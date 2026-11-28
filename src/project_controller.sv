`default_nettype none
`timescale 1ns / 1ps

/*
Algemene deel, deze module geschreven door Sieben
Dit is een controller voor het gehele project
*/

module project_controller (
    input logic clk,
    input logic reset_n,
    input logic next_iter,
    input logic L_idle,
    input logic manual_reset,

    /* Nog niet geÃ¯mplementeerd
    input logic resume,
    input logic pause,
    input logic reset,
    */

    input logic start_rise,
    input logic stop_rise,

    input logic seed_ready, seed_done,
    output logic preview, reseed,
    output logic L_reset,
    output logic nic_reset,
    output logic reset_speed,
    output logic running,
    output logic next_iter_busy
);

  typedef enum logic [2:0] {
    START,
    DISPLAY,
    NEXT_ITER,
    PAUSE,
    RESEED
  } state_e;

  state_e state;
  logic stop_pending, start_pending;
  assign preview = (state == START);
  assign reseed = (state == RESEED);

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) start_pending <= 1'b0;
    else if (manual_reset || state != START) start_pending <= 1'b0;
    else if (start_rise) start_pending <= 1'b1;
  end
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) stop_pending <= 1'b0;
    else if (manual_reset || state != NEXT_ITER) stop_pending <= 1'b0;
    else if (stop_rise) stop_pending <= 1'b1;
  end

  always_ff @(posedge clk or negedge reset_n) begin : next_state_logic
    if (!reset_n) begin
      state <= START;
    end else if (manual_reset) begin  // reset_n en manual reset moeten apart, anders faalt de gds
      state <= START;
    end else
      case (state)
        START: if (seed_ready && (start_rise || start_pending)) state <= DISPLAY;
        DISPLAY: begin
          if (stop_rise) begin
            state <= PAUSE;
          end else if (next_iter) begin
            state <= NEXT_ITER;
          end
        end
        NEXT_ITER: if (L_idle) begin
          if (stop_pending || stop_rise) state <= PAUSE;
          else state <= DISPLAY;
        end
        PAUSE: if (start_rise) state <= RESEED;
        RESEED: begin
          if (stop_rise) state <= PAUSE;
          else if (seed_done) state <= DISPLAY;
        end
        default: state <= START;
      endcase
  end

  always_comb begin : control_signals
    case (state)
      // default is voor START
      default:
      {L_reset, nic_reset, reset_speed, running, next_iter_busy} = {1'b1, 1'b1, 1'b1, 1'b0, 1'b0};
      DISPLAY:
      {L_reset, nic_reset, reset_speed, running, next_iter_busy} = {1'b0, 1'b0, 1'b0, 1'b1, 1'b0};
      NEXT_ITER:
      {L_reset, nic_reset, reset_speed, running, next_iter_busy} = {1'b0, 1'b0, 1'b0, 1'b1, 1'b1};
      PAUSE, RESEED:
      {L_reset, nic_reset, reset_speed, running, next_iter_busy} = {1'b1, 1'b1, 1'b0, 1'b0, 1'b0};
    endcase
  end

endmodule
