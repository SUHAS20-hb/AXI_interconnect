//------------------------------------------------------------------------------
// File:        sva/axil_bind.sv
// Holds:       SVA bind directives attaching protocol and route checkers.
// Why:         Keeps assertion binding non-intrusive without editing RTL (Sec 7).
// Connects to: tb/top.sv, rtl/axil_interconnect.v, rtl/axil_if.sv, sva/.
//------------------------------------------------------------------------------

module axil_bind;

    bind top.m_if axil_protocol_checker #(
        .IS_MASTER_SIDE (1'b1),
        .PORT_NAME      ("MASTER")
    ) u_m_proto_chk (
        .aclk    (ACLK),
        .aresetn (ARESETn),
        .awaddr  (AWADDR),
        .awprot  (AWPROT),
        .awvalid (AWVALID),
        .awready (AWREADY),
        .wdata   (WDATA),
        .wstrb   (WSTRB),
        .wvalid  (WVALID),
        .wready  (WREADY),
        .bresp   (BRESP),
        .bvalid  (BVALID),
        .bready  (BREADY),
        .araddr  (ARADDR),
        .arprot  (ARPROT),
        .arvalid (ARVALID),
        .arready (ARREADY),
        .rdata   (RDATA),
        .rresp   (RRESP),
        .rvalid  (RVALID),
        .rready  (RREADY)
    );

    bind top.s_if_0 axil_protocol_checker #(
        .IS_MASTER_SIDE (1'b0),
        .PORT_NAME      ("SLV0")
    ) u_s0_proto_chk (
        .aclk    (ACLK),
        .aresetn (ARESETn),
        .awaddr  (AWADDR),
        .awprot  (AWPROT),
        .awvalid (AWVALID),
        .awready (AWREADY),
        .wdata   (WDATA),
        .wstrb   (WSTRB),
        .wvalid  (WVALID),
        .wready  (WREADY),
        .bresp   (BRESP),
        .bvalid  (BVALID),
        .bready  (BREADY),
        .araddr  (ARADDR),
        .arprot  (ARPROT),
        .arvalid (ARVALID),
        .arready (ARREADY),
        .rdata   (RDATA),
        .rresp   (RRESP),
        .rvalid  (RVALID),
        .rready  (RREADY)
    );

    bind top.s_if_1 axil_protocol_checker #(
        .IS_MASTER_SIDE (1'b0),
        .PORT_NAME      ("SLV1")
    ) u_s1_proto_chk (
        .aclk    (ACLK),
        .aresetn (ARESETn),
        .awaddr  (AWADDR),
        .awprot  (AWPROT),
        .awvalid (AWVALID),
        .awready (AWREADY),
        .wdata   (WDATA),
        .wstrb   (WSTRB),
        .wvalid  (WVALID),
        .wready  (WREADY),
        .bresp   (BRESP),
        .bvalid  (BVALID),
        .bready  (BREADY),
        .araddr  (ARADDR),
        .arprot  (ARPROT),
        .arvalid (ARVALID),
        .arready (ARREADY),
        .rdata   (RDATA),
        .rresp   (RRESP),
        .rvalid  (RVALID),
        .rready  (RREADY)
    );

    bind top.s_if_2 axil_protocol_checker #(
        .IS_MASTER_SIDE (1'b0),
        .PORT_NAME      ("SLV2")
    ) u_s2_proto_chk (
        .aclk    (ACLK),
        .aresetn (ARESETn),
        .awaddr  (AWADDR),
        .awprot  (AWPROT),
        .awvalid (AWVALID),
        .awready (AWREADY),
        .wdata   (WDATA),
        .wstrb   (WSTRB),
        .wvalid  (WVALID),
        .wready  (WREADY),
        .bresp   (BRESP),
        .bvalid  (BVALID),
        .bready  (BREADY),
        .araddr  (ARADDR),
        .arprot  (ARPROT),
        .arvalid (ARVALID),
        .arready (ARREADY),
        .rdata   (RDATA),
        .rresp   (RRESP),
        .rvalid  (RVALID),
        .rready  (RREADY)
    );

    bind axil_interconnect axil_route_checker u_route_chk (
        .aclk            (aclk),
        .aresetn         (aresetn),
        .s_axil_awaddr   (s_axil_awaddr),
        .s_axil_awvalid  (s_axil_awvalid),
        .s_axil_awready  (s_axil_awready),
        .s_axil_bvalid   (s_axil_bvalid),
        .s_axil_bready   (s_axil_bready),
        .s_axil_araddr   (s_axil_araddr),
        .s_axil_arvalid  (s_axil_arvalid),
        .s_axil_arready  (s_axil_arready),
        .s_axil_rvalid   (s_axil_rvalid),
        .s_axil_rready   (s_axil_rready),
        .m0_axil_awaddr  (m0_axil_awaddr),
        .m0_axil_awvalid (m0_axil_awvalid),
        .m0_axil_wvalid  (m0_axil_wvalid),
        .m0_axil_araddr  (m0_axil_araddr),
        .m0_axil_arvalid (m0_axil_arvalid),
        .m1_axil_awaddr  (m1_axil_awaddr),
        .m1_axil_awvalid (m1_axil_awvalid),
        .m1_axil_wvalid  (m1_axil_wvalid),
        .m1_axil_araddr  (m1_axil_araddr),
        .m1_axil_arvalid (m1_axil_arvalid),
        .m2_axil_awaddr  (m2_axil_awaddr),
        .m2_axil_awvalid (m2_axil_awvalid),
        .m2_axil_wvalid  (m2_axil_wvalid),
        .m2_axil_araddr  (m2_axil_araddr),
        .m2_axil_arvalid (m2_axil_arvalid)
    );

endmodule
