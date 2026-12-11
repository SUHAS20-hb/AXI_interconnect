# Bug Injection (Mutation) Study Log (`docs/bug_log.md`)

> **Policy (Section 0 / Section 14.1):** All results below are intentionally `PENDING` until `scripts/run_bug_sweep.py` is executed on Synopsys VCS. Never enter estimated or unmeasured numbers.

| Bug ID | Description | Compile Switch | Detected? | First Detector | Detecting Test | Seeds Tried / Caught | Notes (Root Cause & Waveform Ref) |
|---|---|---|---|---|---|---|---|
| BUG-01 | Decode upper bound off by one (`< END` instead of `<= END`) | `+define+BUG_01` | PENDING | PENDING | PENDING | PENDING | Expected: `boundary_test` / `axil_scoreboard` |
| BUG-02 | Decode ignores upper address bits `[31:16]`, aliasing unmapped addresses to mapped slaves | `+define+BUG_02` | PENDING | PENDING | PENDING | PENDING | Expected: `decerr_test` / `axil_scoreboard` |
| BUG-03 | `WSTRB` forced to `4'b1111` instead of forwarding `wstrb_r` | `+define+BUG_03` | PENDING | PENDING | PENDING | PENDING | Expected: `strobe_test` / `axil_scoreboard` |
| BUG-04 | `WSTRB` byte lane order reversed (`{wstrb[0], wstrb[1], wstrb[2], wstrb[3]}`) | `+define+BUG_04` | PENDING | PENDING | PENDING | PENDING | Expected: `strobe_test` / `axil_scoreboard` |
| BUG-05 | Default slave returns `OKAY` (`2'b00`) instead of `DECERR` (`2'b11`) | `+define+BUG_05` | PENDING | PENDING | PENDING | PENDING | Expected: `decerr_test` / `axil_scoreboard` |
| BUG-06 | Interconnect masks `SLVERR` (`2'b10`) to `OKAY` (`2'b00`) | `+define+BUG_06` | PENDING | PENDING | PENDING | PENDING | Expected: `slverr_wr_test` / `slverr_rd_test` |
| BUG-07 | Read response mux select goes stale on back-to-back reads to different slaves | `+define+BUG_07` | PENDING | PENDING | PENDING | PENDING | Expected: `b2b_test` / `axil_scoreboard` |
| BUG-08 | Write data dropped if `W` handshake finishes before `AW` handshake | `+define+BUG_08` | PENDING | PENDING | PENDING | PENDING | Expected: `order_test` / `axil_scoreboard` |
| BUG-09 | `s_axil_bvalid` drops after 1 cycle even when `s_axil_bready` is low | `+define+BUG_09` | PENDING | PENDING | PENDING | PENDING | Expected: `A06` in `backpressure_test` |
| BUG-10 | Read FSM deadlocks if `AWVALID` and `ARVALID` arrive in the same cycle | `+define+BUG_10` | PENDING | PENDING | PENDING | PENDING | Expected: `A16` / `axil_watchdog` in `concurrent_test` |
| BUG-11 | Write FSM state/target not cleared on synchronous reset mid-write | `+define+BUG_11` | PENDING | PENDING | PENDING | PENDING | Expected: `reset_midflight_test` / `A01` |
| BUG-12 | `AWPROT` zeroed (`3'b000`) when forwarded to slave port | `+define+BUG_12` | PENDING | PENDING | PENDING | PENDING | Expected: `prot_test` / `axil_scoreboard` |
| BUG-13 | Unmapped write fails to assert `s_axil_wready` when `AW` arrives first | `+define+BUG_13` | PENDING | PENDING | PENDING | PENDING | Expected: `A15` / `axil_watchdog` in `decerr_test` |
| BUG-14 | Slave 1 `RDATA[0]` stuck at `1'b0` | `+define+BUG_14` | PENDING | PENDING | PENDING | PENDING | Expected: `smoke_test` / `axil_scoreboard` |
| BUG-15 | `mX_wvalid` drops after 1 cycle without waiting for `mX_wready` | `+define+BUG_15` | PENDING | PENDING | PENDING | PENDING | Expected: `A04` / `backpressure_test` |

## Missed Bugs & Testbench Improvements

*(To be completed after running `scripts/run_bug_sweep.py` on VCS.)*
