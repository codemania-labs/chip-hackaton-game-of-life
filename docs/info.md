## Description

This Tiny Tapeout design implements two selectable cellular automata, Brian's Brain and organic ripple, on a 15 × 15 grid. The grid is displayed over 640 × 480 VGA using 32 × 32 pixel cells, centered between black side bars. A 31-bit linear-feedback shift register (LFSR) seeds the board with pseudo-random states at power-on and after a reset. The power-on seed is deterministic; the reset pattern depends on when reset is pressed.

## Try it in VGA Playground

[Open the project in VGA Playground](https://vga-playground.com/?repo=https://github.com/codemania-labs/chip-hackaton-game-of-life). The numbered `ui_in` controls are toggles: switch a button input on briefly, then off again to create a press. Keep the rule-select input at the desired level.

1. Set `ui_in[6]` to 0 for Brian's Brain or 1 for organic ripple.
2. Pulse `ui_in[5]` to start. The seeded board evolves on the VGA display.
3. Pulse `ui_in[0]` to pause and `ui_in[5]` to resume the same board. Pulse `ui_in[3]` to seed a new board and return to the stopped state; press Start again to run it.
4. Pulse `ui_in[1]` or `ui_in[2]` to change the speed. Pulse `ui_in[7]` to toggle between toroidal and bounded edges.

There is no manual cell-editing interface. Inputs are sampled and debounced, so hold a button long enough for the simulator to register it, then release it before pressing again. `ui_in[4]` enables a shortened debounce interval and accelerated updates for simulation.

## Rules

**Brian's Brain** has ready, firing and dying states. A ready cell fires when exactly two of its eight neighbors are firing. A firing cell becomes dying, and a dying cell becomes ready on the next generation. Only firing cells are displayed in white.

**Organic ripple** uses two states. Its next state is `(Q XOR N) AND (W OR NOT SE)`, where Q is the current cell and N, W and SE are its north, west and south-east neighbors. A value of 1 is shown in white. The rule selection is captured at generation boundaries.

In toroidal mode, opposite edges wrap around. In bounded mode, neighbors beyond the board are treated as inactive. Toroidal mode is the default after hardware reset.

## Pinout

| Pin | Function |
| --- | --- |
| `ui_in[0]` | Stop / pause |
| `ui_in[1]` | Increase simulation speed |
| `ui_in[2]` | Decrease simulation speed |
| `ui_in[3]` | Reset and load a new pseudo-random board |
| `ui_in[4]` | Testing mode |
| `ui_in[5]` | Start / resume |
| `ui_in[6]` | Rule select: 0 = Brian's Brain, 1 = organic ripple |
| `ui_in[7]` | Toggle bounded / toroidal edges |

The `uio` pins are unused. VGA outputs use the standard Tiny Tapeout mapping: `uo[0..2]` are R1, G1 and B1; `uo[3]` is VSYNC; `uo[4..6]` are R0, G0 and B0; and `uo[7]` is HSYNC.

## Architecture

`project_controller` coordinates start, stop, reset and generation timing. `Input` synchronizes and debounces the buttons; `sim_speed` and `next_iter_countdown` set the update rate. Stop during a generation lets it finish before pausing.

`game_of_life_ctrl` serially shifts 225 pseudo-random bits into the grid's shift register, then loads them into the display board. `register_board` holds the display board and the previous-generation shift register. `L_main` copies 225 cells and calculates their next states in two 225-cycle passes; `L_decider` selects the rule. Generation updates are scheduled during VGA vertical blanking.

The VGA modules generate the synchronization signals, map pixels to cells and display firing cells in white and other cells in black. The design runs at 25.175 MHz; available simulation rates range from 0.25 to 20 generations per second.

## External hardware

Use a Tiny Tapeout VGA Pmod connector, a VGA display and buttons or switches for the inputs. The Playground link above offers a browser-based way to explore the design.
