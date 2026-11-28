<div align="center">

<img src="docs/banner.svg" alt="Game of Life on Silicon — a cellular automaton built in hardware" width="100%">

**Two cellular automata, from logic gates to a VGA display.**

[![Tests](../../actions/workflows/test.yaml/badge.svg)](../../actions/workflows/test.yaml)
[![GDS](../../workflows/gds/badge.svg)](../../actions)
[![Docs](../../workflows/docs/badge.svg)](../../actions)
[![FPGA](../../workflows/fpga/badge.svg)](../../actions)

[Overview](#overview) · [Controls](#controls) · [Architecture](#architecture) · [Run the tests](#run-the-tests) · [Documentation](docs/)

</div>

## Overview

This Tiny Tapeout project implements two selectable cellular automata in SystemVerilog: Brian's Brain and organic ripple. A 10 × 10 grid evolves in hardware and is rendered as a 640 × 480 VGA signal. Use the cursor to edit cells, control the simulation speed and choose how the board behaves at its edges.

| Grid | Display | Clock | Simulation speed |
|:---:|:---:|:---:|:---:|
| 10 × 10 cells | 640 × 480 VGA | 25.175 MHz | 0.25–20 generations/s |

## How it works

- **Brian's Brain:** cells cycle through ready, firing and dying states. A ready cell fires when exactly two of its eight neighbors are firing.
- **Organic ripple:** a two-state rule uses the current cell and its north, west and south-east neighbors to produce evolving patterns.
- **Edges:** choose bounded edges, where positions outside the grid are dead, or toroidal edges, where opposite edges wrap around.

## Controls

Connect buttons and a Tiny Tapeout VGA Pmod to the design. The pin assignments are defined in [`info.yaml`](info.yaml).

| Input | Function |
|:---|:---|
| `ui_in[0..3]` | Move the cursor up, down, left or right |
| `ui_in[4]` | Toggle the selected cell |
| `ui_in[5]` | Start / pause |
| `ui_in[6]` | Show / hide the cursor |
| `ui_in[7]` | Toggle bounded / toroidal edges |
| `uio_in[0..1]` | Increase / decrease simulation speed |
| `uio_in[2]` | Reset the grid |
| `uio_in[3]` | Select rule: Brian's Brain (0) / organic ripple (1) |
| `uio_in[7]` | Testing mode |

Buttons are debounced; enable the cursor to edit the grid. Testing mode is intended for simulation.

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
- **Calculation engine:** copies and updates all 100 cells in 200 calculation cycles during vertical blanking.
- **VGA:** turns the board state into pixels and synchronization signals.

See the [architecture diagrams](docs/) and [source files](src/) for the implementation. Some details in the older [project documentation](docs/info.md) describe the original Conway design and may not reflect the current rules or pinout.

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
