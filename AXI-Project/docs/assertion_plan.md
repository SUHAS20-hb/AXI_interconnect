# Assertion Plan (`docs/assertion_plan.md`)

All assertions follow ARM IHI 0022 (AXI4-Lite) and use `disable iff (!aresetn)`. Protocol assertions live in `sva/axil_protocol_checker.sv` (parameterized by `IS_MASTER_SIDE` and `PORT_NAME`) and bind to `top.m_if` and `top.s_if[0..2]`. Routing assertions live in `sva/axil_route_checker.sv` and bind to `top`.

## 1. Assertions (A01–A16)

| ID | Plain-English Property | Applies To | Req | Expected BUG / Cat-D Trigger |
|---|---|---|---|---|
| A01 | During reset (after 1st reset clock) and on reset deassertion (`$rose(aresetn)`), all driven `VALID` signals are `0`. | Both sides | REQ-01 | `BUG-11` |
| A02 | `AWVALID` once high remains high until `AWREADY` is high. | Master-driven | REQ-09 | `EI-D1` |
| A03 | `AWADDR` and `AWPROT` stay stable while `AWVALID && !AWREADY`. | Master-driven | REQ-09 | `EI-D2` |
| A04 | `WVALID` holds until `WREADY`; `WDATA` and `WSTRB` stay stable while `WVALID && !WREADY`. | Master-driven | REQ-09 | `EI-D3`, `BUG-15` |
| A05 | `ARVALID` holds until `ARREADY`; `ARADDR` and `ARPROT` stay stable while `ARVALID && !ARREADY`. | Master-driven | REQ-09 | — |
| A06 | `BVALID` holds until `BREADY`; `BRESP` stays stable while `BVALID && !BREADY`. | Slave-driven | REQ-09 | `EI-D7`, `BUG-09` |
| A07 | `RVALID` holds until `RREADY`; `RDATA` and `RRESP` stay stable while `RVALID && !RREADY`. | Slave-driven | REQ-09 | — |
| A08 | `BRESP` and `RRESP` are never `EXOKAY` (`2'b01`) when respective `VALID` is high. | Slave-driven | ARM Spec | `EI-D6` |
| A09 | `BVALID` is not asserted until both `AW` and `W` handshakes of that write have completed (`aw_cnt > b_cnt && w_cnt > b_cnt`). | Slave-driven | REQ-12 | `EI-D4` |
| A10 | `RVALID` is not asserted until the `AR` handshake has completed (`ar_cnt > r_cnt`). | Slave-driven | REQ-12 | `EI-D5` |
| A11 | Total `B` handshakes never exceed `min(AW, W)` handshakes; total `R` handshakes never exceed `AR` handshakes. | Slave-driven | REQ-12 | Spurious responses |
| A12 | No X/Z on `VALID`/`READY` after reset; no X/Z on payload (`ADDR`, `PROT`, `DATA`, `STRB`, `RESP`) while matching `VALID` is high. | All | REQ-15 | `EI-D8` |
| A13 | Forwarded `AWADDR`/`ARADDR` on slave port *i* lies strictly inside region *i*. | DUT slave ports | REQ-02 | `BUG-01`, `BUG-02` |
| A14 | Slave port *i* shows no `AWVALID`/`WVALID`/`ARVALID` when no active master transaction targets slave *i*. | DUT slave ports | REQ-13, REQ-06, REQ-07 | Misrouting / unmapped leak |
| A15 | Bounded write liveness: completed AW+W pair receives `BVALID` within `g_sva_liveness_max` cycles (disabled when `!g_sva_liveness_en`). | Master side | REQ-16 | `BUG-10`, `BUG-13` |
| A16 | Bounded read liveness: completed AR handshake receives `RVALID` within `g_sva_liveness_max` cycles. | Master side | REQ-16 | `BUG-10` |

## 2. Cover Properties (C01–C06)

| ID | Cover Property | Applies To | Req |
|---|---|---|---|
| C01 | Zero-delay handshake (`VALID && READY` on the rising edge of `VALID`) on AW, W, B, AR, R. | All interfaces | — |
| C02 | Stalled handshake (`VALID && !READY` held before handshake) on AW, W, B, AR, R. | All interfaces | — |
| C03 | `AW` and `W` handshakes complete in the same clock cycle. | Master side | REQ-08 |
| C04 | `AW` and `AR` handshakes complete in the same clock cycle. | Master side | REQ-10 |
| C05 | Back-to-back zero-idle transaction start (`B` handshake followed next cycle by `AWVALID`, or `R` handshake followed next cycle by `ARVALID`). | Master side | REQ-11 |
| C06 | Reset asserted (`!ARESETn`) while `AWVALID`, `WVALID`, `BVALID`, `ARVALID`, or `RVALID` is high. | Master side | REQ-14 |
