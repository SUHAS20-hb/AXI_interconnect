# AXI4-Lite Interconnect UVM Verification Environment with Error Injection

Constrained-random, coverage-driven **UVM 1.2** verification environment targeting a 1-master to 3-slave **AXI4-Lite** interconnect (with an internal default `DECERR` slave), featuring systematic four-category error injection, SVA protocol/routing assertions, functional coverage, automated multi-seed VCS regression scripts, and a 15-bug RTL mutation suite.

> **Project Blueprint:** [AXI_LITE_UVM_PROJECT.md](AXI_LITE_UVM_PROJECT.md)  
> **Verification Spec & Decisions:** [docs/spec.md](docs/spec.md), [docs/decisions.md](docs/decisions.md)

---

## 1. Architecture Overview

```text
+-------------------------------- uvm_test (axil_vtest_lib) --------------------------------+
|  21 tests + hello_uvm_test configuring traffic, backpressure, error policies, resets      |
+---------------------------------------------+---------------------------------------------+
                                              |
+---------------------------------------------v---------------------------------------------+
|                                       env (axil_tb)                                       |
|  +------------------+   +------------------+     +-------------------------------------+  |
|  | wr_Agent_top     |   | rd_Agent_top     |     | axil_virtual_sequencer              |  |
|  |  AW, W, B active |   |  AR, R active    |     | (wr_sqr, rd_sqr, slv_sqr[0..2], rst)|  |
|  +--------+---------+   +--------+---------+     +-------------------------------------+  |
|           | write xtn            | read xtn                                               |
|           v                      v                                                        |
|  +----------------------------------------------------+                                   |
|  | axil_scoreboard (decode, routing, integrity,       |<--- slave_Agent_top (S0, S1, S2)  |
|  |  BRESP/RRESP checks, shadow memory, reset flush)   |     reactive memory + err_policy  |
|  +----------------------------------------------------+                                   |
|  axil_coverage (10 covergroups) | axil_reset_ctrl | axil_watchdog                         |
+--------+-------------------------+-----------------------------+--------------------------+
         |                         |                             |
     m_if (master)          s_if_0, s_if_1, s_if_2        ACLK / ARESETn
         |                         |                             |
+--------v-------------------------v-----------------------------v--------------------------+
|                       DUT: axil_interconnect + axil_default_slave (rtl/)                  |
+-------------------------------------------------------------------------------------------+
  SVA bound via sva/axil_bind.sv: axil_protocol_checker (A01..A12, A15..A16, C01..C06)
                                  axil_route_checker    (A13, A14)
```

### Address Map

| Region | Base | End | Size | Target |
|---|---|---|---|---|
| `S0` | `0x0000_0000` | `0x0000_0FFF` | 4 KB | Slave port 0 |
| `S1` | `0x0000_1000` | `0x0000_1FFF` | 4 KB | Slave port 1 |
| `(hole)` | `0x0000_2000` | `0x0000_3FFF` | 8 KB | Internal default slave (`DECERR`) |
| `S2` | `0x0000_4000` | `0x0000_7FFF` | 16 KB | Slave port 2 |
| `(rest)` | `0x0000_8000` | `0xFFFF_FFFF` | — | Internal default slave (`DECERR`) |

---

## 2. DUT Source

- **DUT (`rtl/axil_interconnect.v`, `rtl/axil_default_slave.v`):** Minimal self-contained Verilog-2001 AXI4-Lite 1-to-3 interconnect written for this project, with independent write and read FSMs, internal `DECERR` default slave, and compile-time `` `ifdef BUG_01 ``..`` `ifdef BUG_15 `` mutation switches.

---

## 3. Environment Features

- **Dual Active Master Agents (`wr_Agent_top/`, `rd_Agent_top/`):** Independent AW/W/B and AR/R agents sharing `m_if`, supporting `AW_FIRST`, `W_FIRST`, and `SIMULTANEOUS` orderings, parallel R+W traffic, zero-gap back-to-back transfers, and mid-flight reset abort.
- **3 Reactive Slave Agents (`slave_Agent_top/`):** Independent AW/W/AR ready delays, response latency, persistent sparse memory initialized with `(slave_id, addr)` signatures, `stuck_mode`, and separate read/write `axil_err_policy` (`NONE`, `PROBABILITY`, `EVERY_NTH`, `ADDRESS_LIST`, `ALWAYS`).
- **Self-Checking Scoreboard (`tb/axil_scoreboard.sv`):** Queue-based matching across master and slave monitors, decode/routing checks, field integrity checks, independent shadow memory with byte-lane `WSTRB` updates, `SLVERR` non-update enforcement, `D15` same-word overlap handling, and reset-unknown byte tracking.
- **SVA Checkers (`sva/`):** Protocol checker (`A01`–`A12`, `A15`–`A16`, `C01`–`C06`) bound to master and all three slave interfaces, plus DUT routing/isolation checker (`A13`–`A14`), integrated with Category D expected-failure tracking (`sva_record_fail`).
- **Functional Coverage (`tb/axil_coverage.sv`):** 10 covergroups covering transaction/response crosses, region boundaries, `WSTRB` patterns, AW/W ordering, channel delays, B2B pairs, concurrent R+W, reset phases, `PROT`, and error-policy modes.
- **4-Category Error Injection:** Response errors (`SLVERR`, `DECERR`), handshake/timing stress, reset & disruptive conditions, and Category D protocol-violation self-tests (`EI-D1`..`EI-D8`).

---

## 4. How to Run (Synopsys VCS)

From the `sim/` directory:

```bash
# M0 UVM sanity check
make hello

# Compile once and run a single test with a given seed
make compile
make run TEST=smoke_test SEED=1

# Compile with waveform dump enabled
make clean compile WAVES=1
make run TEST=reset_midflight_test SEED=1

# Compile with a specific injected RTL bug enabled
make clean compile BUG=BUG_01
make run TEST=boundary_test SEED=1

# Merge coverage and generate URG HTML + text reports
make cov
```

From the repository root (Python 3):

```bash
# Preview commands without running VCS
python scripts/run_regression.py --dry-run

# Run full multi-seed regression and generate results/summary.md
python scripts/run_regression.py

# Run 15-bug mutation sweep and generate results/bug_sweep.md
python scripts/run_bug_sweep.py
```

---

## 5. Measured Results

> **Note:** Measured results are populated strictly from `results/summary.md` and `results/bug_sweep.md` after running on Synopsys VCS locally.

| Metric | Measured Value |
|---|---|
| Tests in suite | 21 (+ `hello_uvm_test`) |
| Total regression runs / seeds | PENDING (run `scripts/run_regression.py`) |
| Pass count | PENDING |
| Functional coverage (URG) | PENDING |
| Code coverage (line/cond/branch/tgl) | PENDING |
| Bugs injected / detected | 15 defined / PENDING (run `scripts/run_bug_sweep.py`) |

---

## 6. Bug Catch Table Summary

See [docs/bug_log.md](docs/bug_log.md) for the complete 15-bug mutation catalog (`BUG-01`..`BUG-15`) and detection records once `scripts/run_bug_sweep.py` has been run.

---

## 7. Known Limitations & Next Steps

- Config A limits outstanding depth to 1 write and 1 read in flight concurrently (`D5`) and enforces timeout via TB watchdog (`D14`).
- Planned stretch extensions (after Config A closure on VCS):
  - **Config B:** Replace one reactive slave agent with an RTL register slave (RW/RO/W1C/reserved) and add a UVM RAL model (`uvm_reg_block`, adapter, predictor).
  - **Config C:** Add DUT internal slave-hang timeout (`REQ-17`), pipelined outstanding depth > 1, or dual-master arbitration.
