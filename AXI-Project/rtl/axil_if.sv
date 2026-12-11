//------------------------------------------------------------------------------
// File:        rtl/axil_if.sv
// Holds:       32-bit AXI4-Lite interface with clocking blocks and modports for
//              write master, read master, and reactive slave agents.
// Why:         Single connection boundary between TB drivers/monitors, DUT, and
//              SVA checkers (Section 4.3, 5.2). Uses 4-state logic so EI-D8 X
//              injection propagates cleanly.
// Connects to: tb/top.sv, wr_Agent_top, rd_Agent_top, slave_Agent_top, sva/.
//------------------------------------------------------------------------------

interface axil_if (
    input logic ACLK,
    input logic ARESETn
);

    // Write Address Channel (AW)
    logic [31:0] AWADDR;
    logic [2:0]  AWPROT;
    logic        AWVALID;
    logic        AWREADY;

    // Write Data Channel (W)
    logic [31:0] WDATA;
    logic [3:0]  WSTRB;
    logic        WVALID;
    logic        WREADY;

    // Write Response Channel (B)
    logic [1:0]  BRESP;
    logic        BVALID;
    logic        BREADY;

    // Read Address Channel (AR)
    logic [31:0] ARADDR;
    logic [2:0]  ARPROT;
    logic        ARVALID;
    logic        ARREADY;

    // Read Data Channel (R)
    logic [31:0] RDATA;
    logic [1:0]  RRESP;
    logic        RVALID;
    logic        RREADY;

    // Write agent driver clocking block (drives AW, W, BREADY)
    clocking wr_drv_cb @(posedge ACLK);
        default input #1step output #1;
        input  ARESETn;
        output AWADDR, AWPROT, AWVALID;
        input  AWREADY;
        output WDATA, WSTRB, WVALID;
        input  WREADY;
        input  BRESP, BVALID;
        output BREADY;
    endclocking

    // Write agent monitor clocking block
    clocking wr_mon_cb @(posedge ACLK);
        default input #1step;
        input ARESETn;
        input AWADDR, AWPROT, AWVALID, AWREADY;
        input WDATA, WSTRB, WVALID, WREADY;
        input BRESP, BVALID, BREADY;
    endclocking

    // Read agent driver clocking block (drives AR, RREADY)
    clocking rd_drv_cb @(posedge ACLK);
        default input #1step output #1;
        input  ARESETn;
        output ARADDR, ARPROT, ARVALID;
        input  ARREADY;
        input  RDATA, RRESP, RVALID;
        output RREADY;
    endclocking

    // Read agent monitor clocking block
    clocking rd_mon_cb @(posedge ACLK);
        default input #1step;
        input ARESETn;
        input ARADDR, ARPROT, ARVALID, ARREADY;
        input RDATA, RRESP, RVALID, RREADY;
    endclocking

    // Slave agent driver clocking block (drives AWREADY, WREADY, B, ARREADY, R)
    clocking slv_drv_cb @(posedge ACLK);
        default input #1step output #1;
        input  ARESETn;
        input  AWADDR, AWPROT, AWVALID;
        output AWREADY;
        input  WDATA, WSTRB, WVALID;
        output WREADY;
        output BRESP, BVALID;
        input  BREADY;
        input  ARADDR, ARPROT, ARVALID;
        output ARREADY;
        output RDATA, RRESP, RVALID;
        input  RREADY;
    endclocking

    // Slave agent monitor clocking block (samples all 5 channels)
    clocking slv_mon_cb @(posedge ACLK);
        default input #1step;
        input ARESETn;
        input AWADDR, AWPROT, AWVALID, AWREADY;
        input WDATA, WSTRB, WVALID, WREADY;
        input BRESP, BVALID, BREADY;
        input ARADDR, ARPROT, ARVALID, ARREADY;
        input RDATA, RRESP, RVALID, RREADY;
    endclocking

    modport WR_DRV_MP  (clocking wr_drv_cb,  input ACLK, ARESETn);
    modport WR_MON_MP  (clocking wr_mon_cb,  input ACLK, ARESETn);
    modport RD_DRV_MP  (clocking rd_drv_cb,  input ACLK, ARESETn);
    modport RD_MON_MP  (clocking rd_mon_cb,  input ACLK, ARESETn);
    modport SLV_DRV_MP (clocking slv_drv_cb, input ACLK, ARESETn);
    modport SLV_MON_MP (clocking slv_mon_cb, input ACLK, ARESETn);

endinterface
