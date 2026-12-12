<h1 align="center">FPGA Sequence Detector</h1>

<p align="center">
  <b>A button-sequence lock in VHDL for the Digilent Nexys Video board: enter 4 2 2 3 1 and the LEDs flash, miss it ten times and it locks.</b>
</p>

<p align="center">
  <a href="https://github.com/IyadZuberi/FPGA_Sequence_Detector/actions/workflows/tests.yml"><img alt="Tests" src="https://github.com/IyadZuberi/FPGA_Sequence_Detector/actions/workflows/tests.yml/badge.svg"></a>
  <img alt="VHDL" src="https://img.shields.io/badge/HDL-VHDL-5E35B1">
  <img alt="Artix-7" src="https://img.shields.io/badge/FPGA-Artix--7%20XC7A200T-red">
  <img alt="Vivado" src="https://img.shields.io/badge/toolchain-Vivado%202018.2-blue">
  <img alt="Simulation" src="https://img.shields.io/badge/sim-GHDL-informational">
  <img alt="Licence MIT" src="https://img.shields.io/badge/licence-MIT-green">
</p>

<p align="center">
  <img src="docs/images/board_match.jpg" width="700" alt="Nexys Video board with all LEDs lit after entering 4 2 2 3 1">
</p>

---

## Table of contents
- [What it does](#what-it-does)
- [Photos](#photos)
- [How it behaves](#how-it-behaves)
- [How it works](#how-it-works)
- [Results](#results)
- [Getting started](#getting-started)
- [Project structure](#project-structure)
- [Tech stack](#tech-stack)
- [Roadmap](#roadmap)
- [Team](#team)
- [Licence](#licence)

---

## What it does

A button-sequence lock written in VHDL for the Digilent **Nexys Video** board (Artix-7 XC7A200T). The four direction buttons enter the symbols 1 to 4, the centre button initialises, and the eight LEDs show the result. Enter **4 2 2 3 1** within the first ten symbols and the LEDs flash. Enter ten symbols without it and the system locks with the pattern `10101010` until the centre button is pressed.

## Photos

| Match: all eight LEDs flash | Lock: `10101010` |
|---|---|
| ![All LEDs lit after 4 2 2 3 1](docs/images/board_match.jpg) | ![LD7, LD5, LD3 and LD1 lit](docs/images/board_locked.jpg) |

*Photos of the design running on the Nexys Video. Left: the sequence was entered and the LEDs are in the lit half of the flash. Right: ten symbols without a match, so LD7, LD5, LD3 and LD1 stay on.*

An individual embedded-systems project. It covers a state machine, a clock divider, button debouncing, Vivado synthesis and implementation, and a power estimate. The design was programmed onto the board and tested with the real buttons and LEDs.

## How it behaves
| You do | The board does |
|---|---|
| Press **BTNC** | Clears everything and starts a new attempt |
| Press **BTNU / BTND / BTNL / BTNR** | Enters the symbol **1 / 2 / 3 / 4** |
| Enter **4 2 2 3 1** anywhere in the first ten symbols (for example `2 4 1 2 3 4 2 2 3 1`) | All eight LEDs flash at about 1 Hz and stay flashing until BTNC |
| Enter ten symbols without the sequence | LEDs show `10101010` and ignore the buttons until BTNC |
| Hold a button down, or press it quickly | Still counts as one symbol |

## How it works
```mermaid
flowchart LR
    CLK[100 MHz clock] --> DIV[Clock_Divider<br/>100 Hz]
    BTN[5 push buttons] --> DEB[Debouncer<br/>one pulse per press]
    DIV -->|slow clock| DEB
    DIV -->|slow clock| FSM
    DEB --> ENC[Symbol encoder<br/>U=1 D=2 L=3 R=4]
    ENC --> FSM[Sequence_FSM<br/>match / lock]
    DEB -->|BTNC| FSM
    FSM --> LED[LED patterns<br/>flash / 10101010]
    DIV -->|slow clock| LED
```

- **Clock_Divider** turns the 100 MHz clock into a 100 Hz clock. Button presses last tens of milliseconds, so the rest of the design runs at a pace that suits them.
- **Debouncer** samples all five buttons on the slow clock and outputs a one-clock pulse on each 0 to 1 change. Contact bounce is much shorter than one 10 ms sample, so a press gives one pulse however long it is held.
- **Sequence_FSM** is a state machine with one state per step of the sequence (`S_IDLE`, `S_4`, `S_42`, `S_422`, `S_4223`) plus `S_MATCH` and `S_LOCKED`. It also counts symbols up to ten. See [docs/design.md](docs/design.md).
- **Sequence_Detector** wires them together, encodes the symbols and drives the LEDs.

## Results
From the Vivado 2018.2 implementation reports for the XC7A200T-1:

| | |
|---|---|
| Logic | 42 LUTs, 46 flip-flops (0.03% and 0.02% of the device) |
| Timing at 100 MHz | worst setup slack +5.786 ns, worst hold slack +0.263 ns, no failing endpoints |
| Power (Vivado estimate) | 0.136 W total: 0.134 W device static, 0.001 W dynamic. Confidence is low because no switching-activity file was supplied. |
| Junction temperature | 25.4 °C |

![Vivado power summary](docs/images/vivado_power.png)

### Simulation
Vivado behavioural simulation of the design, with the button inputs at the top and the FSM outputs and LEDs below.

![Correct sequence 4 2 2 3 1: match_found goes high and the LEDs start to flash](docs/images/vivado_sim_match.png)
*Entering 4 2 2 3 1 after initialising: one `symbol_valid` pulse per press, then `match_found` latches and `blink_count` starts counting.*

![Ten wrong symbols: locked goes high and the LEDs show aa](docs/images/vivado_sim_lock.png)
*Ten symbols without the sequence: `locked` goes high and `led` becomes `aa` (10101010).*

The other two cases, the sequence completing exactly on the tenth symbol and unlocking and then matching, are in [docs/design.md](docs/design.md).

## Getting started

### Run the tests
The testbenches check the design by simulation. They need [GHDL](https://github.com/ghdl/ghdl) (developed with GHDL 6.0):

```
sh sim/run_tests.sh
```

- `sim/tb_sequence_detector.vhd` drives the buttons of the whole design and checks the LEDs: the sequence right after initialise and on the tenth symbol, locking after ten, unlocking, overlapping starts such as `4 4 2 2 3 1`, near misses, initialise in the middle of a sequence, long and short presses, and contact bounce. 95 checks.
- `sim/tb_units.vhd` checks the clock divider period and the debouncer on their own.

The slow clock is sped up in simulation with generics (`CLK_DIVISOR`, `BLINK_TICKS`); their defaults are the values used on the board.

### Build for the board
With Vivado installed:

```
vivado -mode batch -source scripts/build.tcl
```

This creates the project, runs synthesis and implementation, writes the bitstream and saves utilisation, timing and power reports under `build/vivado`. The pin assignments are in [constraints/Nexys_Video.xdc](constraints/Nexys_Video.xdc). To regenerate the waveform pictures, see `scripts/make_waveforms.py`.

## Project structure
```
rtl/            Clock_Divider, Debouncer, Sequence_FSM, Sequence_Detector (top level)
sim/            self-checking testbenches and the GHDL runner
constraints/    pin assignments and clock constraint for the Nexys Video
scripts/        Vivado build script, waveform plotting
docs/           design notes and pictures
```

## Tech stack

| Layer | Choice |
|---|---|
| Language | VHDL |
| Board | Digilent Nexys Video (Artix-7 XC7A200T) |
| Synthesis and implementation | Vivado 2018.2, scripted with `scripts/build.tcl` |
| Simulation | GHDL, self-checking testbenches |
| CI | GitHub Actions |

## Roadmap

- [x] State machine, clock divider and debouncer
- [x] Self-checking testbenches and CI
- [x] Programmed onto the board and tested with the real buttons and LEDs
- [ ] Switching-activity file for a higher-confidence power estimate (the current one is low confidence)
- [ ] Make the sequence configurable instead of fixed to `4 2 2 3 1`

## Team

Built by [@IyadZuberi](https://github.com/IyadZuberi).

## Licence
MIT. See [LICENSE](LICENSE).
