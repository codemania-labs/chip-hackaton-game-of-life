<div align="center">

<img src="docs/banner.svg" alt="Game of Life on Silicon — a cellular automaton built in hardware" width="100%">

**Four cellular automata, from logic gates to a VGA display.**

[![Tests](../../actions/workflows/test.yaml/badge.svg)](../../actions/workflows/test.yaml)
[![GDS](../../workflows/gds/badge.svg)](../../actions)
[![Docs](../../workflows/docs/badge.svg)](../../actions)
[![FPGA](../../workflows/fpga/badge.svg)](../../actions)

[Try it online](#try-it-online) · [Overview](#overview) · [Controls](#controls) · [Architecture](#architecture) · [Run the tests](#run-the-tests) · [Documentation](docs/)

</div>

## Overview

This Tiny Tapeout project implements four selectable cellular automata in SystemVerilog: Brian's Brain, organic ripple, a reflecting wave and cross XOR. A 15 × 15 grid evolves in hardware and is rendered as a 640 × 480 VGA signal. The board is seeded with pseudo-random cells at power-on and reset.

| Grid | Display | Clock | Simulation speed |
|:---:|:---:|:---:|:---:|
| 15 × 15 cells | 640 × 480 VGA | 25.175 MHz | 0.25–20 generations/s |

## Try it online

[**▶ Open VGA Playground**](https://vga-playground.com/?repo=https://github.com/codemania-labs/chip-hackaton-game-of-life)

Select a rule using `{ui_in[4], ui_in[6]}`: `00` Brian, `01` ripple, `10` wave, `11` cross XOR. Pulse `ui_in[5]` to start; pulse `ui_in[0]` to pause. Pulse `ui_in[3]` for a new seeded board. For detailed controls, see [the guide](docs/info.md#try-it-in-vga-playground).

![Animated reference-model preview of Brian's Brain and organic ripple](docs/automata-preview.gif)

*Illustrative animation generated from the repository's Python reference model, using the same starting pattern for both rules. Open Playground above to run the actual design.*

## How it works

- **Brian's Brain:** cells cycle through ready, firing and dying states. A ready cell fires when exactly two of its eight neighbors are firing.
- **Organic ripple:** a two-state rule uses the current cell and its north, west and south-east neighbors to produce evolving patterns.
- **Reflecting wave:** XORs the four cardinal neighbors and the previous cell state; walls reflect the wave.
- **Cross XOR:** `(N XOR S) OR (E XOR W)`.
- **Edges:** choose bounded edges, where positions outside the grid are dead, or toroidal edges, where opposite edges wrap around.

## Controls

Connect buttons and a Tiny Tapeout VGA Pmod to the design. The pin assignments are defined in [`info.yaml`](info.yaml).

| Input | Function |
|:---|:---|
| ui_in[0] | Stop / pause |
| ui_in[1] | Increase simulation speed |
| ui_in[2] | Decrease simulation speed |
| ui_in[3] | Reset and seed a new board |
| ui_in[4] | Rule select bit 1 |
| ui_in[5] | Start / resume |
| ui_in[6] | Rule select bit 0 |
| ui_in[7] | Toggle bounded / torus edges |

Buttons are debounced. The initial simulation speed is 4 generations/s (in simulated time). Change the selector while paused and let both switches settle before starting. Simulation benches enable accelerated timing through the `TESTING` parameter.

## Architecture

```text
Buttons ──► Input conditioning ──► Controller
                                      │
                                      ▼
                              Calculation engine ◄──► Grid registers
                                      │                      │
                                      └──────────────────────┤
                                                             ▼
                                                      VGA output
```

- **Controller:** coordinates simulation state and timing.
- **Grid registers:** hold the current board and a copy of the previous generation.
- **Calculation engine:** copies and updates all 225 cells in two 225-cycle passes during vertical blanking.
- **VGA:** turns the board state into pixels and synchronization signals.

See the [architecture diagrams](docs/) and [source files](src/) for the implementation. See the [project documentation](docs/info.md) for the current pinout.

## Run the tests

The tests use Python, [cocotb](https://www.cocotb.org/) and Icarus Verilog. With `make`, Python and Icarus Verilog installed:

```sh
python -m pip install -r test/requirements.txt
cd test
make
```

To run the same focused suites used in CI from the repository root:

```sh
make -C src/logica simulate_all
make -C src/logica simulate_L_main
make -C src/vga cocotb_all
make -C src simulate_sim_speed simulate_next_iter_countdown simulate_project_controller
```

See [test/README.md](test/README.md) for waveform and gate-level simulation notes and [the test workflow](.github/workflows/test.yaml) for the CI setup.

## Explore the repository

| Path | Contents |
|:---|:---|
| [`src/`](src/) | SystemVerilog design and module-level tests |
| [`test/`](test/) | Top-level cocotb testbench and reference model |
| [`docs/`](docs/) | Project documentation and architecture diagrams |
| [`info.yaml`](info.yaml) | Tiny Tapeout project metadata and pinout |

## Credits & license

Created by Mathias Van Nuland, Sander Vanlessen and Sieben De Witte. Built for [Tiny Tapeout](https://tinytapeout.com/).

Released under the [Apache License 2.0](LICENSE).
