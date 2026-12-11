//------------------------------------------------------------------------------
// File:        tb/top.sv
// Holds:       Top-level simulation module: clock, synchronous reset, DUT,
//              master/slave interfaces, UVM config_db wiring, and run_test().
// Why:         Connects physical RTL pins to virtual interfaces (Section 12.1).
// Connects to: rtl/axil_interconnect.v, rtl/axil_if.sv, test/axil_test_pkg.sv.
//------------------------------------------------------------------------------

module top;
    import uvm_pkg::*;
    import axil_test_pkg::*;
    `include "uvm_macros.svh"

    logic ACLK;
    logic ARESETn;

    // 100 MHz clock
    initial ACLK = 1'b0;
    always #5 ACLK = ~ACLK;

    // Single synchronous active-low reset driven by axil_reset_ctrl via g_rst_req (D13).
    initial ARESETn = 1'b0;
    always @(posedge ACLK) ARESETn <= !g_rst_req;

    // Master-side and 3 slave-side AXI4-Lite interfaces
    axil_if m_if   (ACLK, ARESETn);
    axil_if s_if_0 (ACLK, ARESETn);
    axil_if s_if_1 (ACLK, ARESETn);
    axil_if s_if_2 (ACLK, ARESETn);

    // DUT instantiation
    axil_interconnect dut (
        .aclk           (ACLK),
        .aresetn        (ARESETn),

        .s_axil_awaddr  (m_if.AWADDR),
        .s_axil_awprot  (m_if.AWPROT),
        .s_axil_awvalid (m_if.AWVALID),
        .s_axil_awready (m_if.AWREADY),
        .s_axil_wdata   (m_if.WDATA),
        .s_axil_wstrb   (m_if.WSTRB),
        .s_axil_wvalid  (m_if.WVALID),
        .s_axil_wready  (m_if.WREADY),
        .s_axil_bresp   (m_if.BRESP),
        .s_axil_bvalid  (m_if.BVALID),
        .s_axil_bready  (m_if.BREADY),
        .s_axil_araddr  (m_if.ARADDR),
        .s_axil_arprot  (m_if.ARPROT),
        .s_axil_arvalid (m_if.ARVALID),
        .s_axil_arready (m_if.ARREADY),
        .s_axil_rdata   (m_if.RDATA),
        .s_axil_rresp   (m_if.RRESP),
        .s_axil_rvalid  (m_if.RVALID),
        .s_axil_rready  (m_if.RREADY),

        .m0_axil_awaddr (s_if_0.AWADDR),
        .m0_axil_awprot (s_if_0.AWPROT),
        .m0_axil_awvalid(s_if_0.AWVALID),
        .m0_axil_awready(s_if_0.AWREADY),
        .m0_axil_wdata  (s_if_0.WDATA),
        .m0_axil_wstrb  (s_if_0.WSTRB),
        .m0_axil_wvalid (s_if_0.WVALID),
        .m0_axil_wready (s_if_0.WREADY),
        .m0_axil_bresp  (s_if_0.BRESP),
        .m0_axil_bvalid (s_if_0.BVALID),
        .m0_axil_bready (s_if_0.BREADY),
        .m0_axil_araddr (s_if_0.ARADDR),
        .m0_axil_arprot (s_if_0.ARPROT),
        .m0_axil_arvalid(s_if_0.ARVALID),
        .m0_axil_arready(s_if_0.ARREADY),
        .m0_axil_rdata  (s_if_0.RDATA),
        .m0_axil_rresp  (s_if_0.RRESP),
        .m0_axil_rvalid (s_if_0.RVALID),
        .m0_axil_rready (s_if_0.RREADY),

        .m1_axil_awaddr (s_if_1.AWADDR),
        .m1_axil_awprot (s_if_1.AWPROT),
        .m1_axil_awvalid(s_if_1.AWVALID),
        .m1_axil_awready(s_if_1.AWREADY),
        .m1_axil_wdata  (s_if_1.WDATA),
        .m1_axil_wstrb  (s_if_1.WSTRB),
        .m1_axil_wvalid (s_if_1.WVALID),
        .m1_axil_wready (s_if_1.WREADY),
        .m1_axil_bresp  (s_if_1.BRESP),
        .m1_axil_bvalid (s_if_1.BVALID),
        .m1_axil_bready (s_if_1.BREADY),
        .m1_axil_araddr (s_if_1.ARADDR),
        .m1_axil_arprot (s_if_1.ARPROT),
        .m1_axil_arvalid(s_if_1.ARVALID),
        .m1_axil_arready(s_if_1.ARREADY),
        .m1_axil_rdata  (s_if_1.RDATA),
        .m1_axil_rresp  (s_if_1.RRESP),
        .m1_axil_rvalid (s_if_1.RVALID),
        .m1_axil_rready (s_if_1.RREADY),

        .m2_axil_awaddr (s_if_2.AWADDR),
        .m2_axil_awprot (s_if_2.AWPROT),
        .m2_axil_awvalid(s_if_2.AWVALID),
        .m2_axil_awready(s_if_2.AWREADY),
        .m2_axil_wdata  (s_if_2.WDATA),
        .m2_axil_wstrb  (s_if_2.WSTRB),
        .m2_axil_wvalid (s_if_2.WVALID),
        .m2_axil_wready (s_if_2.WREADY),
        .m2_axil_bresp  (s_if_2.BRESP),
        .m2_axil_bvalid (s_if_2.BVALID),
        .m2_axil_bready (s_if_2.BREADY),
        .m2_axil_araddr (s_if_2.ARADDR),
        .m2_axil_arprot (s_if_2.ARPROT),
        .m2_axil_arvalid(s_if_2.ARVALID),
        .m2_axil_arready(s_if_2.ARREADY),
        .m2_axil_rdata  (s_if_2.RDATA),
        .m2_axil_rresp  (s_if_2.RRESP),
        .m2_axil_rvalid (s_if_2.RVALID),
        .m2_axil_rready (s_if_2.RREADY)
    );

    initial begin
        uvm_config_db#(virtual axil_if)::set(null, "uvm_test_top", "m_vif",  m_if);
        uvm_config_db#(virtual axil_if)::set(null, "uvm_test_top", "s0_vif", s_if_0);
        uvm_config_db#(virtual axil_if)::set(null, "uvm_test_top", "s1_vif", s_if_1);
        uvm_config_db#(virtual axil_if)::set(null, "uvm_test_top", "s2_vif", s_if_2);
        run_test();
    end

endmodule
