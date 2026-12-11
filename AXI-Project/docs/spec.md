# AXI4-Lite Interconnect Verification Specification (`docs/spec.md`)

**Status:** Frozen baseline (M0)  
**Single source of truth:** [AXI_LITE_UVM_PROJECT.md](../AXI_LITE_UVM_PROJECT.md)  
**Protocol reference:** ARM IHI 0022 (AMBA AXI and ACE Protocol Specification — AXI4-Lite section)

---

## 1. Frozen Design & Verification Decisions (D1–D17)

| # | Decision | Frozen Choice | Rationale / Notes |
|---|---|---|---|
| D1 | Data width | 32 bits | `WDATA`/`RDATA` = 32-bit, `WSTRB` = 4-bit |
| D2 | Address width | 32 bits | `AWADDR`/`ARADDR` = 32-bit byte address |
| D3 | Slave count | 3 mapped slaves + internal default slave | Ports S0, S1, S2 plus internal `axil_default_slave` |
| D4 | Address map | 4 KB S0, 4 KB S1, 8 KB hole, 16 KB S2, rest unmapped | Tests non-uniform sizes, decode boundaries, and DECERR holes |
| D5 | Outstanding transactions | 1 write + 1 read in flight concurrently | Independent write and read FSMs in DUT |
| D6 | Address forwarded to slaves | Unmodified 32-bit address | Simplifies forwarding checks (`REQ-03`, `REQ-04`) |
| D7 | Unmapped write behavior | Accept AW and W (in either order), drop data, return `BRESP = DECERR` (`2'b11`), no slave VALID activity | Prevents bus hangs (`REQ-06`) |
| D8 | Unmapped read behavior | Accept AR, return `RRESP = DECERR` (`2'b11`), `RDATA = 32'h0`, no slave VALID activity | Deterministic unmapped read (`REQ-07`) |
| D9 | Slave behavior on error write | Slave model does **not** update memory when returning `SLVERR` | Keeps shadow memory deterministic |
| D10 | `RDATA` on error read | Don't-care; scoreboard skips `RDATA` compare when `RRESP != OKAY` | Matches ARM spec |
| D11 | `WSTRB = 4'b0000` | Legal write; slave updates 0 bytes and returns `OKAY` (unless error policy injects `SLVERR`) | Legal per ARM IHI 0022 |
| D12 | Unaligned addresses | Default random tests constrain `addr[1:0] == 2'b00`. Dedicated `unaligned_test` drives unaligned `addr[1:0] != 2'b00`: DUT forwards full address unmodified, slave memory indexes by word `{addr[31:2], 2'b00}` and updates byte lanes solely by `WSTRB`. | Avoids ambiguity while testing pass-through |
| D13 | Reset | Single synchronous active-low reset (`ARESETn`) | Sampled/synchronized on `posedge ACLK` |
| D14 | Timeout | Not in Config A DUT; enforced by `axil_watchdog` and SVA liveness (`A15`, `A16`) | Config C stretch only |
| D15 | Same-address concurrent read & write | Concurrent sequences constrain write & read addresses to distinct words; scoreboard skips shadow compare if a word has overlapping in-flight read & write | Independent AW/AR paths have undefined ordering |
| D16 | Simulator & UVM version | **Synopsys VCS** (`-sverilog -ntb_opts uvm-1.2`), SVA (`-assert enable_diag`), URG (`urg`) coverage merge & reporting | Frozen for Makefile and regression scripts |
| D17 | Slave memory across reset | Slave backing store persists across mid-flight resets; scoreboard marks interrupted writes as unknown bytes | Backing store is external to DUT |

---

## 2. DUT Source Choice (Section 2.1)

- **Selected option:** Minimal self-contained Verilog-2001 interconnect (`rtl/axil_interconnect.v` + `rtl/axil_default_slave.v`) written for this project, with compile-time `` `ifdef BUG_01 `` .. `` `ifdef BUG_15 `` switches.
- **Compliance note:** All 5 channels follow ARM IHI 0022 AXI4-Lite rules: `VALID` never depends combinationally on `READY`, `VALID` and payload remain stable until handshake, `EXOKAY` (`2'b01`) is never driven, and write/read FSMs operate independently.

---

## 3. Address Map

| Region | Base | End | Size | Target |
|---|---|---|---|---|
| S0 | `0x0000_0000` | `0x0000_0FFF` | 4 KB | Slave 0 (`TGT_S0`) |
| S1 | `0x0000_1000` | `0x0000_1FFF` | 4 KB | Slave 1 (`TGT_S1`) |
| Hole | `0x0000_2000` | `0x0000_3FFF` | 8 KB | Internal default slave (`TGT_UNMAPPED`, DECERR) |
| S2 | `0x0000_4000` | `0x0000_7FFF` | 16 KB | Slave 2 (`TGT_S2`) |
| Upper unmapped | `0x0000_8000` | `0xFFFF_FFFF` | ~4 GB | Internal default slave (`TGT_UNMAPPED`, DECERR) |

---

## 4. Requirements Summary (REQ-01 to REQ-17)

- **REQ-01:** After reset deassertion, DUT drives no VALID until a transaction is accepted.
- **REQ-02:** Address in region *i* is forwarded only to slave port *i*.
- **REQ-03:** `AWADDR`, `AWPROT`, `WDATA`, `WSTRB` forwarded to selected slave unmodified.
- **REQ-04:** `ARADDR`, `ARPROT` forwarded unmodified; `RDATA`, `RRESP` returned unmodified.
- **REQ-05:** `BRESP` (`OKAY` or `SLVERR`) returned from selected slave unmodified.
- **REQ-06:** Unmapped write accepts AW & W, returns `BRESP = DECERR`, shows no slave port VALID activity.
- **REQ-07:** Unmapped read returns `RRESP = DECERR`, shows no slave port VALID activity.
- **REQ-08:** AW and W may arrive in any order or simultaneously; write completes correctly.
- **REQ-09:** DUT-driven `VALID` and payload remain stable until handshake completes under arbitrary `READY` delays.
- **REQ-10:** Concurrent read and write complete without deadlock.
- **REQ-11:** Zero-gap back-to-back transactions complete correctly.
- **REQ-12:** Exactly one B per write and one R per read; no spurious responses.
- **REQ-13:** Unselected slave ports show no `VALID` activity.
- **REQ-14:** Reset asserted at any phase returns DUT to idle; next transaction succeeds.
- **REQ-15:** No X/Z on control signals, and none on payload while matching `VALID` is high.
- **REQ-16:** Every accepted transaction completes within latency bound if selected slave responds.
- **REQ-17 (Stretch, out of Config A scope):** Stuck slave timeout in DUT.

---

## 5. Category D Expected-Failure Mechanism

To validate SVA checkers (`EI-D1`..`EI-D8`) without false test failures:

1. `tb/tb_defs.sv` provides global SVA tracking state inside `axil_test_pkg`:
   - `g_sva_expected[string]` — associative array marking assertion IDs expected to fail in the current phase.
   - `g_sva_fail_cnt[string]` — counter incremented by `sva_record_fail(id, msg)` whenever assertion `id` fails.
   - `g_sva_unexpected_cnt` — counter incremented when an assertion fails while NOT in `g_sva_expected`.
2. Every SVA `assert property` in `sva/axil_protocol_checker.sv` and `sva/axil_route_checker.sv` calls `axil_test_pkg::sva_record_fail("<ID>", "<msg>")` in its `else` block.
3. If `g_sva_expected[id] == 1`, `sva_record_fail` logs `[SVA_EXP]` at `UVM_INFO` level (no `UVM_ERROR`) and increments `g_sva_fail_cnt[id]`. Otherwise it calls `` `uvm_error("SVA_FAIL", ...) `` and increments `g_sva_unexpected_cnt`.
4. `violation_selftest` declares each expected assertion ID before driving each Category D violation (`EI-D1`..`EI-D8`), clears `g_sva_expected`, applies a clean reset between violations, and passes only if every expected ID fired at least once (`g_sva_fail_cnt[id] > 0`) and `g_sva_unexpected_cnt == 0`.
