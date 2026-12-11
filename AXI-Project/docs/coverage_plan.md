# Functional Coverage Plan (`docs/coverage_plan.md`)

All covergroups live in `tb/axil_coverage.sv` and are sampled from monitor transactions and reset events.

## 1. Covergroups & Rationale

| Covergroup | Bins & Crosses | `ignore_bins` / `illegal_bins` & Rationale |
|---|---|---|
| `cg_txn` | `kind` (`WRITE`, `READ`) × `target` (`S0`, `S1`, `S2`, `UNMAPPED`) × `resp` (`OKAY`, `SLVERR`, `DECERR`, `EXOKAY`) | `illegal_bins`: `EXOKAY` anywhere (forbidden in AXI4-Lite per ARM IHI 0022); `DECERR` on mapped `S0`/`S1`/`S2`; `OKAY` or `SLVERR` on `UNMAPPED` (default slave always returns `DECERR`). |
| `cg_addr` | Region first words (`0x0000`, `0x1000`, `0x4000`), last words (`0x0FFC`, `0x1FFC`, `0x7FFF`), hole edges (`0x2000`, `0x3FFC`), upper unmapped edge (`0x8000`), top word (`0xFFFF_FFFC`), mid-regions (`S0_MID`, `S1_MID`, `S2_MID`, `HOLE_MID`, `HIGH_MID`) × `kind` | Covers every boundary edge and interior region without trying to cover all 4B addresses. |
| `cg_strobe` | `wstrb`: `4'b0000`, `4'b1111`, 4 single-byte lanes, 2 half-words (`0011`, `1100`), alternating (`1010`, `0101`), `others = default` × `target` | Sampled on `WRITE` transactions only. `ignore_bins` on `UNMAPPED` cross optional? Kept mapped + unmapped (`UNMAPPED` hits cleanly via `decerr_test`/`rand_traffic_test`) or `ignore_bins` if `others` sparse on unmapped; here we keep `wstrb × target` across `S0/S1/S2` and `ignore_bins` unmapped non-trivial strobes so `decerr_test` doesn't need 11 strobe patterns on unmapped addresses. |
| `cg_order` | `aw_w_order` (`AW_FIRST`, `W_FIRST`, `SIMULTANEOUS`) × `delay_profile` (`DLY_NONE`, `DLY_LIGHT`, `DLY_HEAVY`, `DLY_CORNER`) | Sampled on `WRITE` only (`READ` has no W channel, so crossing with `READ` is meaningless). `ignore_bins`: `DLY_RANDOM` (folds into underlying delay bins in `cg_delay`). |
| `cg_delay` | Channel delay bins (`0`, `1`, `2..4`, `5..16`, `>16`) for `aw_delay`, `w_delay`, `ar_delay`, `b_ready_delay`, `r_ready_delay`, `slv_resp_delay` | Sampled per write/read/slave txn so master and slave latency spectra are directly measured. |
| `cg_b2b` | `(prev_kind, curr_kind)` (`W->W`, `W->R`, `R->W`, `R->R`) × `same_target` (`0`, `1`) × `zero_gap` (`0`, `1`) | Tracks consecutive transaction pairs and zero-cycle back-to-back hits (`REQ-11`). |
| `cg_concurrent` | `concurrent_rw` (`0`, `1`) × `same_slave` (`0`, `1`) | `ignore_bins`: `concurrent_rw == 1 && same_slave == 1` only if avoided? Actually concurrent R and W to *different word addresses* in the *same* slave IS legal per `D15`! Both `same_slave = 0` and `same_slave = 1` are reachable! |
| `cg_reset` | `reset_phase` (`RST_IDLE`, `RST_AFTER_AW`, `RST_AFTER_W`, `RST_WAIT_B`, `RST_WAIT_R`, `RST_STALLED_RESP`) | Tracks all mid-flight reset injection points (`EI-C1`..`EI-C4`). |
| `cg_prot` | `prot` (`0..7`) × `kind` (`WRITE`, `READ`) | Verifies all 8 `AWPROT`/`ARPROT` combinations are driven. |
| `cg_error_policy` | `slave_id` (`0`, `1`, `2`) × `kind` (`WRITE`, `READ`) × `err_mode` (`NONE`, `PROBABILITY`, `EVERY_NTH`, `ADDRESS_LIST`, `ALWAYS`) | Proves all 5 error-policy modes were exercised on reads and writes. |

---

## 2. Closure & Hole Analysis Workflow

1. Run full regression via `scripts/run_regression.py`.
2. Merge per-test `.vdb` directories with `scripts/merge_coverage.py` (`urg`).
3. Inspect `urgReport/dashboard.txt` and `urgReport/grpinfo.txt`.
4. Classify every uncovered bin (< 100%) into:
   - **Unreachable by design** (document and exclude with justification).
   - **Reachable gap** (add constraint or directed test).
   - **Model defect** (fix bin definition).
5. Also record VCS code coverage (line, cond, branch, toggle, FSM) and explain any uncovered RTL lines (e.g., `BUG_xx` inactive branches or tie-off logic).
