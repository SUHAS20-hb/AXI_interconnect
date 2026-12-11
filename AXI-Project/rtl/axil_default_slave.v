//------------------------------------------------------------------------------
// File:        rtl/axil_default_slave.v
// Holds:       Internal AXI4-Lite default (decode error) slave RTL.
// Why:         Implements REQ-06 and REQ-07 for unmapped addresses without
//              driving any external slave port (REQ-13, D7, D8).
// Connects to: Instantiated inside rtl/axil_interconnect.v as target 2'd3.
//------------------------------------------------------------------------------

module axil_default_slave (
    input  wire        aclk,
    input  wire        aresetn,

    // Write address channel
    input  wire [31:0] s_axil_awaddr,
    input  wire [2:0]  s_axil_awprot,
    input  wire        s_axil_awvalid,
    output wire        s_axil_awready,

    // Write data channel
    input  wire [31:0] s_axil_wdata,
    input  wire [3:0]  s_axil_wstrb,
    input  wire        s_axil_wvalid,
    output wire        s_axil_wready,

    // Write response channel
    output reg  [1:0]  s_axil_bresp,
    output reg         s_axil_bvalid,
    input  wire        s_axil_bready,

    // Read address channel
    input  wire [31:0] s_axil_araddr,
    input  wire [2:0]  s_axil_arprot,
    input  wire        s_axil_arvalid,
    output wire        s_axil_arready,

    // Read data channel
    output reg  [31:0] s_axil_rdata,
    output reg  [1:0]  s_axil_rresp,
    output reg         s_axil_rvalid,
    input  wire        s_axil_rready
);

    localparam [1:0] RESP_OKAY   = 2'b00;
    localparam [1:0] RESP_DECERR = 2'b11;

    reg aw_seen;
    reg w_seen;

    wire aw_hs = s_axil_awvalid && s_axil_awready;
    wire w_hs  = s_axil_wvalid  && s_axil_wready;

    // Ready only depends on registered state, never combinationally on VALID (ARM IHI 0022).
    assign s_axil_awready = !aw_seen && !s_axil_bvalid;
    assign s_axil_wready  = !w_seen  && !s_axil_bvalid;
    assign s_axil_arready = !s_axil_rvalid;

    // Unused address/data inputs kept explicit for clean lint/ports (D7, D8: drop write payload).
    wire unused_ok = &{1'b0, s_axil_awaddr, s_axil_awprot, s_axil_wdata, s_axil_wstrb,
                       s_axil_araddr, s_axil_arprot};

    // Write path: accept AW and W in any order, drop data, return DECERR (D7, REQ-06).
    always @(posedge aclk) begin
        if (!aresetn) begin
            aw_seen       <= 1'b0;
            w_seen        <= 1'b0;
            s_axil_bvalid <= 1'b0;
            s_axil_bresp  <= RESP_OKAY;
        end else begin
            if (s_axil_bvalid) begin
                if (s_axil_bready) begin
                    s_axil_bvalid <= 1'b0;
                    aw_seen       <= 1'b0;
                    w_seen        <= 1'b0;
                end
            end else begin
                if (aw_hs)
                    aw_seen <= 1'b1;
                if (w_hs)
                    w_seen  <= 1'b1;

                // Trigger BVALID once both AW and W handshakes have occurred.
                if ((aw_seen || aw_hs) && (w_seen || w_hs)) begin
                    s_axil_bvalid <= 1'b1;
`ifdef BUG_05
                    // BUG-05: Unmapped write erroneously returns OKAY instead of DECERR.
                    s_axil_bresp  <= RESP_OKAY;
`else
                    s_axil_bresp  <= RESP_DECERR;
`endif
                end
            end
        end
    end

    // Read path: accept AR, return RDATA = 0 and RRESP = DECERR (D8, REQ-07).
    always @(posedge aclk) begin
        if (!aresetn) begin
            s_axil_rvalid <= 1'b0;
            s_axil_rdata  <= 32'h0000_0000;
            s_axil_rresp  <= RESP_OKAY;
        end else begin
            if (s_axil_rvalid) begin
                if (s_axil_rready) begin
                    s_axil_rvalid <= 1'b0;
                end
            end else if (s_axil_arvalid && s_axil_arready) begin
                s_axil_rvalid <= 1'b1;
                s_axil_rdata  <= 32'h0000_0000;
`ifdef BUG_05
                // BUG-05: Unmapped read erroneously returns OKAY instead of DECERR.
                s_axil_rresp  <= RESP_OKAY;
`else
                s_axil_rresp  <= RESP_DECERR;
`endif
            end
        end
    end

endmodule
