//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_wr_monitor.sv
// Holds:       Passive write channel monitor (AW, W, B).
// Why:         Rebuilds completed (or reset-aborted) write transactions and
//              publishes them to scoreboard and coverage (Section 5.7).
// Connects to: wr_Agent_top/axil_write_agent.sv, axil_scoreboard, axil_coverage.
//------------------------------------------------------------------------------

class axil_wr_monitor extends uvm_monitor;
    `uvm_component_utils(axil_wr_monitor)

    axil_wagent_config cfg;
    virtual axil_if    vif;
    uvm_analysis_port #(axil_write_xtn) ap;

    function new(string name = "axil_wr_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_wagent_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_wagent_config not found in axil_wr_monitor")
        vif = cfg.vif;
    endfunction

    task run_phase(uvm_phase phase);
        axil_write_xtn   cur;
        longint unsigned cyc = 0;
        longint unsigned last_b_cyc = 0;
        int unsigned     aw_stall = 0;
        int unsigned     w_stall  = 0;
        int unsigned     b_stall  = 0;
        bit              aw_active = 0;
        bit              w_active  = 0;
        bit              b_active  = 0;

        forever begin
            @(vif.wr_mon_cb);
            cyc++;

            if (vif.wr_mon_cb.ARESETn !== 1'b1) begin
                // Publish aborted in-flight write so scoreboard marks uncertain words (5.8).
                if (cur != null && (cur.aw_seen || cur.w_seen) && !cur.b_seen) begin
                    cur.aborted = 1'b1;
                    ap.write(cur);
                end
                cur        = null;
                aw_stall   = 0;
                w_stall    = 0;
                b_stall    = 0;
                aw_active  = 0;
                w_active   = 0;
                b_active   = 0;
                last_b_cyc = cyc;
                continue;
            end

            // Track master-side idle/stall cycles for coverage.
            if (vif.wr_mon_cb.AWVALID && !aw_active) begin
                aw_active = 1'b1;
                aw_stall  = int'(cyc - last_b_cyc - 1);
            end
            if (vif.wr_mon_cb.WVALID && !w_active) begin
                w_active = 1'b1;
                w_stall  = int'(cyc - last_b_cyc - 1);
            end
            if (vif.wr_mon_cb.BVALID && !vif.wr_mon_cb.BREADY)
                b_stall++;

            if (vif.wr_mon_cb.AWVALID && vif.wr_mon_cb.AWREADY) begin
                if (cur == null) begin
                    cur = axil_write_xtn::type_id::create("wr_mon_xtn");
                    cur.delay_profile = cfg.delay_profile;
                end
                cur.aw_seen      = 1'b1;
                cur.addr         = vif.wr_mon_cb.AWADDR;
                cur.prot         = vif.wr_mon_cb.AWPROT;
                cur.aw_time      = cyc;
                cur.obs_aw_delay = aw_stall;
                aw_active        = 1'b0;
            end

            if (vif.wr_mon_cb.WVALID && vif.wr_mon_cb.WREADY) begin
                if (cur == null) begin
                    cur = axil_write_xtn::type_id::create("wr_mon_xtn");
                    cur.delay_profile = cfg.delay_profile;
                end
                cur.w_seen      = 1'b1;
                cur.wdata       = vif.wr_mon_cb.WDATA;
                cur.wstrb       = vif.wr_mon_cb.WSTRB;
                cur.w_time      = cyc;
                cur.obs_w_delay = w_stall;
                w_active        = 1'b0;
            end

            if (vif.wr_mon_cb.BVALID && vif.wr_mon_cb.BREADY) begin
                if (cur == null)
                    cur = axil_write_xtn::type_id::create("wr_mon_xtn");
                cur.b_seen      = 1'b1;
                cur.bresp       = axil_resp_e'(vif.wr_mon_cb.BRESP);
                cur.b_time      = cyc;
                cur.obs_b_delay = b_stall;
                cur.aborted     = 1'b0;

                if (cur.aw_time < cur.w_time)
                    cur.obs_order = AW_FIRST;
                else if (cur.w_time < cur.aw_time)
                    cur.obs_order = W_FIRST;
                else
                    cur.obs_order = SIMULTANEOUS;

                ap.write(cur);
                cur        = null;
                aw_stall   = 0;
                w_stall    = 0;
                b_stall    = 0;
                last_b_cyc = cyc;
            end
        end
    endtask

endclass
