## Description

A Tiny Tapeout implementation of Brian's Brain and Organic Ripple with a 10 × 10 grid and 640 × 480 VGA output. Cells are 64 × 48 pixels. A 23-bit LFSR fills all 100 cells with pseudo-random live or dead states. After reset the grid is empty. Start fills the board during vertical blanking before the simulation begins. Stop holds the board after the current generation. The next Start draws a fresh grid before evolving it.

## Controls

All controls use dedicated inputs. Buttons are debounced; `testing` is a simulation-only input that shortens the debounce interval and, at the default speed, advances the game once per frame.

| Pin | Function |
| --- | --- |
| ui_in[0] | Stop / pause |
| ui_in[1] | Increase simulation speed |
| ui_in[2] | Decrease simulation speed |
| ui_in[3] | Reset the grid |
| ui_in[4] | Testing mode |
| ui_in[5] | Start / restart with a fresh grid after Stop |
| ui_in[6] | Rule select: 0 for Brain, 1 for Ripple |
| ui_in[7] | Toggle bounded / torus edges |

The `uio` pins are unused. Pressing Stop during a generation finishes that generation before pausing. Reset clears the grid. The next fill waits for Start.

## Architecture

`project_controller` controls the simulation state. `project_datapath` connects input, timing, VGA, grid memory and the calculation engine. `register_board` stores the current grid and a shifted copy of the previous generation. `L_main` copies all 100 cells then computes their next states: a generation requires 200 calculation cycles. Brain makes a ready cell fire when exactly two neighbours are firing. Firing cells become refractory for one generation, then return to the ready state. Ripple uses the current cell and its north, west and southeast neighbours. Bounded mode treats cells outside the grid as dead, while torus mode wraps around the edges. Rule selection stays fixed for each generation. Computation and random fills take place during vertical blanking.

VGA displays live cells in white and dead cells in black. The design uses a 25.175 MHz clock and outputs the standard Tiny Tapeout VGA signal mapping. Simulation speeds range from 0.25 to 20 generations per second.

## External hardware

A Tiny Tapeout VGA Pmod connector and buttons are required.
