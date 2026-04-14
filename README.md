# SPI Master Controller — UVM Testbench

A production-style UVM verification environment for a parameterized SPI Master
controller. Tests full-duplex serial communication including loopback verification,
corner-case data patterns, and back-to-back transfers.

---

## Block Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                        UVM Environment                          │
│                                                                 │
│  ┌─────────────┐   TLM    ┌──────────────┐   start/tx_data    │
│  │  Sequencer  │ ───────► │    Driver    │ ──────────────────► │
│  │             │          │  (loopback:  │                     │
│  └─────────────┘          │  MOSI→MISO) │ ◄── miso feedback  │
│                            └──────────────┘                     │
│                                                    │            │
│  ┌─────────────┐          ┌──────────────┐   ┌──────────────┐  │
│  │ Scoreboard  │ ◄─────── │   Monitor    │ ◄─│  DUT         │  │
│  │ (loopback   │   TLM    │  (captures   │   │  spi_master  │  │
│  │  check)     │          │   on done)   │   └──────────────┘  │
│  └─────────────┘          └──────────────┘         │            │
│                                               ┌─────┴──────┐   │
│                                               │  spi_sva   │   │
│                                               │ assertions │   │
│                                               │ covergroup │   │
│                                               └────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

### SPI Timing (Mode 0 — CPOL=0, CPHA=0)

```
CS_N  ‾‾‾|_________________________________|‾‾‾
SCLK  ______|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|‾|_|___
MOSI  ????  D7  D6  D5  D4  D3  D2  D1  D0 ???
MISO  ????  D7  D6  D5  D4  D3  D2  D1  D0 ???  (loopback)
```

---

## Project Structure

```
spi_master_uvm/
├── rtl/
│   └── spi_master.sv          # SPI Master RTL (Mode 0, parameterized)
├── tb/
│   ├── spi_if.sv              # Interface + clocking blocks
│   ├── spi_sva.sv             # SVA assertions + functional covergroup
│   ├── spi_uvm_pkg.sv         # Full UVM environment
│   └── spi_tb_top.sv          # Top-level: DUT + bind + run_test()
└── sim/
    └── run_sim.sh             # One-command launcher
```

---

## Features

| Feature | Detail |
|---|---|
| RTL | SPI Mode 0, parameterized data width and clock divider, FSM-based |
| UVM | Driver with MOSI→MISO loopback, Monitor, Scoreboard, Sequencer |
| Test sequences | Random transfers, corner-case values (0x00/0xFF/0xAA/0x55), back-to-back |
| Assertions (SVA) | CS active during busy, done is single-cycle, no restart during transfer |
| Functional coverage | Tx/Rx corner values, busy/idle state, back-to-back, cross coverage |

---

## Tools

| Tool | Version |
|---|---|
| Cadence Xcelium | 23.x (primary) |
| Synopsys VCS | 2023.x (supported) |
| Mentor ModelSim/Questa | 2022.x (supported) |
| UVM library | UVM-1.2 |
| SystemVerilog | IEEE 1800-2017 |

---

## How to Simulate

### Cadence Xcelium
```bash
cd sim
chmod +x run_sim.sh
./run_sim.sh                         # spi_random_test (default)
./run_sim.sh spi_corner_test         # corner cases: 0x00, 0xFF, 0xAA, 0x55
./run_sim.sh spi_backtoback_test     # 16 consecutive transfers
```

### Synopsys VCS
```bash
SIM_TOOL=vcs ./run_sim.sh spi_random_test
```

### ModelSim / Questa
```bash
SIM_TOOL=vsim ./run_sim.sh spi_random_test
```

---

## Test Descriptions

| Test Name | What it verifies |
|---|---|
| `spi_random_test` | 8 random transfers; scoreboard checks MOSI=MISO loopback each time |
| `spi_corner_test` | Transfers 0x00, 0xFF, 0xAA, 0x55 — all-zeros, all-ones, alternating patterns |
| `spi_backtoback_test` | 16 back-to-back transfers — stress test CS and done handshake |

---

## SVA Assertions

```systemverilog
// CS must be asserted whenever DUT is busy
busy |-> !cs_n;

// Done must be exactly one clock wide
done |=> !done;

// CS must be de-asserted when idle
!busy |-> cs_n;

// Done and busy must never be simultaneous
done |-> !busy;
```

---

## Coverage Goals

```
Target functional coverage: 100%
Coverpoints:
  - cp_start         : Transfer initiated
  - cp_done          : Transfer completed
  - cp_tx_data       : tx_data = {0x00, 0xFF, mid-range}
  - cp_rx_data       : rx_data = {0x00, 0xFF, mid-range}
  - cp_busy          : Both busy=1 and busy=0 observed
  - cx_tx_rx         : Cross of tx and rx data ranges
```

---

## Parameters

| Parameter | Default | Description |
|---|---|---|
| `DATA_WIDTH` | 8 | Width of each SPI transfer in bits |
| `CLK_DIV` | 4 | System clock cycles per half SCLK period |

---

## Key Concepts Demonstrated

- **Protocol-level verification**: SPI Mode 0 timing, CS/SCLK/MOSI/MISO relationships
- **Loopback testing**: Driver feeds MOSI back to MISO; scoreboard checks rx==tx
- **FSM coverage**: IDLE→ACTIVE→DONE state transitions exercised
- **SVA temporal properties**: Multi-cycle assertions with `disable iff` reset handling
- **Constrained random + directed**: Random tests for coverage, directed for corner cases
