//------------------------------------------------------------------------------
// File:        rtl/axil_interconnect.v
// Holds:       1-master to 3-slave AXI4-Lite interconnect DUT with address
//              decoder, independent write/read FSMs, default slave, and
//              compile-time BUG_01..BUG_15 injection switches.
// Why:         Core DUT verified by the UVM environment (Sections 4 & 10).
// Connects to: tb/top.sv (m_if on s_axil_*, s_if[0..2] on m0/m1/m2_axil_*).
//------------------------------------------------------------------------------

module axil_interconnect (
    input  wire        aclk,
    input  wire        aresetn,

    // Master-facing port (DUT acts as AXI4-Lite slave to TB master agents)
    input  wire [31:0] s_axil_awaddr,
    input  wire [2:0]  s_axil_awprot,
    input  wire        s_axil_awvalid,
    output wire        s_axil_awready,

    input  wire [31:0] s_axil_wdata,
    input  wire [3:0]  s_axil_wstrb,
    input  wire        s_axil_wvalid,
    output wire        s_axil_wready,

    output wire [1:0]  s_axil_bresp,
    output wire        s_axil_bvalid,
    input  wire        s_axil_bready,

    input  wire [31:0] s_axil_araddr,
    input  wire [2:0]  s_axil_arprot,
    input  wire        s_axil_arvalid,
    output wire        s_axil_arready,

    output wire [31:0] s_axil_rdata,
    output wire [1:0]  s_axil_rresp,
    output wire        s_axil_rvalid,
    input  wire        s_axil_rready,

    // Slave port 0: 0x0000_0000 .. 0x0000_0FFF
    output wire [31:0] m0_axil_awaddr,
    output wire [2:0]  m0_axil_awprot,
    output wire        m0_axil_awvalid,
    input  wire        m0_axil_awready,
    output wire [31:0] m0_axil_wdata,
    output wire [3:0]  m0_axil_wstrb,
    output wire        m0_axil_wvalid,
    input  wire        m0_axil_wready,
    input  wire [1:0]  m0_axil_bresp,
    input  wire        m0_axil_bvalid,
    output wire        m0_axil_bready,
    output wire [31:0] m0_axil_araddr,
    output wire [2:0]  m0_axil_arprot,
    output wire        m0_axil_arvalid,
    input  wire        m0_axil_arready,
    input  wire [31:0] m0_axil_rdata,
    input  wire [1:0]  m0_axil_rresp,
    input  wire        m0_axil_rvalid,
    output wire        m0_axil_rready,

    // Slave port 1: 0x0000_1000 .. 0x0000_1FFF
    output wire [31:0] m1_axil_awaddr,
    output wire [2:0]  m1_axil_awprot,
    output wire        m1_axil_awvalid,
    input  wire        m1_axil_awready,
    output wire [31:0] m1_axil_wdata,
    output wire [3:0]  m1_axil_wstrb,
    output wire        m1_axil_wvalid,
    input  wire        m1_axil_wready,
    input  wire [1:0]  m1_axil_bresp,
    input  wire        m1_axil_bvalid,
    output wire        m1_axil_bready,
    output wire [31:0] m1_axil_araddr,
    output wire [2:0]  m1_axil_arprot,
    output wire        m1_axil_arvalid,
    input  wire        m1_axil_arready,
    input  wire [31:0] m1_axil_rdata,
    input  wire [1:0]  m1_axil_rresp,
    input  wire        m1_axil_rvalid,
    output wire        m1_axil_rready,

    // Slave port 2: 0x0000_4000 .. 0x0000_7FFF
    output wire [31:0] m2_axil_awaddr,
    output wire [2:0]  m2_axil_awprot,
    output wire        m2_axil_awvalid,
    input  wire        m2_axil_awready,
    output wire [31:0] m2_axil_wdata,
    output wire [3:0]  m2_axil_wstrb,
    output wire        m2_axil_wvalid,
    input  wire        m2_axil_wready,
    input  wire [1:0]  m2_axil_bresp,
    input  wire        m2_axil_bvalid,
    output wire        m2_axil_bready,
    output wire [31:0] m2_axil_araddr,
    output wire [2:0]  m2_axil_arprot,
    output wire        m2_axil_arvalid,
    input  wire        m2_axil_arready,
    input  wire [31:0] m2_axil_rdata,
    input  wire [1:0]  m2_axil_rresp,
    input  wire        m2_axil_rvalid,
    output wire        m2_axil_rready
);

    localparam [1:0] TGT_S0      = 2'd0;
    localparam [1:0] TGT_S1      = 2'd1;
    localparam [1:0] TGT_S2      = 2'd2;
    localparam [1:0] TGT_DEFAULT = 2'd3;

    localparam [1:0] RESP_OKAY   = 2'b00;
    localparam [1:0] RESP_SLVERR = 2'b10;

    localparam [1:0] WR_COLLECT  = 2'd0;
    localparam [1:0] WR_FWD      = 2'd1;
    localparam [1:0] WR_RESP     = 2'd2;

    localparam [1:0] RD_IDLE     = 2'd0;
    localparam [1:0] RD_FWD      = 2'd1;
    localparam [1:0] RD_RESP     = 2'd2;

    // -------------------------------------------------------------------------
    // Address decode (Section 4.2)
    // -------------------------------------------------------------------------
    function [1:0] decode_target;
        input [31:0] addr;
        reg   [31:0] eff_addr;
        begin
`ifdef BUG_02
            // BUG-02: Ignore upper 16 bits so high unmapped addresses alias into mapped slaves.
            eff_addr = {16'h0000, addr[15:0]};
`else
            eff_addr = addr;
`endif
`ifdef BUG_01
            // BUG-01: Upper word boundary exclusive (< last word) instead of inclusive.
            if (eff_addr < 32'h0000_0FFC)
                decode_target = TGT_S0;
            else if (eff_addr >= 32'h0000_1000 && eff_addr < 32'h0000_1FFC)
                decode_target = TGT_S1;
            else if (eff_addr >= 32'h0000_4000 && eff_addr < 32'h0000_7FFC)
                decode_target = TGT_S2;
            else
                decode_target = TGT_DEFAULT;
`else
            if (eff_addr <= 32'h0000_0FFF)
                decode_target = TGT_S0;
            else if (eff_addr >= 32'h0000_1000 && eff_addr <= 32'h0000_1FFF)
                decode_target = TGT_S1;
            else if (eff_addr >= 32'h0000_4000 && eff_addr <= 32'h0000_7FFF)
                decode_target = TGT_S2;
            else
                decode_target = TGT_DEFAULT;
`endif
        end
    endfunction

    // -------------------------------------------------------------------------
    // Internal default slave wires (target 2'd3)
    // -------------------------------------------------------------------------
    wire [31:0] def_awaddr;
    wire [2:0]  def_awprot;
    wire        def_awvalid;
    wire        def_awready;
    wire [31:0] def_wdata;
    wire [3:0]  def_wstrb;
    wire        def_wvalid;
    wire        def_wready;
    wire [1:0]  def_bresp;
    wire        def_bvalid;
    wire        def_bready;
    wire [31:0] def_araddr;
    wire [2:0]  def_arprot;
    wire        def_arvalid;
    wire        def_arready;
    wire [31:0] def_rdata;
    wire [1:0]  def_rresp;
    wire        def_rvalid;
    wire        def_rready;

    axil_default_slave u_default_slave (
        .aclk           (aclk),
        .aresetn        (aresetn),
        .s_axil_awaddr  (def_awaddr),
        .s_axil_awprot  (def_awprot),
        .s_axil_awvalid (def_awvalid),
        .s_axil_awready (def_awready),
        .s_axil_wdata   (def_wdata),
        .s_axil_wstrb   (def_wstrb),
        .s_axil_wvalid  (def_wvalid),
        .s_axil_wready  (def_wready),
        .s_axil_bresp   (def_bresp),
        .s_axil_bvalid  (def_bvalid),
        .s_axil_bready  (def_bready),
        .s_axil_araddr  (def_araddr),
        .s_axil_arprot  (def_arprot),
        .s_axil_arvalid (def_arvalid),
        .s_axil_arready (def_arready),
        .s_axil_rdata   (def_rdata),
        .s_axil_rresp   (def_rresp),
        .s_axil_rvalid  (def_rvalid),
        .s_axil_rready  (def_rready)
    );

    // -------------------------------------------------------------------------
    // Write path state & routing (REQ-02, REQ-03, REQ-05, REQ-06, REQ-08)
    // -------------------------------------------------------------------------
    reg [1:0]  wr_state;
    reg [1:0]  wr_target_r;
    reg        aw_got;
    reg        w_got;
    reg [31:0] awaddr_r;
    reg [2:0]  awprot_r;
    reg [31:0] wdata_r;
    reg [3:0]  wstrb_r;
    reg        m_awvalid_r;
    reg        m_wvalid_r;
`ifdef BUG_09
    reg        bug09_stalled_r;
`endif

    wire s_aw_hs = s_axil_awvalid && s_axil_awready;
    wire s_w_hs  = s_axil_wvalid  && s_axil_wready;

    assign s_axil_awready = (wr_state == WR_COLLECT) && !aw_got;
`ifdef BUG_13
    // BUG-13: Unmapped write fails to accept W once AW is decoded as unmapped.
    assign s_axil_wready  = (wr_state == WR_COLLECT) && !w_got &&
                            !(aw_got && (wr_target_r == TGT_DEFAULT));
`else
    assign s_axil_wready  = (wr_state == WR_COLLECT) && !w_got;
`endif

    reg        sel_awready;
    reg        sel_wready;
    reg        sel_bvalid;
    reg [1:0]  sel_bresp;

    always @(*) begin
        case (wr_target_r)
            TGT_S0: begin
                sel_awready = m0_axil_awready;
                sel_wready  = m0_axil_wready;
                sel_bvalid  = m0_axil_bvalid;
                sel_bresp   = m0_axil_bresp;
            end
            TGT_S1: begin
                sel_awready = m1_axil_awready;
                sel_wready  = m1_axil_wready;
                sel_bvalid  = m1_axil_bvalid;
                sel_bresp   = m1_axil_bresp;
            end
            TGT_S2: begin
                sel_awready = m2_axil_awready;
                sel_wready  = m2_axil_wready;
                sel_bvalid  = m2_axil_bvalid;
                sel_bresp   = m2_axil_bresp;
            end
            default: begin
                sel_awready = def_awready;
                sel_wready  = def_wready;
                sel_bvalid  = def_bvalid;
                sel_bresp   = def_bresp;
            end
        endcase
    end

    wire [2:0] fwd_awprot;
    wire [3:0] fwd_wstrb;

`ifdef BUG_12
    // BUG-12: AWPROT dropped to zero.
    assign fwd_awprot = 3'b000;
`else
    assign fwd_awprot = awprot_r;
`endif

`ifdef BUG_03
    // BUG-03: WSTRB forced to all-ones.
    assign fwd_wstrb = 4'b1111;
`elsif BUG_04
    // BUG-04: WSTRB byte-lane order reversed.
    assign fwd_wstrb = {wstrb_r[0], wstrb_r[1], wstrb_r[2], wstrb_r[3]};
`else
    assign fwd_wstrb = wstrb_r;
`endif

    // Gate VALID strictly to selected port (REQ-02, REQ-13).
    assign m0_axil_awvalid = (wr_state == WR_FWD) && (wr_target_r == TGT_S0) && m_awvalid_r;
    assign m1_axil_awvalid = (wr_state == WR_FWD) && (wr_target_r == TGT_S1) && m_awvalid_r;
    assign m2_axil_awvalid = (wr_state == WR_FWD) && (wr_target_r == TGT_S2) && m_awvalid_r;
    assign def_awvalid     = (wr_state == WR_FWD) && (wr_target_r == TGT_DEFAULT) && m_awvalid_r;

    assign m0_axil_wvalid  = (wr_state == WR_FWD) && (wr_target_r == TGT_S0) && m_wvalid_r;
    assign m1_axil_wvalid  = (wr_state == WR_FWD) && (wr_target_r == TGT_S1) && m_wvalid_r;
    assign m2_axil_wvalid  = (wr_state == WR_FWD) && (wr_target_r == TGT_S2) && m_wvalid_r;
    assign def_wvalid      = (wr_state == WR_FWD) && (wr_target_r == TGT_DEFAULT) && m_wvalid_r;

    assign m0_axil_bready  = (wr_state == WR_RESP) && (wr_target_r == TGT_S0)      && s_axil_bready;
    assign m1_axil_bready  = (wr_state == WR_RESP) && (wr_target_r == TGT_S1)      && s_axil_bready;
    assign m2_axil_bready  = (wr_state == WR_RESP) && (wr_target_r == TGT_S2)      && s_axil_bready;
    assign def_bready      = (wr_state == WR_RESP) && (wr_target_r == TGT_DEFAULT) && s_axil_bready;

    assign s_axil_bvalid = (wr_state == WR_RESP) && sel_bvalid;
`ifdef BUG_06
    // BUG-06: Mask SLVERR to OKAY.
    assign s_axil_bresp = (sel_bresp == RESP_SLVERR) ? RESP_OKAY : sel_bresp;
`elsif BUG_09
    // BUG-09: Corrupt BRESP after 1 stalled cycle while BVALID is high and BREADY is low.
    assign s_axil_bresp = bug09_stalled_r ? (sel_bresp ^ 2'b10) : sel_bresp;
`else
    assign s_axil_bresp = sel_bresp;
`endif

    // Zero-out unselected payload lines so waves stay clean and REQ-15 holds.
    assign m0_axil_awaddr  = m0_axil_awvalid ? awaddr_r   : 32'h0;
    assign m0_axil_awprot  = m0_axil_awvalid ? fwd_awprot : 3'b0;
    assign m0_axil_wdata   = m0_axil_wvalid  ? wdata_r    : 32'h0;
    assign m0_axil_wstrb   = m0_axil_wvalid  ? fwd_wstrb  : 4'b0;

    assign m1_axil_awaddr  = m1_axil_awvalid ? awaddr_r   : 32'h0;
    assign m1_axil_awprot  = m1_axil_awvalid ? fwd_awprot : 3'b0;
    assign m1_axil_wdata   = m1_axil_wvalid  ? wdata_r    : 32'h0;
    assign m1_axil_wstrb   = m1_axil_wvalid  ? fwd_wstrb  : 4'b0;

    assign m2_axil_awaddr  = m2_axil_awvalid ? awaddr_r   : 32'h0;
    assign m2_axil_awprot  = m2_axil_awvalid ? fwd_awprot : 3'b0;
    assign m2_axil_wdata   = m2_axil_wvalid  ? wdata_r    : 32'h0;
    assign m2_axil_wstrb   = m2_axil_wvalid  ? fwd_wstrb  : 4'b0;

    assign def_awaddr      = def_awvalid ? awaddr_r   : 32'h0;
    assign def_awprot      = def_awvalid ? fwd_awprot : 3'b0;
    assign def_wdata       = def_wvalid  ? wdata_r    : 32'h0;
    assign def_wstrb       = def_wvalid  ? fwd_wstrb  : 4'b0;

    always @(posedge aclk) begin
        if (!aresetn) begin
`ifndef BUG_11
            wr_state    <= WR_COLLECT;
            wr_target_r <= TGT_S0;
            aw_got      <= 1'b0;
            w_got       <= 1'b0;
`endif
            // BUG-11 leaves wr_state/wr_target_r/aw_got/w_got uncleared across reset.
            awaddr_r      <= 32'h0;
            awprot_r      <= 3'b0;
            wdata_r       <= 32'h0;
            wstrb_r       <= 4'b0;
            m_awvalid_r   <= 1'b0;
            m_wvalid_r    <= 1'b0;
`ifdef BUG_09
            bug09_stalled_r <= 1'b0;
`endif
        end else begin
            case (wr_state)
                WR_COLLECT: begin
                    if (s_aw_hs) begin
                        awaddr_r    <= s_axil_awaddr;
                        awprot_r    <= s_axil_awprot;
                        wr_target_r <= decode_target(s_axil_awaddr);
                        aw_got      <= 1'b1;
                    end
                    if (s_w_hs) begin
`ifdef BUG_08
                        // BUG-08: W payload dropped if W completes before AW arrives.
                        if (aw_got || s_aw_hs) begin
                            wdata_r <= s_axil_wdata;
                            wstrb_r <= s_axil_wstrb;
                        end
`else
                        wdata_r <= s_axil_wdata;
                        wstrb_r <= s_axil_wstrb;
`endif
                        w_got <= 1'b1;
                    end
                    if ((aw_got || s_aw_hs) && (w_got || s_w_hs)) begin
                        m_awvalid_r <= 1'b1;
                        m_wvalid_r  <= 1'b1;
                        wr_state    <= WR_FWD;
                    end
                end

                WR_FWD: begin
                    if (m_awvalid_r && sel_awready)
                        m_awvalid_r <= 1'b0;
`ifdef BUG_15
                    // BUG-15: Drops m_wvalid_r prematurely without waiting for slave WREADY.
                    if (m_wvalid_r)
                        m_wvalid_r <= 1'b0;
                    if ((!m_awvalid_r || sel_awready) && !m_wvalid_r) begin
`ifdef BUG_09
                        bug09_stalled_r <= 1'b0;
`endif
                        wr_state <= WR_RESP;
                    end
`else
                    if (m_wvalid_r && sel_wready)
                        m_wvalid_r <= 1'b0;
                    if ((!m_awvalid_r || sel_awready) && (!m_wvalid_r || sel_wready)) begin
`ifdef BUG_09
                        bug09_stalled_r <= 1'b0;
`endif
                        wr_state <= WR_RESP;
                    end
`endif
                end

                WR_RESP: begin
`ifdef BUG_09
                    if (s_axil_bvalid && !s_axil_bready)
                        bug09_stalled_r <= 1'b1;
`endif
                    if (s_axil_bvalid && s_axil_bready) begin
`ifdef BUG_09
                        bug09_stalled_r <= 1'b0;
`endif
                        aw_got   <= 1'b0;
                        w_got    <= 1'b0;
                        wr_state <= WR_COLLECT;
                    end
                end

                default: wr_state <= WR_COLLECT;
            endcase
        end
    end

    // -------------------------------------------------------------------------
    // Read path state & routing (REQ-02, REQ-04, REQ-07, REQ-10)
    // -------------------------------------------------------------------------
    reg [1:0]  rd_state;
    reg [1:0]  rd_target_r;
    reg [1:0]  rd_mux_sel_r;
    reg        rd_b2b_flag_r;
    reg [31:0] araddr_r;
    reg [2:0]  arprot_r;
    reg        m_arvalid_r;
`ifdef BUG_10
    reg        bug10_lock_r;
`endif

`ifdef BUG_10
    // BUG-10: Deadlock read channel permanently if AWVALID and ARVALID arrive together.
    assign s_axil_arready = (rd_state == RD_IDLE) && !bug10_lock_r &&
                            !(s_axil_awvalid && s_axil_arvalid);
`else
    assign s_axil_arready = (rd_state == RD_IDLE);
`endif

    reg        sel_arready;
    reg        sel_rvalid;
    reg [31:0] sel_rdata;
    reg [1:0]  sel_rresp;

    always @(*) begin
        case (rd_target_r)
            TGT_S0:  sel_arready = m0_axil_arready;
            TGT_S1:  sel_arready = m1_axil_arready;
            TGT_S2:  sel_arready = m2_axil_arready;
            default: sel_arready = def_arready;
        endcase

        case (rd_target_r)
            TGT_S0:  sel_rvalid = m0_axil_rvalid;
            TGT_S1:  sel_rvalid = m1_axil_rvalid;
            TGT_S2:  sel_rvalid = m2_axil_rvalid;
            default: sel_rvalid = def_rvalid;
        endcase

        // Normally rd_mux_sel_r == rd_target_r; under BUG_07 it stays stale on B2B reads.
        case (rd_mux_sel_r)
            TGT_S0: begin
                sel_rdata = m0_axil_rdata;
                sel_rresp = m0_axil_rresp;
            end
            TGT_S1: begin
                sel_rdata = m1_axil_rdata;
                sel_rresp = m1_axil_rresp;
            end
            TGT_S2: begin
                sel_rdata = m2_axil_rdata;
                sel_rresp = m2_axil_rresp;
            end
            default: begin
                sel_rdata = def_rdata;
                sel_rresp = def_rresp;
            end
        endcase
    end

    assign m0_axil_arvalid = (rd_state == RD_FWD) && (rd_target_r == TGT_S0) && m_arvalid_r;
    assign m1_axil_arvalid = (rd_state == RD_FWD) && (rd_target_r == TGT_S1) && m_arvalid_r;
    assign m2_axil_arvalid = (rd_state == RD_FWD) && (rd_target_r == TGT_S2) && m_arvalid_r;
    assign def_arvalid     = (rd_state == RD_FWD) && (rd_target_r == TGT_DEFAULT) && m_arvalid_r;

    assign m0_axil_rready  = (rd_state == RD_RESP) && (rd_target_r == TGT_S0)      && s_axil_rready;
    assign m1_axil_rready  = (rd_state == RD_RESP) && (rd_target_r == TGT_S1)      && s_axil_rready;
    assign m2_axil_rready  = (rd_state == RD_RESP) && (rd_target_r == TGT_S2)      && s_axil_rready;
    assign def_rready      = (rd_state == RD_RESP) && (rd_target_r == TGT_DEFAULT) && s_axil_rready;

    assign s_axil_rvalid = (rd_state == RD_RESP) && sel_rvalid;
`ifdef BUG_14
    // BUG-14: Bit 0 of Slave 1 read data stuck at 0.
    assign s_axil_rdata  = (rd_target_r == TGT_S1) ? {sel_rdata[31:1], 1'b0} : sel_rdata;
`else
    assign s_axil_rdata  = sel_rdata;
`endif
`ifdef BUG_06
    // BUG-06: Mask SLVERR to OKAY.
    assign s_axil_rresp  = (sel_rresp == RESP_SLVERR) ? RESP_OKAY : sel_rresp;
`else
    assign s_axil_rresp  = sel_rresp;
`endif

    assign m0_axil_araddr  = m0_axil_arvalid ? araddr_r : 32'h0;
    assign m0_axil_arprot  = m0_axil_arvalid ? arprot_r : 3'b0;
    assign m1_axil_araddr  = m1_axil_arvalid ? araddr_r : 32'h0;
    assign m1_axil_arprot  = m1_axil_arvalid ? arprot_r : 3'b0;
    assign m2_axil_araddr  = m2_axil_arvalid ? araddr_r : 32'h0;
    assign m2_axil_arprot  = m2_axil_arvalid ? arprot_r : 3'b0;
    assign def_araddr      = def_arvalid     ? araddr_r : 32'h0;
    assign def_arprot      = def_arvalid     ? arprot_r : 3'b0;

    always @(posedge aclk) begin
        if (!aresetn) begin
            rd_state      <= RD_IDLE;
            rd_target_r   <= TGT_S0;
            rd_mux_sel_r  <= TGT_S0;
            rd_b2b_flag_r <= 1'b0;
            araddr_r      <= 32'h0;
            arprot_r      <= 3'b0;
            m_arvalid_r   <= 1'b0;
`ifdef BUG_10
            bug10_lock_r  <= 1'b0;
`endif
        end else begin
            case (rd_state)
                RD_IDLE: begin
`ifdef BUG_10
                    if (s_axil_awvalid && s_axil_arvalid)
                        bug10_lock_r <= 1'b1;
`endif
                    if (s_axil_arvalid && s_axil_arready) begin
                        araddr_r      <= s_axil_araddr;
                        arprot_r      <= s_axil_arprot;
                        rd_target_r   <= decode_target(s_axil_araddr);
`ifdef BUG_07
                        // BUG-07: Fail to update rd_mux_sel_r on zero-gap back-to-back read.
                        if (!rd_b2b_flag_r)
                            rd_mux_sel_r <= decode_target(s_axil_araddr);
`else
                        rd_mux_sel_r  <= decode_target(s_axil_araddr);
`endif
                        rd_b2b_flag_r <= 1'b0;
                        m_arvalid_r   <= 1'b1;
                        rd_state      <= RD_FWD;
                    end else begin
                        rd_b2b_flag_r <= 1'b0;
                    end
                end

                RD_FWD: begin
                    if (m_arvalid_r && sel_arready) begin
                        m_arvalid_r <= 1'b0;
                        rd_state    <= RD_RESP;
                    end
                end

                RD_RESP: begin
                    if (s_axil_rvalid && s_axil_rready) begin
                        rd_b2b_flag_r <= 1'b1;
                        rd_state      <= RD_IDLE;
                    end
                end

                default: rd_state <= RD_IDLE;
            endcase
        end
    end

endmodule
