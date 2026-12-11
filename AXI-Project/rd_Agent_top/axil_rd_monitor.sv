//------------------------------------------------------------------------------
// File:        rd_Agent_top/axil_rd_monitor.sv
// Holds:       Passive read channel monitor (AR and R).
// Why:         Rebuilds completed (or reset-aborted) read transactions and
//              publishes them to scoreboard and coverage (Section 5.7).
// Connects to: rd_Agent_top/axil_read_agent.sv, axil_scoreboard, axil_coverage.
//------------------------------------------------------------------------------

class axil_rd_monitor extends uvm_monitor;
    `uvm_component_utils(axil_rd_monitor)

    axil_ragent_config cfg;
    virtual axil_if    vif;
    uvm_analysis_port #(axil_read_xtn) ap;

    function new(string name = "axil_rd_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_ragent_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_ragent_config not found in axil_rd_monitor")
        vif = cfg.vif;
    endfunction

    task run_phase(uvm_phase phase);
        axil_read_xtn    cur;
        longint unsigned cyc = 0;
        longint unsigned last_r_cyc = 0;
        int unsigned     ar_stall  = 0;
        int unsigned     r_stall   = 0;
        bit              ar_active = 0;

        forever begin
            @(vif.rd_mon_cb);
            cyc++;

            if (vif.rd_mon_cb.ARESETn !== 1'b1) begin
                if (cur != null && cur.ar_seen && !cur.r_seen) begin
                    cur.aborted = 1'b1;
                    ap.write(cur);
                end
                cur        = null;
                ar_stall   = 0;
                r_stall    = 0;
                ar_active  = 0;
                last_r_cyc = cyc;
                continue;
            end

            if (vif.rd_mon_cb.ARVALID && !ar_active) begin
                ar_active = 1'b1;
                ar_stall  = int'(cyc - last_r_cyc - 1);
            end
            if (vif.rd_mon_cb.RVALID && !vif.rd_mon_cb.RREADY)
                r_stall++;

            if (vif.rd_mon_cb.ARVALID && vif.rd_mon_cb.ARREADY) begin
                if (cur == null) begin
                    cur = axil_read_xtn::type_id::create("rd_mon_xtn");
                    cur.delay_profile = cfg.delay_profile;
                end
                cur.ar_seen      = 1'b1;
                cur.addr         = vif.rd_mon_cb.ARADDR;
                cur.prot         = vif.rd_mon_cb.ARPROT;
                cur.ar_time      = cyc;
                cur.obs_ar_delay = ar_stall;
                ar_active        = 1'b0;
            end

            if (vif.rd_mon_cb.RVALID && vif.rd_mon_cb.RREADY) begin
                if (cur == null)
                    cur = axil_read_xtn::type_id::create("rd_mon_xtn");
                cur.r_seen      = 1'b1;
                cur.rdata       = vif.rd_mon_cb.RDATA;
                cur.rresp       = axil_resp_e'(vif.rd_mon_cb.RRESP);
                cur.r_time      = cyc;
                cur.obs_r_delay = r_stall;
                cur.aborted     = 1'b0;
                ap.write(cur);
                cur        = null;
                ar_stall   = 0;
                r_stall    = 0;
                last_r_cyc = cyc;
            end
        end
    endtask

endclass
