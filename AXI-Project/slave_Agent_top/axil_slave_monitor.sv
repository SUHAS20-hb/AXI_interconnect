//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_monitor.sv
// Holds:       Passive slave-port monitor (independently tracks writes & reads).
// Why:         Reconstructs forwarded slave transactions for scoreboard routing/
//              integrity verification and coverage (Section 5.7).
// Connects to: slave_Agent_top/axil_slave_agent.sv, axil_scoreboard, axil_coverage.
//------------------------------------------------------------------------------

class axil_slave_monitor extends uvm_monitor;
    `uvm_component_utils(axil_slave_monitor)

    axil_slave_config cfg;
    virtual axil_if   vif;
    uvm_analysis_port #(axil_slave_xtn) ap;

    function new(string name = "axil_slave_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_slave_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_slave_config not found in axil_slave_monitor")
        vif = cfg.vif;
    endfunction

    task run_phase(uvm_phase phase);
        axil_slave_xtn   cur_wr = null;
        axil_slave_xtn   cur_rd = null;
        longint unsigned cyc = 0;
        longint unsigned wr_req_done_cyc = 0;
        longint unsigned rd_req_done_cyc = 0;
        bit              b_valid_seen = 0;
        bit              r_valid_seen = 0;

        forever begin
            @(vif.slv_mon_cb);
            cyc++;

            if (vif.slv_mon_cb.ARESETn !== 1'b1) begin
                if (cur_wr != null && (cur_wr.aw_seen || cur_wr.w_seen)) begin
                    cur_wr.aborted = 1'b1;
                    ap.write(cur_wr);
                end
                if (cur_rd != null) begin
                    cur_rd.aborted = 1'b1;
                    ap.write(cur_rd);
                end
                cur_wr       = null;
                cur_rd       = null;
                b_valid_seen = 0;
                r_valid_seen = 0;
                continue;
            end

            // Track write channel independently from read channel (REQ-10).
            if (vif.slv_mon_cb.AWVALID && vif.slv_mon_cb.AWREADY) begin
                if (cur_wr == null) begin
                    cur_wr          = axil_slave_xtn::type_id::create("slv_wr_xtn");
                    cur_wr.slave_id = cfg.slave_id;
                    cur_wr.kind     = AXIL_WRITE;
                end
                cur_wr.aw_seen = 1'b1;
                cur_wr.addr    = vif.slv_mon_cb.AWADDR;
                cur_wr.prot    = vif.slv_mon_cb.AWPROT;
                if (cur_wr.w_seen)
                    wr_req_done_cyc = cyc;
            end

            if (vif.slv_mon_cb.WVALID && vif.slv_mon_cb.WREADY) begin
                if (cur_wr == null) begin
                    cur_wr          = axil_slave_xtn::type_id::create("slv_wr_xtn");
                    cur_wr.slave_id = cfg.slave_id;
                    cur_wr.kind     = AXIL_WRITE;
                end
                cur_wr.w_seen = 1'b1;
                cur_wr.wdata  = vif.slv_mon_cb.WDATA;
                cur_wr.wstrb  = vif.slv_mon_cb.WSTRB;
                if (cur_wr.aw_seen)
                    wr_req_done_cyc = cyc;
            end

            if (cur_wr != null && cur_wr.aw_seen && cur_wr.w_seen && !b_valid_seen && vif.slv_mon_cb.BVALID) begin
                b_valid_seen      = 1'b1;
                cur_wr.resp_delay = int'(cyc - wr_req_done_cyc - 1);
            end

            if (vif.slv_mon_cb.BVALID && vif.slv_mon_cb.BREADY) begin
                if (cur_wr == null) begin
                    cur_wr          = axil_slave_xtn::type_id::create("slv_wr_xtn");
                    cur_wr.slave_id = cfg.slave_id;
                    cur_wr.kind     = AXIL_WRITE;
                end
                if (!b_valid_seen)
                    cur_wr.resp_delay = int'(cyc - wr_req_done_cyc - 1);
                cur_wr.resp    = axil_resp_e'(vif.slv_mon_cb.BRESP);
                cur_wr.aborted = 1'b0;
                ap.write(cur_wr);
                cur_wr       = null;
                b_valid_seen = 1'b0;
            end

            // Track read channel.
            if (vif.slv_mon_cb.ARVALID && vif.slv_mon_cb.ARREADY) begin
                cur_rd          = axil_slave_xtn::type_id::create("slv_rd_xtn");
                cur_rd.slave_id = cfg.slave_id;
                cur_rd.kind     = AXIL_READ;
                cur_rd.addr     = vif.slv_mon_cb.ARADDR;
                cur_rd.prot     = vif.slv_mon_cb.ARPROT;
                rd_req_done_cyc = cyc;
                r_valid_seen    = 1'b0;
            end

            if (cur_rd != null && !r_valid_seen && vif.slv_mon_cb.RVALID) begin
                r_valid_seen      = 1'b1;
                cur_rd.resp_delay = int'(cyc - rd_req_done_cyc - 1);
            end

            if (vif.slv_mon_cb.RVALID && vif.slv_mon_cb.RREADY) begin
                if (cur_rd == null) begin
                    cur_rd          = axil_slave_xtn::type_id::create("slv_rd_xtn");
                    cur_rd.slave_id = cfg.slave_id;
                    cur_rd.kind     = AXIL_READ;
                end
                if (!r_valid_seen)
                    cur_rd.resp_delay = int'(cyc - rd_req_done_cyc - 1);
                cur_rd.rdata   = vif.slv_mon_cb.RDATA;
                cur_rd.resp    = axil_resp_e'(vif.slv_mon_cb.RRESP);
                cur_rd.aborted = 1'b0;
                ap.write(cur_rd);
                cur_rd       = null;
                r_valid_seen = 1'b0;
            end
        end
    endtask

endclass
