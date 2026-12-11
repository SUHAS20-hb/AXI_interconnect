# Error Injection Matrix (`docs/error_matrix.md`)

Four structured error-injection categories verifying DUT robustness and self-checking infrastructure.

## Category A: Response Errors

| ID | Injection | Mechanism | Expected DUT Behavior | Primary Checker | Test |
|---|---|---|---|---|---|
| EI-A1 | Slave `SLVERR` on write | `axil_err_policy` (`wr_err_policy`) | `BRESP = SLVERR`; shadow memory untouched | `axil_scoreboard` | `slverr_wr_test` |
| EI-A2 | Slave `SLVERR` on read | `axil_err_policy` (`rd_err_policy`) | `RRESP = SLVERR` returned | `axil_scoreboard` | `slverr_rd_test` |
| EI-A3 | Unmapped write | `UNMAPPED` address stimulus | `BRESP = DECERR`; no slave activity | `axil_scoreboard`, `A14` | `decerr_test` |
| EI-A4 | Unmapped read | `UNMAPPED` address stimulus | `RRESP = DECERR`; `RDATA = 0`; no slave activity | `axil_scoreboard`, `A14` | `decerr_test` |
| EI-A5 | Region boundary addresses | `BOUNDARY` address stimulus | Exact decode at lower/upper bounds & hole edges | `axil_scoreboard`, `cg_addr` | `boundary_test` |
| EI-A6 | Interleaved `OKAY`/`SLVERR`/`DECERR` | Per-slave differing policies + unmapped | No cross-slave response corruption | `axil_scoreboard` | `mixed_resp_test` |

## Category B: Handshake & Timing Stress

| ID | Injection | Mechanism | Expected DUT Behavior | Primary Checker | Test |
|---|---|---|---|---|---|
| EI-B1 | Slave `AWREADY`/`WREADY`/`ARREADY` delays | `axil_slave_config` ready delay range | Holds `VALID`/payload stable until handshake | `A02`–`A05`, `axil_scoreboard` | `backpressure_test` |
| EI-B2 | Master `BREADY`/`RREADY` delays | `b_ready_delay`, `r_ready_delay` | DUT holds `BVALID`/`RVALID` & payload stable | `A06`, `A07` | `backpressure_test` |
| EI-B3 | `AW_FIRST`, `W_FIRST`, `SIMULTANEOUS` | `aw_w_order` knob in `axil_write_xtn` | All 3 orderings produce identical write result | `axil_scoreboard`, `C03` | `order_test` |
| EI-B4 | Zero-gap back-to-back transfers | `DLY_NONE` (`0` cycle delays) | Zero-idle consecutive transfers succeed | `axil_scoreboard`, `C05` | `b2b_test` |
| EI-B5 | Concurrent read & write | Parallel virtual sequences on `wr_sqr` & `rd_sqr` | Both complete without deadlock | `axil_scoreboard`, `axil_watchdog`, `C04` | `concurrent_test` |
| EI-B6 | Slow slave response latency | `resp_delay` 25–40 cycles | Completes within raised liveness bound | `A15`, `A16`, `axil_watchdog` | `slow_slave_test` |
| EI-B7 | Min (`0`) and Max corner delays | `DLY_CORNER` profile | No overflow, stall, or corruption | `axil_scoreboard`, `C01`, `C02` | `corner_delay_test` |

## Category C: Disruptive Conditions

| ID | Injection | Mechanism | Expected DUT Behavior | Primary Checker | Test |
|---|---|---|---|---|---|
| EI-C1 | Reset after AW accepted, before W | `axil_reset_ctrl` triggered in `RST_AFTER_AW` | DUT resets to idle; next txn succeeds | `A01`, `C06`, `axil_scoreboard` | `reset_midflight_test` |
| EI-C2 | Reset after W accepted, before B | `axil_reset_ctrl` triggered in `RST_AFTER_W` / `RST_WAIT_B` | Same | Same | `reset_midflight_test` |
| EI-C3 | Reset while waiting for R | `axil_reset_ctrl` triggered in `RST_WAIT_R` | Same | Same | `reset_midflight_test` |
| EI-C4 | Reset while BREADY/RREADY stalled low | `axil_reset_ctrl` triggered in `RST_STALLED_RESP` | Same | Same | `reset_midflight_test` |
| EI-C5 | Partial and zero `WSTRB` (`4'b0000`..`4'b1111`) | `strobe_test` sweep | Byte lanes match `WSTRB`; `0000` leaves memory intact | `axil_scoreboard` shadow | `strobe_test` |
| EI-C6 | Unaligned addresses (`addr[1:0] != 0`) | `unaligned_ok = 1` | Full address passed; word-indexed byte strobe behavior | `axil_scoreboard` | `unaligned_test` |
| EI-C7 | Stuck slave (drops response forever) | `slv_cfg[0].stuck_after_n` | `axil_watchdog` flags expected hang in Config A | `axil_watchdog` (expected hang) | `stuck_slave_test` |
| EI-C8 | All `PROT` values (`3'b000..3'b111`) | `prot_test` sweep | Forwarded unmodified | `axil_scoreboard` | `prot_test` |

## Category D: Protocol-Violation Self-Tests (Checker Validation)

| ID | Violation Driven | Mechanism | Expected Assertion |
|---|---|---|---|
| EI-D1 | Master drops `AWVALID` before `AWREADY` | `VIOL_DROP_AWVALID` in `axil_wr_driver` | `A02` |
| EI-D2 | Master changes `AWADDR` while stalled | `VIOL_CHG_AWADDR` in `axil_wr_driver` | `A03` |
| EI-D3 | Master changes `WDATA`/`WSTRB` while stalled | `VIOL_CHG_WDATA` in `axil_wr_driver` | `A04` |
| EI-D4 | Slave asserts `BVALID` before AW/W done | `VIOL_B_BEFORE_AWW` in `axil_slave_driver` | `A09` |
| EI-D5 | Slave asserts `RVALID` before AR done | `VIOL_R_BEFORE_AR` in `axil_slave_driver` | `A10` |
| EI-D6 | Slave returns `EXOKAY` (`2'b01`) | `VIOL_EXOKAY` in `axil_slave_driver` | `A08` |
| EI-D7 | Slave changes `BRESP` while `BREADY` low | `VIOL_CHG_BRESP` in `axil_slave_driver` | `A06` |
| EI-D8 | Master drives `X` on `AWADDR` while `AWVALID` high | `VIOL_X_PAYLOAD` in `axil_wr_driver` | `A12` |
