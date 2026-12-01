`default_nettype none
`timescale 1ns / 1ps

/*
The board uses two GF180MCU 256x8 macros as a synchronous 256x16 SRAM. It replaces register_board (two flip-flop boards) and L_main
(the cell-by-cell scan), which took most of the chip area and limited the board to 15 x 15.

Memory layout: a board row takes W = ceil(col_count / 16) words, bit c % 16 of word c / 16 is
column c (the unused top bits of the last word are 0)
  address       row * W + word: q0 of that row (firing / alive)
  address 128 + row * W + word: q1 of that row (dying in Brian's Brain, previous q0 for the wave rule)
so row_count * W must be at most 128 (42 x 42: 3 words per row, 126 words per plane).

Who uses the single SRAM port:
  1. a generation (next_iter -> L_idle), which only runs in the VGA vertical blanking time
  2. the start pattern from game_of_life_ctrl (fill_en / fill_bit / load_init)
  3. otherwise the VGA: every clock cycle it reads the q0 word of the cell being drawn, and
     cell_memory is that cell's bit one clock cycle later (vga.sv delays its in-grid signal by one
     cycle to match this read latency)

A generation goes row by row with five row buffers in flip-flops: prev (old row r-1), cur (old row
r), nxt (old row r+1), cur1 (old q1 of row r) and row0 (old row 0, which is overwritten before the
last row needs it as its south row). Per row: load nxt and cur1 (W + 1 clock cycles each: the
words are read from the last one down and shifted in from the bottom), compute the new row one
cell per clock cycle with the shared L_decider (all four rules), then write its q0 and q1 words
(2 W cycles). While computing, the buffers rotate by one column per cycle, so the cell is always
at bit 0 and its neighbours at fixed bits (col - 1 = bit col_count-1, col + 1 = bit 1; rotating
wraps the columns around for the torus). About 57 cycles per row, 2,400 for 42 x 42, well inside
the 36,000 cycles of the vertical blanking.

Start pattern: game_of_life_ctrl sends row_count * col_count bits, one per fill_en cycle, cell
k = row k / col_count, column k % col_count first. Each word is written as soon as its last cell
arrives, and the q1 words of a row are cleared while its first cells arrive.
*/

module sram_board #(
    parameter int row_count = 42,  // row_count * ceil(col_count / 16) <= 128
    parameter int col_count = 42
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
  localparam int W = (C + 15) / 16;             // SRAM words per board row
  localparam int LAST_BITS = C - 16 * (W - 1);  // cells in the last word of a row
  localparam int ROW_BITS = $clog2(R);
  localparam int COL_BITS = $clog2(C);
  localparam int K_BITS = $clog2(2 * W + 1);    // word counter: loads 0..W, writes 0..2W-1

  if (R < 3 || C < 3 || R * W > 128 || C < W + 2) begin : size_check
    $error("sram_board: the 256x16 SRAM holds at most 128 words of q0 and 128 of q1");
  end

  // ---------------------------------------------------------------- SRAM port
  logic        men, wen, ren;
  logic [7:0]  addr;
  logic [15:0] din, dout;

  // GF180 requires CEN high during reset, and holds Q during writes.
  // Liberty synthesis views omit supply ports. LibreLane connects them through PDN hooks.
  wire cen_n, write_n;
  wire [7:0] sram_addr;
  wire [15:0] sram_din;
`ifdef SIM
  // The vendor model samples controls at CLK + 100 ps. Model a 1 ns
  // clock-to-output delay on RTL drivers so it observes the pre-edge values.
  assign #1 {cen_n, write_n, sram_addr, sram_din} =
    {!reset_n || !(men && (wen || ren)), !wen, addr, din};
`else
  assign {cen_n, write_n, sram_addr, sram_din} =
    {!reset_n || !(men && (wen || ren)), !wen, addr, din};
`endif
  gf180mcu_fd_ip_sram__sram256x8m8wm1 u_sram_lo (
      .CLK(clk), .CEN(cen_n), .GWEN(write_n), .WEN(8'h00),
      .A(sram_addr), .D(sram_din[7:0]), .Q(dout[7:0])
  );
  gf180mcu_fd_ip_sram__sram256x8m8wm1 u_sram_hi (
      .CLK(clk), .CEN(cen_n), .GWEN(write_n), .WEN(8'h00),
      .A(sram_addr), .D(sram_din[15:8]), .Q(dout[15:8])
  );

  // address of word `word` of a row, in the q0 (q1 = 0) or q1 (q1 = 1) half
  function automatic logic [7:0] word_addr(input logic q1, input logic [31:0] row,
                                           input logic [31:0] word);
    word_addr = {q1, 7'(row * W + word)};
  endfunction

  // ---------------------------------------------------------------- generation engine
  typedef enum logic [1:0] {
    S_IDLE,
    S_LOAD,     // read the W words of a row into the buffer `target`
    S_COMPUTE,  // C cycles: one cell per cycle
    S_WRITE     // 2 W cycles: the new q0 words, then the new q1 words of row r
  } state_e;

  typedef enum logic [1:0] {
    T_PREV,  // old row R-1 (north of row 0), at the start of a generation
    T_CUR,   // old row 0 (also kept in row0), at the start of a generation
    T_NXT,   // old row r+1
    T_CUR1   // old q1 of row r
  } target_e;

  state_e state;
  target_e target;
  logic [ROW_BITS-1:0] r;
  logic [COL_BITS-1:0] c;
  logic [K_BITS-1:0] k;
  logic [C-1:0] prev, cur, nxt, cur1, row0, nq0, nq1;
  logic [16*W-1:0] nq0_words, nq1_words;
  mode_pkg::mode_e mode_q;  // one mode for the whole generation
  logic new_cel, new_q1;
  logic [7:0] neighbours;
  logic [ROW_BITS-1:0] load_row;
  logic load_q1;
  logic last_row;

  assign L_idle = (state == S_IDLE);
  assign last_row = (r == ROW_BITS'(R - 1));
  assign nq0_words = (16 * W)'(nq0);
  assign nq1_words = (16 * W)'(nq1);

  always_comb begin
    load_q1 = 1'b0;
    case (target)
      T_PREV:  load_row = ROW_BITS'(R - 1);
      T_CUR:   load_row = '0;
      T_NXT:   load_row = r + 1'b1;
      default: begin  // T_CUR1
        load_row = r;
        load_q1 = 1'b1;
      end
    endcase
  end

  // bit order 0=N 1=NE 2=E 3=SE 4=S 5=SW 6=W 7=NW (N = row - 1, W = col - 1), as L_decider expects
  assign neighbours = {prev[C-1], cur[C-1], nxt[C-1], nxt[0], nxt[1], cur[1], prev[1], prev[0]};

  L_decider u_L_decider (
      .cel(cur[0]),
      .cel_q1(cur1[0]),
      .neighbours(neighbours),
      .rule_sel(rule_sel),
      .d_mode(mode_q),
      .row_max(last_row),
      .row_0(r == '0),
      .col_max(c == COL_BITS'(C - 1)),
      .col_0(c == '0),
      .L_new_cel(new_cel),
      .L_new_q1(new_q1)
  );

  function automatic logic [C-1:0] rotate(input logic [C-1:0] x);  // column c+1 moves to bit 0
    rotate = {x[0], x[C-1:1]};
  endfunction

  // words arrive from the last one down: shift the buffer up by 16 and put the word at the bottom
  // (the unused top bits of the last word fall off the top)
  function automatic logic [C-1:0] shift_in(input logic [C-1:0] x, input logic [15:0] word);
    shift_in = C'({x, word});
  endfunction

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      state <= S_IDLE;
      target <= T_PREV;
      r <= '0;
      c <= '0;
      k <= '0;
      {prev, cur, nxt, cur1, row0, nq0, nq1} <= '0;
      mode_q <= mode_pkg::TORUS;
    end else if (L_reset) begin
      state <= S_IDLE;
    end else begin
      case (state)
        S_IDLE: if (next_iter) begin
          state <= S_LOAD;
          target <= T_PREV;
          k <= '0;
          r <= '0;
          mode_q <= mode;
        end
        S_LOAD: begin
          if (k != '0) begin  // the word read in the previous cycle
            case (target)
              T_PREV: prev <= shift_in(prev, dout);
              T_CUR: begin
                cur <= shift_in(cur, dout);
                row0 <= shift_in(row0, dout);
              end
              T_NXT: nxt <= shift_in(nxt, dout);
              default: cur1 <= shift_in(cur1, dout);
            endcase
          end
          if (k == K_BITS'(W)) begin
            k <= '0;
            case (target)
              T_PREV: target <= T_CUR;
              T_CUR: target <= T_NXT;  // row 1, never the last row (R >= 3)
              T_NXT: target <= T_CUR1;
              default: begin
                c <= '0;
                state <= S_COMPUTE;
              end
            endcase
          end else begin
            k <= k + 1'b1;
          end
        end
        S_COMPUTE: begin
          nq0 <= {new_cel, nq0[C-1:1]};  // after C cells, column 0 is at bit 0
          nq1 <= {new_q1, nq1[C-1:1]};
          prev <= rotate(prev);
          cur <= rotate(cur);
          nxt <= rotate(nxt);
          cur1 <= rotate(cur1);
          c <= c + 1'b1;
          if (c == COL_BITS'(C - 1)) begin  // C rotations: buffers back in place
            k <= '0;
            state <= S_WRITE;
          end
        end
        default: begin  // S_WRITE
          if (k == K_BITS'(2 * W - 1)) begin
            k <= '0;
            if (last_row) begin
              state <= S_IDLE;
            end else begin
              prev <= cur;
              cur <= nxt;
              r <= r + 1'b1;
              state <= S_LOAD;
              if (r + 1'b1 == ROW_BITS'(R - 1)) begin  // the last row's south row is old row 0
                nxt <= row0;
                target <= T_CUR1;
              end else begin
                target <= T_NXT;
              end
            end
          end else begin
            k <= k + 1'b1;
          end
        end
      endcase
    end
  end

  // ---------------------------------------------------------------- start pattern
  logic [COL_BITS-1:0] fill_col;
  logic [ROW_BITS-1:0] fill_row;
  logic [14:0]         fill_word;  // the cells of the current word so far (newest at the top)
  logic [15:0]         fill_new;   // ... including fill_bit
  logic                fill_go, fill_wr_q0, fill_wr_q1;

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      fill_col <= '0;
      fill_row <= '0;
      fill_word <= '0;
    end else if (clear_fill || load_init) begin
      fill_col <= '0;
      fill_row <= '0;
    end else if (fill_en) begin
      fill_word <= fill_new[15:1];
      if (fill_col == COL_BITS'(C - 1)) begin
        fill_col <= '0;
        fill_row <= fill_row + 1'b1;
      end else begin
        fill_col <= fill_col + 1'b1;
      end
    end
  end

  assign fill_new = {fill_bit, fill_word};
  assign fill_go = fill_en && !clear_fill;
  // write a q0 word when its last cell arrives
  assign fill_wr_q0 = fill_go && (32'(fill_col) % 16 == 15 || fill_col == COL_BITS'(C - 1));
  // clear the q1 words of the row while its cells 1..W arrive (never a q0 write: C >= W + 2)
  assign fill_wr_q1 = fill_go && fill_col != '0 && 32'(fill_col) <= W;

  // ---------------------------------------------------------------- port arbitration
  always_comb begin
    men = 1'b0;
    wen = 1'b0;
    ren = 1'b0;
    addr = '0;
    din = '0;
    case (state)
      S_LOAD: if (k != K_BITS'(W)) begin
        men = 1'b1;
        ren = 1'b1;
        addr = word_addr(load_q1, 32'(load_row), 32'(W - 1) - 32'(k));
      end
      S_WRITE: begin
        men = 1'b1;
        wen = 1'b1;
        if (32'(k) < W) begin
          addr = word_addr(1'b0, 32'(r), 32'(k));
          din = nq0_words[16*k +: 16];
        end else begin
          addr = word_addr(1'b1, 32'(r), 32'(k) - W);
          din = nq1_words[16*(32'(k)-W) +: 16];
        end
      end
      S_COMPUTE: ;
      default: begin  // S_IDLE: start pattern, otherwise the VGA
        men = 1'b1;
        if (fill_wr_q0) begin
          wen = 1'b1;
          addr = word_addr(1'b0, 32'(fill_row), 32'(fill_col) / 16);
          // the last word of a row has only LAST_BITS cells: move them down to bit 0
          din = (fill_col == COL_BITS'(C - 1)) ? fill_new >> (16 - LAST_BITS) : fill_new;
        end else if (fill_wr_q1) begin
          wen = 1'b1;
          addr = word_addr(1'b1, 32'(fill_row), 32'(fill_col) - 1);
        end else begin
          ren = 1'b1;
          addr = word_addr(1'b0, 32'(vga_row), 32'(vga_col) / 16);
        end
      end
    endcase
  end

  // ---------------------------------------------------------------- VGA read data
  logic [3:0] vga_bit_q;
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) vga_bit_q <= '0;
    else vga_bit_q <= 4'(32'(vga_col) % 16);
  end
  assign cell_memory = dout[vga_bit_q];

endmodule

`default_nettype wire
