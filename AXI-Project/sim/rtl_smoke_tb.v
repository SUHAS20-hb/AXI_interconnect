`timescale 1ns/1ps
//------------------------------------------------------------------------------
// File:        sim/rtl_smoke_tb.v
// Holds:       Pure Verilog-2001 self-checking RTL testbench for Icarus Verilog.
// Why:         Provides a lightweight, zero-UVM RTL verification demo compatible
//              with free simulators (iverilog / EDA Playground Icarus Verilog).
// Connects to: rtl/axil_interconnect.v, rtl/axil_default_slave.v.
//------------------------------------------------------------------------------

module axil_beh_slave #(
    parameter [3:0] SLAVE_ID = 4'd0
) (
    input  wire        aclk,
    input  wire        aresetn,
    input  wire [31:0] awaddr,
    input  wire [2:0]  awprot,
    input  wire        awvalid,
    output wire        awready,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    input  wire        wvalid,
    output wire        wready,
    output reg  [1:0]  bresp,
    output reg         bvalid,
    input  wire        bready,
    input  wire [31:0] araddr,
    input  wire [2:0]  arprot,
    input  wire        arvalid,
    output wire        arready,
    output reg  [31:0] rdata,
    output reg  [1:0]  rresp,
    output reg         rvalid,
    input  wire        rready,

    // Testbench control knobs
    input  wire        cfg_slverr,
    input  wire [3:0]  cfg_ready_dly,
    input  wire [3:0]  cfg_resp_dly,
    output reg  [15:0] txn_seen_cnt
);
    reg [31:0] mem [0:63];
    reg [31:0] awaddr_r, wdata_r, araddr_r;
    reg [3:0]  wstrb_r;
    reg        aw_seen, w_seen, ar_seen;
    reg [3:0]  aw_dly_cnt, w_dly_cnt, ar_dly_cnt, b_dly_cnt, r_dly_cnt;
    integer    idx;

    initial begin
        for (idx = 0; idx < 64; idx = idx + 1)
            mem[idx] = (({28'h0, SLAVE_ID} + 32'hA) << 28) ^ (idx << 2) ^ 32'h05A5_0001;
    end

    assign awready = aresetn && !aw_seen && !bvalid && (aw_dly_cnt >= cfg_ready_dly);
    assign wready  = aresetn && !w_seen  && !bvalid && (w_dly_cnt  >= cfg_ready_dly);
    assign arready = aresetn && !ar_seen && !rvalid && (ar_dly_cnt >= cfg_ready_dly);

    always @(posedge aclk) begin
        if (!aresetn) begin
            aw_seen <= 0; w_seen <= 0; bvalid <= 0; bresp <= 0;
            aw_dly_cnt <= 0; w_dly_cnt <= 0; b_dly_cnt <= 0;
            ar_seen <= 0; rvalid <= 0; rdata <= 0; rresp <= 0;
            ar_dly_cnt <= 0; r_dly_cnt <= 0;
            txn_seen_cnt <= 0;
        end else begin
            // Write ready delay counters
            if (awvalid && awready) begin
                aw_seen <= 1; awaddr_r <= awaddr; aw_dly_cnt <= 0;
                txn_seen_cnt <= txn_seen_cnt + 1;
            end else if (awvalid && !aw_seen && !bvalid && (aw_dly_cnt < cfg_ready_dly)) begin
                aw_dly_cnt <= aw_dly_cnt + 1;
            end else if (!awvalid) begin
                aw_dly_cnt <= 0;
            end

            if (wvalid && wready) begin
                w_seen <= 1; wdata_r <= wdata; wstrb_r <= wstrb; w_dly_cnt <= 0;
            end else if (wvalid && !w_seen && !bvalid && (w_dly_cnt < cfg_ready_dly)) begin
                w_dly_cnt <= w_dly_cnt + 1;
            end else if (!wvalid) begin
                w_dly_cnt <= 0;
            end

            // Write response & memory update (D9: skip update on SLVERR)
            if (bvalid) begin
                if (bready) begin
                    bvalid <= 0; aw_seen <= 0; w_seen <= 0; b_dly_cnt <= 0;
                end
            end else if (aw_seen && w_seen) begin
                if (b_dly_cnt < cfg_resp_dly) begin
                    b_dly_cnt <= b_dly_cnt + 1;
                end else begin
                    bvalid <= 1;
                    bresp  <= cfg_slverr ? 2'b10 : 2'b00;
                    if (!cfg_slverr) begin
                        if (wstrb_r[0]) mem[awaddr_r[7:2]][7:0]   <= wdata_r[7:0];
                        if (wstrb_r[1]) mem[awaddr_r[7:2]][15:8]  <= wdata_r[15:8];
                        if (wstrb_r[2]) mem[awaddr_r[7:2]][23:16] <= wdata_r[23:16];
                        if (wstrb_r[3]) mem[awaddr_r[7:2]][31:24] <= wdata_r[31:24];
                    end
                end
            end

            // Read ready delay & response
            if (arvalid && arready) begin
                ar_seen <= 1; araddr_r <= araddr; ar_dly_cnt <= 0;
                txn_seen_cnt <= txn_seen_cnt + 1;
            end else if (arvalid && !ar_seen && !rvalid && (ar_dly_cnt < cfg_ready_dly)) begin
                ar_dly_cnt <= ar_dly_cnt + 1;
            end else if (!arvalid) begin
                ar_dly_cnt <= 0;
            end

            if (rvalid) begin
                if (rready) begin
                    rvalid <= 0; ar_seen <= 0; r_dly_cnt <= 0;
                end
            end else if (ar_seen) begin
                if (r_dly_cnt < cfg_resp_dly) begin
                    r_dly_cnt <= r_dly_cnt + 1;
                end else begin
                    rvalid <= 1;
                    rdata  <= mem[araddr_r[7:2]];
                    rresp  <= cfg_slverr ? 2'b10 : 2'b00;
                end
            end
        end
    end
endmodule

module tb;
    reg aclk;
    reg aresetn;

    reg  [31:0] m_awaddr, m_wdata, m_araddr;
    reg  [2:0]  m_awprot, m_arprot;
    reg  [3:0]  m_wstrb;
    reg         m_awvalid, m_wvalid, m_bready, m_arvalid, m_rready;
    wire        m_awready, m_wready, m_bvalid, m_arready, m_rvalid;
    wire [1:0]  m_bresp, m_rresp;
    wire [31:0] m_rdata;

    wire [31:0] s0_awaddr, s0_wdata, s0_araddr, s0_rdata;
    wire [2:0]  s0_awprot, s0_arprot;
    wire [3:0]  s0_wstrb;
    wire [1:0]  s0_bresp, s0_rresp;
    wire        s0_awvalid, s0_awready, s0_wvalid, s0_wready, s0_bvalid, s0_bready;
    wire        s0_arvalid, s0_arready, s0_rvalid, s0_rready;

    wire [31:0] s1_awaddr, s1_wdata, s1_araddr, s1_rdata;
    wire [2:0]  s1_awprot, s1_arprot;
    wire [3:0]  s1_wstrb;
    wire [1:0]  s1_bresp, s1_rresp;
    wire        s1_awvalid, s1_awready, s1_wvalid, s1_wready, s1_bvalid, s1_bready;
    wire        s1_arvalid, s1_arready, s1_rvalid, s1_rready;

    wire [31:0] s2_awaddr, s2_wdata, s2_araddr, s2_rdata;
    wire [2:0]  s2_awprot, s2_arprot;
    wire [3:0]  s2_wstrb;
    wire [1:0]  s2_bresp, s2_rresp;
    wire        s2_awvalid, s2_awready, s2_wvalid, s2_wready, s2_bvalid, s2_bready;
    wire        s2_arvalid, s2_arready, s2_rvalid, s2_rready;

    reg        slv_err [0:2];
    reg  [3:0] slv_rdly[0:2], slv_bdly[0:2];
    wire [15:0] slv_cnt0, slv_cnt1, slv_cnt2;

    integer pass_cnt, err_cnt;
    reg [1:0]  last_bresp, last_rresp;
    reg [31:0] last_rdata;

    initial aclk = 0;
    always #5 aclk = ~aclk;

    axil_interconnect dut (
        .aclk(aclk), .aresetn(aresetn),
        .s_axil_awaddr(m_awaddr), .s_axil_awprot(m_awprot), .s_axil_awvalid(m_awvalid), .s_axil_awready(m_awready),
        .s_axil_wdata(m_wdata),   .s_axil_wstrb(m_wstrb),   .s_axil_wvalid(m_wvalid),   .s_axil_wready(m_wready),
        .s_axil_bresp(m_bresp),   .s_axil_bvalid(m_bvalid), .s_axil_bready(m_bready),
        .s_axil_araddr(m_araddr), .s_axil_arprot(m_arprot), .s_axil_arvalid(m_arvalid), .s_axil_arready(m_arready),
        .s_axil_rdata(m_rdata),   .s_axil_rresp(m_rresp),   .s_axil_rvalid(m_rvalid),   .s_axil_rready(m_rready),
        .m0_axil_awaddr(s0_awaddr), .m0_axil_awprot(s0_awprot), .m0_axil_awvalid(s0_awvalid), .m0_axil_awready(s0_awready),
        .m0_axil_wdata(s0_wdata),   .m0_axil_wstrb(s0_wstrb),   .m0_axil_wvalid(s0_wvalid),   .m0_axil_wready(s0_wready),
        .m0_axil_bresp(s0_bresp),   .m0_axil_bvalid(s0_bvalid), .m0_axil_bready(s0_bready),
        .m0_axil_araddr(s0_araddr), .m0_axil_arprot(s0_arprot), .m0_axil_arvalid(s0_arvalid), .m0_axil_arready(s0_arready),
        .m0_axil_rdata(s0_rdata),   .m0_axil_rresp(s0_rresp),   .m0_axil_rvalid(s0_rvalid),   .m0_axil_rready(s0_rready),
        .m1_axil_awaddr(s1_awaddr), .m1_axil_awprot(s1_awprot), .m1_axil_awvalid(s1_awvalid), .m1_axil_awready(s1_awready),
        .m1_axil_wdata(s1_wdata),   .m1_axil_wstrb(s1_wstrb),   .m1_axil_wvalid(s1_wvalid),   .m1_axil_wready(s1_wready),
        .m1_axil_bresp(s1_bresp),   .m1_axil_bvalid(s1_bvalid), .m1_axil_bready(s1_bready),
        .m1_axil_araddr(s1_araddr), .m1_axil_arprot(s1_arprot), .m1_axil_arvalid(s1_arvalid), .m1_axil_arready(s1_arready),
        .m1_axil_rdata(s1_rdata),   .m1_axil_rresp(s1_rresp),   .m1_axil_rvalid(s1_rvalid),   .m1_axil_rready(s1_rready),
        .m2_axil_awaddr(s2_awaddr), .m2_axil_awprot(s2_awprot), .m2_axil_awvalid(s2_awvalid), .m2_axil_awready(s2_awready),
        .m2_axil_wdata(s2_wdata),   .m2_axil_wstrb(s2_wstrb),   .m2_axil_wvalid(s2_wvalid),   .m2_axil_wready(s2_wready),
        .m2_axil_bresp(s2_bresp),   .m2_axil_bvalid(s2_bvalid), .m2_axil_bready(s2_bready),
        .m2_axil_araddr(s2_araddr), .m2_axil_arprot(s2_arprot), .m2_axil_arvalid(s2_arvalid), .m2_axil_arready(s2_arready),
        .m2_axil_rdata(s2_rdata),   .m2_axil_rresp(s2_rresp),   .m2_axil_rvalid(s2_rvalid),   .m2_axil_rready(s2_rready)
    );

    axil_beh_slave #(4'd0) u_slv0 (
        aclk, aresetn, s0_awaddr, s0_awprot, s0_awvalid, s0_awready,
        s0_wdata, s0_wstrb, s0_wvalid, s0_wready, s0_bresp, s0_bvalid, s0_bready,
        s0_araddr, s0_arprot, s0_arvalid, s0_arready, s0_rdata, s0_rresp, s0_rvalid, s0_rready,
        slv_err[0], slv_rdly[0], slv_bdly[0], slv_cnt0
    );
    axil_beh_slave #(4'd1) u_slv1 (
        aclk, aresetn, s1_awaddr, s1_awprot, s1_awvalid, s1_awready,
        s1_wdata, s1_wstrb, s1_wvalid, s1_wready, s1_bresp, s1_bvalid, s1_bready,
        s1_araddr, s1_arprot, s1_arvalid, s1_arready, s1_rdata, s1_rresp, s1_rvalid, s1_rready,
        slv_err[1], slv_rdly[1], slv_bdly[1], slv_cnt1
    );
    axil_beh_slave #(4'd2) u_slv2 (
        aclk, aresetn, s2_awaddr, s2_awprot, s2_awvalid, s2_awready,
        s2_wdata, s2_wstrb, s2_wvalid, s2_wready, s2_bresp, s2_bvalid, s2_bready,
        s2_araddr, s2_arprot, s2_arvalid, s2_arready, s2_rdata, s2_rresp, s2_rvalid, s2_rready,
        slv_err[2], slv_rdly[2], slv_bdly[2], slv_cnt2
    );

    task check_eq;
        input [8*40-1:0] label;
        input [31:0] got;
        input [31:0] exp;
        begin
            if (got === exp) begin
                pass_cnt = pass_cnt + 1;
                $display("[PASS] %0s: got=0x%08h", label, got);
            end else begin
                err_cnt = err_cnt + 1;
                $display("[FAIL] %0s: got=0x%08h exp=0x%08h", label, got, exp);
            end
        end
    endtask

    task apply_rst;
        begin
            m_awvalid = 0; m_wvalid = 0; m_bready = 0; m_arvalid = 0; m_rready = 0;
            aresetn = 0;
            repeat (4) @(posedge aclk);
            @(negedge aclk);
            aresetn = 1;
            @(posedge aclk);
        end
    endtask

    task axi_write;
        input [31:0] addr, data;
        input [3:0]  strb;
        input [2:0]  prot;
        input [1:0]  order;
        input [3:0]  b_dly;
        reg aw_done, w_done;
        begin
            aw_done = 0; w_done = 0;
            @(negedge aclk);
            m_awaddr = addr; m_awprot = prot;
            m_wdata  = data; m_wstrb  = strb;
            if (order == 0) begin m_awvalid = 1; m_wvalid = 0; end
            else if (order == 1) begin m_awvalid = 0; m_wvalid = 1; end
            else begin m_awvalid = 1; m_wvalid = 1; end

            while ((!aw_done || !w_done) && aresetn) begin
                @(posedge aclk);
                if (m_awvalid && m_awready) aw_done = 1;
                if (m_wvalid  && m_wready)  w_done  = 1;
                @(negedge aclk);
                if (aw_done) m_awvalid = 0;
                if (w_done)  m_wvalid  = 0;
                if (order == 0 && aw_done && !w_done) m_wvalid  = 1;
                if (order == 1 && w_done && !aw_done) m_awvalid = 1;
            end

            if (aresetn) begin
                if (b_dly == 0) begin
                    m_bready = 1;
                    @(posedge aclk);
                    while (!m_bvalid && aresetn) @(posedge aclk);
                    if (aresetn) last_bresp = m_bresp;
                end else begin
                    while (!m_bvalid && aresetn) @(posedge aclk);
                    if (aresetn) begin
                        repeat (b_dly) @(posedge aclk);
                        @(negedge aclk); m_bready = 1;
                        @(posedge aclk);
                        while (!m_bvalid && aresetn) @(posedge aclk);
                        if (aresetn) last_bresp = m_bresp;
                    end
                end
                @(negedge aclk); m_bready = 0;
            end else begin
                @(negedge aclk);
                m_awvalid = 0; m_wvalid = 0; m_bready = 0;
            end
        end
    endtask

    task axi_read;
        input [31:0] addr;
        input [2:0]  prot;
        input [3:0]  r_dly;
        reg done_ar;
        begin
            done_ar = 0;
            @(negedge aclk);
            m_araddr = addr; m_arprot = prot; m_arvalid = 1;
            while (!done_ar && aresetn) begin
                @(posedge aclk);
                if (m_arvalid && m_arready) done_ar = 1;
            end
            @(negedge aclk); m_arvalid = 0;
            if (aresetn) begin
                if (r_dly == 0) begin
                    m_rready = 1;
                    @(posedge aclk);
                    while (!m_rvalid && aresetn) @(posedge aclk);
                    if (aresetn) begin last_rdata = m_rdata; last_rresp = m_rresp; end
                end else begin
                    while (!m_rvalid && aresetn) @(posedge aclk);
                    if (aresetn) begin
                        repeat (r_dly) @(posedge aclk);
                        @(negedge aclk); m_rready = 1;
                        @(posedge aclk);
                        while (!m_rvalid && aresetn) @(posedge aclk);
                        if (aresetn) begin last_rdata = m_rdata; last_rresp = m_rresp; end
                    end
                end
                @(negedge aclk); m_rready = 0;
            end else begin
                @(negedge aclk);
                m_arvalid = 0; m_rready = 0;
            end
        end
    endtask

    reg [15:0] snap0, snap1, snap2;

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb);

        pass_cnt = 0; err_cnt = 0;
        m_awaddr = 0; m_awprot = 0; m_awvalid = 0;
        m_wdata = 0;  m_wstrb = 0;  m_wvalid = 0; m_bready = 0;
        m_araddr = 0; m_arprot = 0; m_arvalid = 0; m_rready = 0;
        slv_err[0] = 0; slv_err[1] = 0; slv_err[2] = 0;
        slv_rdly[0] = 0; slv_rdly[1] = 0; slv_rdly[2] = 0;
        slv_bdly[0] = 0; slv_bdly[1] = 0; slv_bdly[2] = 0;

        apply_rst();
        check_eq("REQ-01 post-reset VALID idle", {m_bvalid, m_rvalid, s0_awvalid, s1_awvalid, s2_awvalid}, 0);

        // 1. Routing + boundary smoke across S0, S1, S2
        axi_write(32'h0000_0000, 32'h1122_3344, 4'b1111, 3'b001, 2, 0);
        check_eq("S0 base WR resp OKAY", last_bresp, 2'b00);
        axi_read(32'h0000_0000, 3'b001, 0);
        check_eq("S0 base RD data", last_rdata, 32'h1122_3344);

        axi_write(32'h0000_1FFC, 32'h5566_7788, 4'b1111, 3'b010, 0, 0);
        axi_read(32'h0000_1FFC, 3'b010, 0);
        check_eq("S1 top boundary RD data", last_rdata, 32'h5566_7788);

        axi_write(32'h0000_7FFC, 32'h99AA_BBCC, 4'b1111, 3'b101, 1, 0);
        axi_read(32'h0000_7FFC, 3'b101, 0);
        check_eq("S2 top boundary RD data", last_rdata, 32'h99AA_BBCC);

        // 2. Partial & zero WSTRB + W-before-AW ordering (REQ-03, REQ-08, D11)
        axi_write(32'h0000_0010, 32'hAABB_CCDD, 4'b1111, 0, 2, 0);
        axi_write(32'h0000_0010, 32'h1122_3344, 4'b0101, 0, 1, 0);
        axi_write(32'h0000_0010, 32'hFFFF_FFFF, 4'b0000, 0, 0, 0);
        axi_read(32'h0000_0010, 0, 0);
        check_eq("WSTRB partial + zero", last_rdata, 32'hAA22_CC44);

        // 3. Unmapped hole & high space -> DECERR + zero slave port activity (REQ-06, REQ-07, REQ-13)
        snap0 = slv_cnt0; snap1 = slv_cnt1; snap2 = slv_cnt2;
        axi_write(32'h0000_2000, 32'hDEAD_BEEF, 4'b1111, 0, 2, 0);
        check_eq("Hole WR DECERR", last_bresp, 2'b11);
        axi_read(32'h0000_3FFC, 0, 0);
        check_eq("Hole RD DECERR", last_rresp, 2'b11);
        axi_write(32'hFFFF_FFFC, 32'hCAFE_BABE, 4'b1111, 0, 1, 0);
        check_eq("Top unmapped WR DECERR", last_bresp, 2'b11);
        check_eq("Slave isolation count", (slv_cnt0 - snap0) + (slv_cnt1 - snap1) + (slv_cnt2 - snap2), 0);

        // 4. Slave SLVERR injection + memory untouched (REQ-05, D9)
        axi_write(32'h0000_1020, 32'h1234_5678, 4'b1111, 0, 2, 0);
        slv_err[1] = 1;
        axi_write(32'h0000_1020, 32'hBAD0_BAD0, 4'b1111, 0, 2, 0);
        check_eq("SLVERR WR resp", last_bresp, 2'b10);
        slv_err[1] = 0;
        axi_read(32'h0000_1020, 0, 0);
        check_eq("D9 mem preserved on SLVERR", last_rdata, 32'h1234_5678);

        // 5. Backpressure on both master & slave sides (REQ-09)
        slv_rdly[2] = 4; slv_bdly[2] = 3;
        axi_write(32'h0000_4040, 32'hFEED_FACE, 4'b1111, 0, 1, 4);
        check_eq("Backpressure WR OKAY", last_bresp, 2'b00);
        axi_read(32'h0000_4040, 0, 4);
        check_eq("Backpressure RD data", last_rdata, 32'hFEED_FACE);
        slv_rdly[2] = 0; slv_bdly[2] = 0;

        // 6. Concurrent write (S0) & read (S2) in flight together (REQ-10)
        fork
            axi_write(32'h0000_0080, 32'hC0C0_0001, 4'b1111, 0, 2, 1);
            axi_read(32'h0000_4040, 0, 1);
        join
        check_eq("Concurrent WR OKAY", last_bresp, 2'b00);
        check_eq("Concurrent RD data", last_rdata, 32'hFEED_FACE);

        // 7. Mid-flight reset + clean post-reset recovery (REQ-14)
        fork
            axi_write(32'h0000_0084, 32'hBAD1_DEAD, 4'b1111, 0, 0, 2);
            begin
                repeat (2) @(posedge aclk);
                @(negedge aclk); aresetn = 0;
                repeat (3) @(posedge aclk);
                @(negedge aclk); aresetn = 1;
            end
        join
        axi_write(32'h0000_0088, 32'h600D_F00D, 4'b1111, 0, 2, 0);
        axi_read(32'h0000_0088, 0, 0);
        check_eq("Post-reset recovery RD", last_rdata, 32'h600D_F00D);

        $display("========================================================");
        $display("ICARUS RTL SMOKE SUMMARY: PASS=%0d FAIL=%0d", pass_cnt, err_cnt);
        $display("========================================================");
        $finish;
    end
endmodule
