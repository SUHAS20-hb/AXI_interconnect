# Design & Verification Decision Log (`docs/decisions.md`)

All changes to frozen Section 3 decisions or architecture assumptions are recorded here with date and rationale.

| Date | Decision ID | Change / Entry | Rationale |
|---|---|---|---|
| 2026-12-10 | D1–D15, D17 | Froze initial Config A parameters per `AXI_LITE_UVM_PROJECT.md` Section 3 defaults. | Baseline verification scope for M0. |
| 2026-12-10 | D16 | Froze simulator target to **Synopsys VCS** (`-sverilog -ntb_opts uvm-1.2`, `urg` coverage reports). | User selected VCS as target simulation flow. |
| 2026-12-10 | DUT (2.1) | Selected minimal self-contained Verilog-2001 DUT (`rtl/axil_interconnect.v`, `rtl/axil_default_slave.v`) with `` `ifdef BUG_01 ``..`BUG_15` switches. | Keeps project self-contained and enables clean per-bug sweep. |
| 2026-12-10 | D12 | Documented unaligned address handling: DUT forwards full `addr[31:0]`; slave memory word-indexes via `{addr[31:2], 2'b00}` and updates byte lanes strictly via `WSTRB`. | Matches ARM IHI 0022 word-bus byte-strobe semantics while verifying bit-exact address pass-through. |
| 2026-12-10 | Layout (12) | Placed `rtl/`, `sim/`, `wr_Agent_top/`, `rd_Agent_top/`, `slave_Agent_top/`, `test/`, `tb/`, `sva/`, `scripts/`, `docs/`, `results/` directly in workspace root `AXI-Project/`. | Matches user layout preference. |
| 2026-12-10 | Cat-D (6.4) | Chose shared SVA tracker (`g_sva_expected`, `g_sva_fail_cnt`, `sva_record_fail`) in `tb_defs.sv` imported by `sva/`. | Avoids cross-module hierarchy hacks and cleanly integrates with UVM report server. |
