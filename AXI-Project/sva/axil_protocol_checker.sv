//------------------------------------------------------------------------------
// File:        sva/axil_protocol_checker.sv
// Holds:       Parameterized AXI4-Lite SVA protocol checker (A01..A12, A15..A16,
//              and cover properties C01..C06).
// Why:         Enforces ARM IHI 0022 handshake, stability, ordering, no-EXOKAY,
//              reset-idle, X-free, and liveness rules on every interface (Sec 7).
// Connects to: sva/axil_bind.sv (bound to master and slave axil_if instances).
//------------------------------------------------------------------------------

module axil_protocol_checker #(
    parameter bit    IS_MASTER_SIDE = 1'b1,
    parameter string PORT_NAME      = "PORT"
) (
    input logic        aclk,
    input logic        aresetn,

    input logic [31:0] awaddr,
    input logic [2:0]  awprot,
    input logic        awvalid,
    input logic        awready,

    input logic [31:0] wdata,
    input logic [3:0]  wstrb,
    input logic        wvalid,
    input logic        wready,

    input logic [1:0]  bresp,
    input logic        bvalid,
    input logic        bready,

    input logic [31:0] araddr,
    input logic [2:0]  arprot,
    input logic        arvalid,
    input logic        arready,

    input logic [31:0] rdata,
    input logic [1:0]  rresp,
    input logic        rvalid,
    input logic        rready
);
    import axil_test_pkg::*;

    int unsigned aw_cnt;
    int unsigned w_cnt;
    int unsigned b_cnt;
    int unsigned ar_cnt;
    int unsigned r_cnt;
    int unsigned wr_wait_cnt;
    int unsigned rd_wait_cnt;
    bit          rst_seen_d1;

    always @(posedge aclk) begin
        if (!aresetn) begin
            aw_cnt      <= 0;
            w_cnt       <= 0;
            b_cnt       <= 0;
            ar_cnt      <= 0;
            r_cnt       <= 0;
            wr_wait_cnt <= 0;
            rd_wait_cnt <= 0;
            rst_seen_d1 <= 1'b1;
        end else begin
            rst_seen_d1 <= 1'b0;
            if (awvalid && awready) aw_cnt <= aw_cnt + 1;
            if (wvalid  && wready)  w_cnt  <= w_cnt  + 1;
            if (bvalid  && bready)  b_cnt  <= b_cnt  + 1;
            if (arvalid && arready) ar_cnt <= ar_cnt + 1;
            if (rvalid  && rready)  r_cnt  <= r_cnt  + 1;

            if (!g_sva_liveness_en || (bvalid && bready))
                wr_wait_cnt <= 0;
            else if ((aw_cnt > b_cnt) && (w_cnt > b_cnt) && !bvalid)
                wr_wait_cnt <= wr_wait_cnt + 1;

            if (!g_sva_liveness_en || (rvalid && rready))
                rd_wait_cnt <= 0;
            else if ((ar_cnt > r_cnt) && !rvalid)
                rd_wait_cnt <= rd_wait_cnt + 1;
        end
    end

    // A01: During and just after reset, VALID outputs are low (REQ-01).
    property p_a01_master_rst;
        @(posedge aclk)
        ((!aresetn && rst_seen_d1) || $rose(aresetn)) |-> (!awvalid && !wvalid && !arvalid);
    endproperty
    A01_master_rst: assert property (p_a01_master_rst)
        else sva_record_fail("A01", {PORT_NAME, ": master VALID high during/after reset"});

    property p_a01_slave_rst;
        @(posedge aclk)
        ((!aresetn && rst_seen_d1) || $rose(aresetn)) |-> (!bvalid && !rvalid);
    endproperty
    A01_slave_rst: assert property (p_a01_slave_rst)
        else sva_record_fail("A01", {PORT_NAME, ": slave VALID high during/after reset"});

    // A02: AWVALID holds until AWREADY (REQ-09).
    property p_a02_awvalid_stable;
        @(posedge aclk) disable iff (!aresetn)
        (awvalid && !awready) |=> awvalid;
    endproperty
    A02_awvalid_stable: assert property (p_a02_awvalid_stable)
        else sva_record_fail("A02", {PORT_NAME, ": AWVALID dropped before AWREADY"});

    // A03: AWADDR and AWPROT stable while AWVALID && !AWREADY (REQ-09).
    property p_a03_aw_payload_stable;
        @(posedge aclk) disable iff (!aresetn)
        (awvalid && !awready) |=> ($stable(awaddr) && $stable(awprot));
    endproperty
    A03_aw_payload_stable: assert property (p_a03_aw_payload_stable)
        else sva_record_fail("A03", {PORT_NAME, ": AWADDR/AWPROT changed while stalled"});

    // A04: WVALID holds until WREADY; WDATA and WSTRB stable while stalled (REQ-09).
    property p_a04_wvalid_stable;
        @(posedge aclk) disable iff (!aresetn)
        (wvalid && !wready) |=> wvalid;
    endproperty
    A04_wvalid_stable: assert property (p_a04_wvalid_stable)
        else sva_record_fail("A04", {PORT_NAME, ": WVALID dropped before WREADY"});

    property p_a04_w_payload_stable;
        @(posedge aclk) disable iff (!aresetn)
        (wvalid && !wready) |=> ($stable(wdata) && $stable(wstrb));
    endproperty
    A04_w_payload_stable: assert property (p_a04_w_payload_stable)
        else sva_record_fail("A04", {PORT_NAME, ": WDATA/WSTRB changed while stalled"});

    // A05: ARVALID holds until ARREADY; ARADDR and ARPROT stable while stalled (REQ-09).
    property p_a05_arvalid_stable;
        @(posedge aclk) disable iff (!aresetn)
        (arvalid && !arready) |=> arvalid;
    endproperty
    A05_arvalid_stable: assert property (p_a05_arvalid_stable)
        else sva_record_fail("A05", {PORT_NAME, ": ARVALID dropped before ARREADY"});

    property p_a05_ar_payload_stable;
        @(posedge aclk) disable iff (!aresetn)
        (arvalid && !arready) |=> ($stable(araddr) && $stable(arprot));
    endproperty
    A05_ar_payload_stable: assert property (p_a05_ar_payload_stable)
        else sva_record_fail("A05", {PORT_NAME, ": ARADDR/ARPROT changed while stalled"});

    // A06: BVALID holds until BREADY; BRESP stable while stalled (REQ-09).
    property p_a06_bvalid_stable;
        @(posedge aclk) disable iff (!aresetn)
        (bvalid && !bready) |=> bvalid;
    endproperty
    A06_bvalid_stable: assert property (p_a06_bvalid_stable)
        else sva_record_fail("A06", {PORT_NAME, ": BVALID dropped before BREADY"});

    property p_a06_bresp_stable;
        @(posedge aclk) disable iff (!aresetn)
        (bvalid && !bready) |=> $stable(bresp);
    endproperty
    A06_bresp_stable: assert property (p_a06_bresp_stable)
        else sva_record_fail("A06", {PORT_NAME, ": BRESP changed while stalled"});

    // A07: RVALID holds until RREADY; RDATA and RRESP stable while stalled (REQ-09).
    property p_a07_rvalid_stable;
        @(posedge aclk) disable iff (!aresetn)
        (rvalid && !rready) |=> rvalid;
    endproperty
    A07_rvalid_stable: assert property (p_a07_rvalid_stable)
        else sva_record_fail("A07", {PORT_NAME, ": RVALID dropped before RREADY"});

    property p_a07_r_payload_stable;
        @(posedge aclk) disable iff (!aresetn)
        (rvalid && !rready) |=> ($stable(rdata) && $stable(rresp));
    endproperty
    A07_r_payload_stable: assert property (p_a07_r_payload_stable)
        else sva_record_fail("A07", {PORT_NAME, ": RDATA/RRESP changed while stalled"});

    // A08: EXOKAY (2'b01) is forbidden in AXI4-Lite (ARM IHI 0022).
    property p_a08_no_exokay_b;
        @(posedge aclk) disable iff (!aresetn)
        bvalid |-> (bresp != 2'b01);
    endproperty
    A08_no_exokay_b: assert property (p_a08_no_exokay_b)
        else sva_record_fail("A08", {PORT_NAME, ": illegal BRESP=EXOKAY"});

    property p_a08_no_exokay_r;
        @(posedge aclk) disable iff (!aresetn)
        rvalid |-> (rresp != 2'b01);
    endproperty
    A08_no_exokay_r: assert property (p_a08_no_exokay_r)
        else sva_record_fail("A08", {PORT_NAME, ": illegal RRESP=EXOKAY"});

    // A09: BVALID not asserted until both AW and W handshakes completed (REQ-12).
    property p_a09_b_after_aw_w;
        @(posedge aclk) disable iff (!aresetn)
        bvalid |-> ((aw_cnt > b_cnt) && (w_cnt > b_cnt));
    endproperty
    A09_b_after_aw_w: assert property (p_a09_b_after_aw_w)
        else sva_record_fail("A09", {PORT_NAME, ": BVALID asserted before AW and W handshakes"});

    // A10: RVALID not asserted until AR handshake completed (REQ-12).
    property p_a10_r_after_ar;
        @(posedge aclk) disable iff (!aresetn)
        rvalid |-> (ar_cnt > r_cnt);
    endproperty
    A10_r_after_ar: assert property (p_a10_r_after_ar)
        else sva_record_fail("A10", {PORT_NAME, ": RVALID asserted before AR handshake"});

    // A11: Completed responses never exceed completed requests (REQ-12).
    property p_a11_no_spurious_resp;
        @(posedge aclk) disable iff (!aresetn)
        (b_cnt <= aw_cnt) && (b_cnt <= w_cnt) && (r_cnt <= ar_cnt);
    endproperty
    A11_no_spurious_resp: assert property (p_a11_no_spurious_resp)
        else sva_record_fail("A11", {PORT_NAME, ": response count exceeded request count"});

    // A12: No X or Z on control signals, nor on payload while matching VALID is high (REQ-15).
    property p_a12_ctrl_known;
        @(posedge aclk) disable iff (!aresetn)
        !$isunknown({awvalid, awready, wvalid, wready, bvalid, bready, arvalid, arready, rvalid, rready});
    endproperty
    A12_ctrl_known: assert property (p_a12_ctrl_known)
        else sva_record_fail("A12", {PORT_NAME, ": X/Z detected on control signals"});

    property p_a12_aw_known;
        @(posedge aclk) disable iff (!aresetn)
        awvalid |-> !$isunknown({awaddr, awprot});
    endproperty
    A12_aw_known: assert property (p_a12_aw_known)
        else sva_record_fail("A12", {PORT_NAME, ": X/Z on AW payload while AWVALID high"});

    property p_a12_w_known;
        @(posedge aclk) disable iff (!aresetn)
        wvalid |-> !$isunknown({wdata, wstrb});
    endproperty
    A12_w_known: assert property (p_a12_w_known)
        else sva_record_fail("A12", {PORT_NAME, ": X/Z on W payload while WVALID high"});

    property p_a12_b_known;
        @(posedge aclk) disable iff (!aresetn)
        bvalid |-> !$isunknown(bresp);
    endproperty
    A12_b_known: assert property (p_a12_b_known)
        else sva_record_fail("A12", {PORT_NAME, ": X/Z on BRESP while BVALID high"});

    property p_a12_ar_known;
        @(posedge aclk) disable iff (!aresetn)
        arvalid |-> !$isunknown({araddr, arprot});
    endproperty
    A12_ar_known: assert property (p_a12_ar_known)
        else sva_record_fail("A12", {PORT_NAME, ": X/Z on AR payload while ARVALID high"});

    property p_a12_r_known;
        @(posedge aclk) disable iff (!aresetn)
        rvalid |-> !$isunknown({rdata, rresp});
    endproperty
    A12_r_known: assert property (p_a12_r_known)
        else sva_record_fail("A12", {PORT_NAME, ": X/Z on R payload while RVALID high"});

    // A15 & A16: Bounded liveness on master side (REQ-16).
    generate
        if (IS_MASTER_SIDE) begin : gen_master_checks
            property p_a15_wr_liveness;
                @(posedge aclk) disable iff (!aresetn || !g_sva_liveness_en)
                ((aw_cnt > b_cnt) && (w_cnt > b_cnt) && !bvalid) |-> (wr_wait_cnt < g_sva_liveness_max);
            endproperty
            A15_wr_liveness: assert property (p_a15_wr_liveness)
                else sva_record_fail("A15", {PORT_NAME, ": write response liveness timeout"});

            property p_a16_rd_liveness;
                @(posedge aclk) disable iff (!aresetn || !g_sva_liveness_en)
                ((ar_cnt > r_cnt) && !rvalid) |-> (rd_wait_cnt < g_sva_liveness_max);
            endproperty
            A16_rd_liveness: assert property (p_a16_rd_liveness)
                else sva_record_fail("A16", {PORT_NAME, ": read response liveness timeout"});

            // C03: AW and W accepted in the same cycle (REQ-08).
            C03_aw_w_same_cycle: cover property (
                @(posedge aclk) disable iff (!aresetn)
                (awvalid && awready && wvalid && wready)
            );

            // C04: AW and AR accepted in the same cycle (REQ-10).
            C04_aw_ar_same_cycle: cover property (
                @(posedge aclk) disable iff (!aresetn)
                (awvalid && awready && arvalid && arready)
            );

            // C05: Zero-idle back-to-back write or read transactions (REQ-11).
            C05_b2b_wr: cover property (
                @(posedge aclk) disable iff (!aresetn)
                (bvalid && bready) ##1 awvalid
            );
            C05_b2b_rd: cover property (
                @(posedge aclk) disable iff (!aresetn)
                (rvalid && rready) ##1 arvalid
            );

            // C06: Reset asserted while any VALID is high (REQ-14).
            C06_rst_aw: cover property (@(posedge aclk) (!aresetn && awvalid));
            C06_rst_w:  cover property (@(posedge aclk) (!aresetn && wvalid));
            C06_rst_b:  cover property (@(posedge aclk) (!aresetn && bvalid));
            C06_rst_ar: cover property (@(posedge aclk) (!aresetn && arvalid));
            C06_rst_r:  cover property (@(posedge aclk) (!aresetn && rvalid));
        end
    endgenerate

    // C01: Zero-delay handshakes on all channels
    C01_zero_aw: cover property (@(posedge aclk) disable iff (!aresetn) ($rose(awvalid) && awready));
    C01_zero_w:  cover property (@(posedge aclk) disable iff (!aresetn) ($rose(wvalid)  && wready));
    C01_zero_b:  cover property (@(posedge aclk) disable iff (!aresetn) ($rose(bvalid)  && bready));
    C01_zero_ar: cover property (@(posedge aclk) disable iff (!aresetn) ($rose(arvalid) && arready));
    C01_zero_r:  cover property (@(posedge aclk) disable iff (!aresetn) ($rose(rvalid)  && rready));

    // C02: Stalled handshakes on all channels
    C02_stall_aw: cover property (@(posedge aclk) disable iff (!aresetn) (awvalid && !awready));
    C02_stall_w:  cover property (@(posedge aclk) disable iff (!aresetn) (wvalid  && !wready));
    C02_stall_b:  cover property (@(posedge aclk) disable iff (!aresetn) (bvalid  && !bready));
    C02_stall_ar: cover property (@(posedge aclk) disable iff (!aresetn) (arvalid && !arready));
    C02_stall_r:  cover property (@(posedge aclk) disable iff (!aresetn) (rvalid  && !rready));

endmodule
