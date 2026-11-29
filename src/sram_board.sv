`default_nettype none
`timescale 1ns / 1ps

/*
The board, stored in an IHP SG13G2 SRAM macro (RM_IHPSG13_1P_64x16_c2: 64 words x 16 bits, one port,
synchronous read). It replaces register_board (two flip-flop boards) and L_main (the cell-by-cell
scan), which took most of the chip area.

Memory layout: one 16-bit word per board row, bit c = column c (bits above col_count unused)
  address {0, row}: q0 of that row (firing / alive)
  address {1, row}: q1 of that row (dying in Brian's Brain, previous q0 for the wave rule)

Who uses the single SRAM port:
  1. a generation (next_iter -> L_idle), which only runs in the VGA vertical blanking time
  2. the start pattern from game_of_life_ctrl (fill_en / fill_bit / load_init)
  3. otherwise the VGA: every clock cycle it reads the q0 word of the row being drawn, and
     cell_memory is bit col of that word one clock cycle later (vga.sv delays its in-grid signal by
     one cycle to match this read latency)

A generation goes row by row, 20 clock cycles per row (about 300 for 15 x 15), with four row
buffers in flip-flops: prev (old row r-1), cur (old row r), nxt (old row r+1) and cur1 (old q1 of
row r). Row r is computed one cell per clock cycle with the shared L_decider (all four rules),
while the buffers rotate by one column per cycle, so the cell is always at bit 0 and its
neighbours at fixed bits (col - 1 = bit col_count-1, col + 1 = bit 1; rotating wraps the columns
around for the torus). The new row is then written back, and the buffers move down one row. Old row
0 is kept in row0 because it is overwritten before the last row needs it as its south row.

Start pattern: game_of_life_ctrl sends row_count * col_count bits, one per fill_en cycle, cell
k = row k / col_count, column k % col_count first (the same order as the old board1 fill). Each
full row is written to its q0 word, and its q1 word is cleared on the next cycle (the last one on
load_init).
*/

module sram_board #(
    parameter int row_count = 15,  // 3 .. 32 rows
    parameter int col_count = 15   // 3 .. 16 columns (one 16-bit word per row)
) (
    input logic clk,
    input logic reset_n,

    // generation (project_controller / project_datapath)
    input  logic L_reset,                // stop a generation and go idle
    input  logic next_iter,              // start a generation; done when L_idle is high again
    input  mode_pkg::mode_e mode,        // TORUS or BOUNDED
    input  logic [1:0] rule_sel,         // 00 Brain, 01 ripple, 10 wave, 11 cross XOR
    output logic L_idle,

    // start pattern (game_of_life_ctrl)
    input logic clear_fill,              // manual reset: a new start pattern begins
    input logic fill_en,                 // fill_bit is the next cell of the start pattern
    input logic fill_bit,
    input logic load_init,               // start pattern complete

    // VGA
    input  logic [$clog2(row_count)-1:0] vga_row,
    input  logic [$clog2(col_count)-1:0] vga_col,
    output logic cell_memory             // q0 of (vga_row, vga_col) from the previous clock cycle
);

  localparam int R = row_count;
  localparam int C = col_count;
  localparam int ROW_BITS = $clog2(R);
  localparam int COL_BITS = $clog2(C);

  if (C < 3 || C > 16 || R < 3 || R > 32) begin : size_check
    $error("sram_board: the 64x16 SRAM holds 3..32 rows of 3..16 columns");
  end

  // ---------------------------------------------------------------- SRAM port
  logic        men, wen, ren;
  logic [5:0]  addr;
  logic [15:0] din, dout;

  RM_IHPSG13_1P_64x16_c2 u_sram (
      .A_CLK (clk),
      .A_MEN (men),
      .A_WEN (wen),
      .A_REN (ren),
      .A_ADDR(addr),
      .A_DIN (din),
      .A_DLY (1'b1),
      .A_DOUT(dout)
  );

  function automatic logic [5:0] q0_addr(input logic [ROW_BITS-1:0] row);
    q0_addr = 6'(row);
  endfunction
  function automatic logic [5:0] q1_addr(input logic [ROW_BITS-1:0] row);
    q1_addr = 6'(row) | 6'd32;
  endfunction

  // ---------------------------------------------------------------- generation engine
  typedef enum logic [3:0] {
    S_IDLE,
    S_RD_LAST,  // read old row R-1 (north of row 0)
    S_RD_ROW0,  // prev <= row R-1, read row 0
    S_RD_ROW1,  // cur <= row 0, read row 1
    S_CAP_NXT,  // nxt <= row r+1, read q1 of row r
    S_LOAD_Q1,  // cur1 <= q1 of row r
    S_COMPUTE,  // C cycles: one cell per cycle
    S_WR_Q0,    // write new q0 of row r
    S_WR_Q1,    // write new q1 of row r, move down one row
    S_RD_NXT    // read row r+1
  } state_e;

  state_e state;
  logic [ROW_BITS-1:0] r;
  logic [COL_BITS-1:0] c;
  logic [C-1:0] prev, cur, nxt, cur1, row0, nq0, nq1;
  mode_pkg::mode_e mode_q;  // one mode for the whole generation
  logic new_cel, new_q1;
  logic [7:0] neighbours;

  assign L_idle = (state == S_IDLE);

  // bit order 0=N 1=NE 2=E 3=SE 4=S 5=SW 6=W 7=NW (N = row - 1, W = col - 1), as L_decider expects
  assign neighbours = {prev[C-1], cur[C-1], nxt[C-1], nxt[0], nxt[1], cur[1], prev[1], prev[0]};

  L_decider u_L_decider (
      .clk(clk),
      .reset_n(reset_n),
      .cel(cur[0]),
      .cel_q1(cur1[0]),
      .neighbours(neighbours),
      .rule_sel(rule_sel),
      .d_mode(mode_q),
      .row_max(r == ROW_BITS'(R - 1)),
      .row_0(r == '0),
      .col_max(c == COL_BITS'(C - 1)),
      .col_0(c == '0),
      .L_new_cel(new_cel),
      .L_new_q1(new_q1)
  );

  function automatic logic [C-1:0] rotate(input logic [C-1:0] x);  // column c+1 moves to bit 0
    rotate = {x[0], x[C-1:1]};
  endfunction

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      state <= S_IDLE;
      r <= '0;
      c <= '0;
      {prev, cur, nxt, cur1, row0, nq0, nq1} <= '0;
      mode_q <= mode_pkg::TORUS;
    end else if (L_reset) begin
      state <= S_IDLE;
    end else begin
      case (state)
        S_IDLE: if (next_iter) begin
          state <= S_RD_LAST;
          r <= '0;
          mode_q <= mode;
        end
        S_RD_LAST: state <= S_RD_ROW0;
        S_RD_ROW0: begin
          prev <= dout[C-1:0];
          state <= S_RD_ROW1;
        end
        S_RD_ROW1: begin
          cur <= dout[C-1:0];
          row0 <= dout[C-1:0];
          state <= S_CAP_NXT;
        end
        S_CAP_NXT: begin
          nxt <= (r == ROW_BITS'(R - 1)) ? row0 : dout[C-1:0];
          state <= S_LOAD_Q1;
        end
        S_LOAD_Q1: begin
          cur1 <= dout[C-1:0];
          c <= '0;
          state <= S_COMPUTE;
        end
        S_COMPUTE: begin
          nq0 <= {new_cel, nq0[C-1:1]};  // after C cells, column 0 is at bit 0
          nq1 <= {new_q1, nq1[C-1:1]};
          prev <= rotate(prev);
          cur <= rotate(cur);
          nxt <= rotate(nxt);
          cur1 <= rotate(cur1);
          c <= c + 1'b1;
          if (c == COL_BITS'(C - 1)) state <= S_WR_Q0;  // C rotations: buffers back in place
        end
        S_WR_Q0: state <= S_WR_Q1;
        S_WR_Q1: begin
          if (r == ROW_BITS'(R - 1)) begin
            state <= S_IDLE;
          end else begin
            prev <= cur;
            cur <= nxt;
            r <= r + 1'b1;
            state <= S_RD_NXT;
          end
        end
        S_RD_NXT: state <= S_CAP_NXT;
        default: state <= S_IDLE;
      endcase
    end
  end

  // ---------------------------------------------------------------- start pattern
  logic [COL_BITS-1:0] fill_col;
  logic [ROW_BITS:0]   fill_row;  // one extra bit: it counts up to R
  logic [C-2:0]        fill_buf;  // the first C-1 cells of the row being sent
  logic                fill_wr_q0, fill_wr_q1;
  logic [5:0]          fill_addr;

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      fill_col <= '0;
      fill_row <= '0;
      fill_buf <= '0;
    end else if (clear_fill || load_init) begin
      fill_col <= '0;
      fill_row <= '0;
    end else if (fill_en) begin
      fill_buf <= {fill_bit, fill_buf[C-2:1]};
      if (fill_col == COL_BITS'(C - 1)) begin
        fill_col <= '0;
        fill_row <= fill_row + 1'b1;
      end else begin
        fill_col <= fill_col + 1'b1;
      end
    end
  end

  always_comb begin
    fill_wr_q0 = fill_en && !clear_fill && (fill_col == COL_BITS'(C - 1));  // last cell of a row
    fill_wr_q1 = load_init || (fill_en && !clear_fill && fill_col == '0 && fill_row != '0);
    if (fill_wr_q0) fill_addr = q0_addr(fill_row[ROW_BITS-1:0]);
    else if (load_init) fill_addr = q1_addr(ROW_BITS'(R - 1));
    else fill_addr = q1_addr(fill_row[ROW_BITS-1:0] - 1'b1);
  end

  // ---------------------------------------------------------------- port arbitration
  always_comb begin
    men = 1'b0;
    wen = 1'b0;
    ren = 1'b0;
    addr = '0;
    din = '0;
    if (state != S_IDLE) begin
      case (state)
        S_RD_LAST: begin men = 1'b1; ren = 1'b1; addr = q0_addr(ROW_BITS'(R - 1)); end
        S_RD_ROW0: begin men = 1'b1; ren = 1'b1; addr = q0_addr('0); end
        S_RD_ROW1: begin men = 1'b1; ren = 1'b1; addr = q0_addr(ROW_BITS'(1)); end
        S_CAP_NXT: begin men = 1'b1; ren = 1'b1; addr = q1_addr(r); end
        S_WR_Q0:   begin men = 1'b1; wen = 1'b1; addr = q0_addr(r); din = 16'(nq0); end
        S_WR_Q1:   begin men = 1'b1; wen = 1'b1; addr = q1_addr(r); din = 16'(nq1); end
        S_RD_NXT: if (r != ROW_BITS'(R - 1)) begin
          men = 1'b1; ren = 1'b1; addr = q0_addr(r + 1'b1);
        end
        default: ;
      endcase
    end else if (fill_wr_q0 || fill_wr_q1) begin
      men = 1'b1;
      wen = 1'b1;
      addr = fill_addr;
      din = fill_wr_q0 ? 16'({fill_bit, fill_buf}) : 16'b0;
    end else begin  // VGA: read the row being drawn
      men = 1'b1;
      ren = 1'b1;
      addr = q0_addr(vga_row);
    end
  end

  // ---------------------------------------------------------------- VGA read data
  logic [COL_BITS-1:0] vga_col_q;
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) vga_col_q <= '0;
    else vga_col_q <= vga_col;
  end
  assign cell_memory = dout[vga_col_q];

endmodule

`default_nettype wire
