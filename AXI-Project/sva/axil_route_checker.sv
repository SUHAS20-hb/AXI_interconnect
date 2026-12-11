//------------------------------------------------------------------------------
// File:        sva/axil_route_checker.sv
// Holds:       DUT-specific routing & slave isolation SVA checker (A13, A14).
// Why:         Verifies forwarded addresses lie within target region i (REQ-02)
//              and unselected/unmapped accesses produce no slave VALID activity
//              (REQ-06, REQ-07, REQ-13).
// Connects to: sva/axil_bind.sv (bound to rtl/axil_interconnect.v).
//------------------------------------------------------------------------------

module axil_route_checker (
    input logic        aclk,
    input logic        aresetn,

    // Master-side interface signals
    input logic [31:0] s_axil_awaddr,
    input logic        s_axil_awvalid,
    input logic        s_axil_awready,
    input logic        s_axil_bvalid,
    input logic        s_axil_bready,
    input logic [31:0] s_axil_araddr,
    input logic        s_axil_arvalid,
    input logic        s_axil_arready,
    input logic        s_axil_rvalid,
    input logic        s_axil_rready,

    // Slave port 0
    input logic [31:0] m0_axil_awaddr,
    input logic        m0_axil_awvalid,
    input logic        m0_axil_wvalid,
    input logic [31:0] m0_axil_araddr,
    input logic        m0_axil_arvalid,

    // Slave port 1
    input logic [31:0] m1_axil_awaddr,
    input logic        m1_axil_awvalid,
    input logic        m1_axil_wvalid,
    input logic [31:0] m1_axil_araddr,
    input logic        m1_axil_arvalid,

    // Slave port 2
    input logic [31:0] m2_axil_awaddr,
    input logic        m2_axil_awvalid,
    input logic        m2_axil_wvalid,
    input logic [31:0] m2_axil_araddr,
    input logic        m2_axil_arvalid
);
    import axil_test_pkg::*;

    bit exp_wr_active[3];
    bit exp_rd_active[3];

    always @(posedge aclk) begin
        if (!aresetn) begin
            for (int i = 0; i < 3; i++) begin
                exp_wr_active[i] <= 1'b0;
                exp_rd_active[i] <= 1'b0;
            end
        end else begin
            if (s_axil_awvalid && s_axil_awready) begin
                axil_target_e t = decode_addr(s_axil_awaddr);
                if (t != TGT_UNMAPPED)
                    exp_wr_active[int'(t)] <= 1'b1;
            end
            if (s_axil_bvalid && s_axil_bready) begin
                for (int i = 0; i < 3; i++)
                    exp_wr_active[i] <= 1'b0;
            end

            if (s_axil_arvalid && s_axil_arready) begin
                axil_target_e t = decode_addr(s_axil_araddr);
                if (t != TGT_UNMAPPED)
                    exp_rd_active[int'(t)] <= 1'b1;
            end
            if (s_axil_rvalid && s_axil_rready) begin
                for (int i = 0; i < 3; i++)
                    exp_rd_active[i] <= 1'b0;
            end
        end
    end

    // A13: Forwarded address on slave port i lies inside region i (REQ-02).
    A13_s0_aw: assert property (@(posedge aclk) disable iff (!aresetn)
        m0_axil_awvalid |-> (decode_addr(m0_axil_awaddr) == TGT_S0))
        else sva_record_fail("A13", "S0 AWADDR out of region");
    A13_s0_ar: assert property (@(posedge aclk) disable iff (!aresetn)
        m0_axil_arvalid |-> (decode_addr(m0_axil_araddr) == TGT_S0))
        else sva_record_fail("A13", "S0 ARADDR out of region");

    A13_s1_aw: assert property (@(posedge aclk) disable iff (!aresetn)
        m1_axil_awvalid |-> (decode_addr(m1_axil_awaddr) == TGT_S1))
        else sva_record_fail("A13", "S1 AWADDR out of region");
    A13_s1_ar: assert property (@(posedge aclk) disable iff (!aresetn)
        m1_axil_arvalid |-> (decode_addr(m1_axil_araddr) == TGT_S1))
        else sva_record_fail("A13", "S1 ARADDR out of region");

    A13_s2_aw: assert property (@(posedge aclk) disable iff (!aresetn)
        m2_axil_awvalid |-> (decode_addr(m2_axil_awaddr) == TGT_S2))
        else sva_record_fail("A13", "S2 AWADDR out of region");
    A13_s2_ar: assert property (@(posedge aclk) disable iff (!aresetn)
        m2_axil_arvalid |-> (decode_addr(m2_axil_araddr) == TGT_S2))
        else sva_record_fail("A13", "S2 ARADDR out of region");

    // A14: Unselected/unmapped slave ports show no VALID activity (REQ-06, REQ-07, REQ-13).
    A14_s0_wr_iso: assert property (@(posedge aclk) disable iff (!aresetn)
        !exp_wr_active[0] |-> (!m0_axil_awvalid && !m0_axil_wvalid))
        else sva_record_fail("A14", "Spurious write VALID on S0");
    A14_s0_rd_iso: assert property (@(posedge aclk) disable iff (!aresetn)
        !exp_rd_active[0] |-> !m0_axil_arvalid)
        else sva_record_fail("A14", "Spurious read VALID on S0");

    A14_s1_wr_iso: assert property (@(posedge aclk) disable iff (!aresetn)
        !exp_wr_active[1] |-> (!m1_axil_awvalid && !m1_axil_wvalid))
        else sva_record_fail("A14", "Spurious write VALID on S1");
    A14_s1_rd_iso: assert property (@(posedge aclk) disable iff (!aresetn)
        !exp_rd_active[1] |-> !m1_axil_arvalid)
        else sva_record_fail("A14", "Spurious read VALID on S1");

    A14_s2_wr_iso: assert property (@(posedge aclk) disable iff (!aresetn)
        !exp_wr_active[2] |-> (!m2_axil_awvalid && !m2_axil_wvalid))
        else sva_record_fail("A14", "Spurious write VALID on S2");
    A14_s2_rd_iso: assert property (@(posedge aclk) disable iff (!aresetn)
        !exp_rd_active[2] |-> !m2_axil_arvalid)
        else sva_record_fail("A14", "Spurious read VALID on S2");

endmodule
