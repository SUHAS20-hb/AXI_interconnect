# Verification Test Plan & Traceability Matrix (`docs/test_plan.md`)

## 1. Test Inventory (Section 9)

| Test Name | Purpose | Key Configuration | Traceable Reqs |
|---|---|---|---|
| `hello_uvm_test` | M0 toolchain sanity check (trivial UVM phase print) | No DUT traffic needed | D16 |
| `smoke_test` | Directed 1 write + 1 read to each slave S0, S1, S2 | Zero delays, `ERR_NONE` | REQ-02, REQ-03, REQ-04, REQ-05 |
| `addr_sweep_test` | Directed writes & reads to first, middle, last word of S0/S1/S2, hole, and high unmapped | Zero/light delays | REQ-02, REQ-06, REQ-07 |
| `rand_traffic_test` | Constrained-random read/write mix across mapped & unmapped addresses | `DLY_LIGHT`, `ERR_NONE` | REQ-02, REQ-03, REQ-04, REQ-05, REQ-11 |
| `strobe_test` | All WSTRB patterns (`0000`, `1111`, single-lane, half-word, `1010`, `0101`, others) + readback check | All 3 slaves | REQ-03, D11 |
| `order_test` | Exercises `AW_FIRST`, `W_FIRST`, `SIMULTANEOUS` AW/W arrival orders | Heavy order mix, `DLY_LIGHT` | REQ-08 |
| `backpressure_test` | Heavy random READY/VALID delays on all 5 master & slave channels | `DLY_HEAVY` | REQ-09 |
| `corner_delay_test` | Channel delays restricted to `0` and max only | `DLY_CORNER` | REQ-09 |
| `b2b_test` | Zero-gap consecutive W-W, W-R, R-W, R-R transactions (same & different slaves) | `DLY_NONE`, zero-gap seq | REQ-11 |
| `concurrent_test` | Simultaneous read and write sequences running in parallel to distinct addresses | Parallel `fork..join`, `D15` | REQ-10 |
| `slverr_wr_test` | Slave write error injection exercising `PROBABILITY`, `EVERY_NTH`, `ADDRESS_LIST`, `ALWAYS` | Write error policies on S0–S2 | REQ-05, D9 |
| `slverr_rd_test` | Slave read error injection exercising all error policy modes | Read error policies on S0–S2 | REQ-05, D10 |
| `mixed_resp_test` | Interleaved `OKAY`, `SLVERR`, `DECERR` back-to-back across all targets | Mixed slave policies + unmapped | REQ-05, REQ-06, REQ-07 |
| `decerr_test` | Directed & random writes/reads to hole (`0x2000..0x3FFF`) and high space (`0x8000..0xFFFF_FFFF`) | Mapped & unmapped mix | REQ-06, REQ-07, REQ-13 |
| `boundary_test` | First word, last word, and adjacent +/-4B words around every region edge | `BOUNDARY` addr class | REQ-02, REQ-06, REQ-07 |
| `reset_midflight_test` | Synchronous reset injected at `RST_IDLE`, `RST_AFTER_AW`, `RST_AFTER_W`, `RST_WAIT_B`, `RST_WAIT_R`, `RST_STALLED_RESP` | Reset controller + traffic recovery | REQ-01, REQ-14 |
| `unaligned_test` | Unaligned `addr[1:0] != 0` writes and reads with readback verification | `unaligned_ok = 1` | D12, REQ-03, REQ-04 |
| `prot_test` | Sweeps all 8 `AWPROT` / `ARPROT` encodings `3'b000..3'b111` across slaves | Directed + random | REQ-03, REQ-04 |
| `slow_slave_test` | Large slave response delays (25–40 cycles) with raised watchdog & liveness limits | `liveness_max = 128`, `watchdog = 300` | REQ-16 |
| `stuck_slave_test` | Slave enters stuck mode (no B/R); verifies `axil_watchdog` detects hang as expected | Expected watchdog hang (`EI-C7`) | REQ-16 (Config A watchdog) |
| `violation_selftest` | Drives Category D protocol violations `EI-D1`..`EI-D8`; verifies assertions fire | Expected-failure mode | Checker validation |
| `full_random_test` | Full constrained-random traffic with random delays, orderings, strobes, errors, and concurrent R/W | Used for multi-seed regression | REQ-01..REQ-16 |

---

## 2. Requirements Traceability Matrix

| Req ID | Tests | Checkers (SVA / Scoreboard / Watchdog) | Coverage Items | Implementation Status |
|---|---|---|---|---|
| REQ-01 | `smoke_test`, `reset_midflight_test` | `A01`, scoreboard post-reset checks | `cg_reset` | Implemented (awaiting sim) |
| REQ-02 | `smoke_test`, `addr_sweep_test`, `boundary_test`, `rand_traffic_test` | `A13`, scoreboard decode & routing check | `cg_txn`, `cg_addr` | Implemented (awaiting sim) |
| REQ-03 | `smoke_test`, `strobe_test`, `prot_test`, `unaligned_test`, `rand_traffic_test` | Scoreboard AW/W field integrity & shadow memory | `cg_strobe`, `cg_prot` | Implemented (awaiting sim) |
| REQ-04 | `smoke_test`, `prot_test`, `unaligned_test`, `rand_traffic_test` | Scoreboard AR/R field integrity & shadow readback | `cg_prot`, `cg_txn` | Implemented (awaiting sim) |
| REQ-05 | `slverr_wr_test`, `slverr_rd_test`, `mixed_resp_test`, `full_random_test` | Scoreboard `m.resp == s.resp`, shadow non-update on `SLVERR` | `cg_txn`, `cg_error_policy` | Implemented (awaiting sim) |
| REQ-06 | `decerr_test`, `addr_sweep_test`, `boundary_test`, `mixed_resp_test` | Scoreboard `DECERR` check, `A14` (no slave VALID) | `cg_txn`, `cg_addr` | Implemented (awaiting sim) |
| REQ-07 | `decerr_test`, `addr_sweep_test`, `boundary_test`, `mixed_resp_test` | Scoreboard `DECERR` check, `A14` (no slave VALID) | `cg_txn`, `cg_addr` | Implemented (awaiting sim) |
| REQ-08 | `order_test`, `backpressure_test`, `full_random_test` | Scoreboard AW/W independent matching, `A09`, `C03` | `cg_order`, `C03` | Implemented (awaiting sim) |
| REQ-09 | `backpressure_test`, `corner_delay_test`, `full_random_test` | `A02`–`A07` stability assertions | `cg_delay`, `C01`, `C02` | Implemented (awaiting sim) |
| REQ-10 | `concurrent_test`, `full_random_test` | Scoreboard parallel R/W tracking, `C04`, `axil_watchdog` | `cg_concurrent`, `C04` | Implemented (awaiting sim) |
| REQ-11 | `b2b_test`, `rand_traffic_test`, `full_random_test` | Scoreboard FIFO retirement, `C05` | `cg_b2b`, `C05` | Implemented (awaiting sim) |
| REQ-12 | `rand_traffic_test`, `b2b_test`, `full_random_test` | `A09`, `A10`, `A11`, scoreboard EOT empty-queue check | `cg_txn` | Implemented (awaiting sim) |
| REQ-13 | `decerr_test`, `boundary_test`, `rand_traffic_test` | `A14`, scoreboard cross-port search | `cg_txn` | Implemented (awaiting sim) |
| REQ-14 | `reset_midflight_test` | `A01`, `C06`, scoreboard flush & unknown tracking | `cg_reset`, `C06` | Implemented (awaiting sim) |
| REQ-15 | All tests + `violation_selftest` | `A12` (no X/Z) | `cg_txn` | Implemented (awaiting sim) |
| REQ-16 | `slow_slave_test`, `stuck_slave_test`, `full_random_test` | `A15`, `A16`, `axil_watchdog` | `cg_delay` | Implemented (awaiting sim) |
| REQ-17 | Out of Config A scope (Config C stretch) | `axil_watchdog` flags hang in `stuck_slave_test` | N/A | Deferred (stretch) |
