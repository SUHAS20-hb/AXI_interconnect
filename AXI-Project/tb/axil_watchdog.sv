//------------------------------------------------------------------------------
// File:        tb/axil_watchdog.sv
// Holds:       No-progress bus watchdog component.
// Why:         Detects hangs/deadlocks (REQ-10, REQ-16, BUG-10, BUG-13) and
//              validates Config A stuck-slave detection (EI-C7).
// Connects to: tb/axil_tb.sv, rtl/axil_if.sv (m_vif).
//------------------------------------------------------------------------------

class axil_watchdog extends uvm_component;
    `uvm_component_utils(axil_watchdog)

    axil_env_config env_cfg;
    virtual axil_if m_vif;
    bit             timed_out = 1'b0;

    function new(string name = "axil_watchdog", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_env_config)::get(this, "", "env_cfg", env_cfg))
            `uvm_fatal("NOCFG", "axil_env_config not found in axil_watchdog")
        m_vif = env_cfg.m_vif;
    endfunction

    task run_phase(uvm_phase phase);
        int unsigned idle_cnt = 0;
        bit          wr_inflight = 1'b0;
        bit          rd_inflight = 1'b0;

        forever begin
            @(m_vif.wr_mon_cb);
            if (!env_cfg.has_watchdog || m_vif.wr_mon_cb.ARESETn !== 1'b1) begin
                idle_cnt    = 0;
                wr_inflight = 1'b0;
                rd_inflight = 1'b0;
                continue;
            end

            if (m_vif.wr_mon_cb.AWVALID || m_vif.wr_mon_cb.WVALID)
                wr_inflight = 1'b1;
            if (m_vif.wr_mon_cb.BVALID && m_vif.wr_mon_cb.BREADY)
                wr_inflight = 1'b0;

            if (m_vif.rd_mon_cb.ARVALID)
                rd_inflight = 1'b1;
            if (m_vif.rd_mon_cb.RVALID && m_vif.rd_mon_cb.RREADY)
                rd_inflight = 1'b0;

            // Reset counter whenever any channel completes a handshake.
            if ((m_vif.wr_mon_cb.AWVALID && m_vif.wr_mon_cb.AWREADY) ||
                (m_vif.wr_mon_cb.WVALID  && m_vif.wr_mon_cb.WREADY)  ||
                (m_vif.wr_mon_cb.BVALID  && m_vif.wr_mon_cb.BREADY)  ||
                (m_vif.rd_mon_cb.ARVALID && m_vif.rd_mon_cb.ARREADY) ||
                (m_vif.rd_mon_cb.RVALID  && m_vif.rd_mon_cb.RREADY)) begin
                idle_cnt = 0;
            end else if (wr_inflight || rd_inflight) begin
                idle_cnt++;
            end else begin
                idle_cnt = 0;
            end

            if (idle_cnt >= env_cfg.watchdog_cycles) begin
                timed_out = 1'b1;
                if (env_cfg.expect_watchdog_hang) begin
                    `uvm_info("WATCHDOG", $sformatf("Expected watchdog timeout after %0d idle cycles (EI-C7)",
                                                    idle_cnt), UVM_LOW)
                    idle_cnt = 0;
                end else begin
                    `uvm_fatal("WATCHDOG", $sformatf("Bus stalled for %0d cycles (wr=%0b rd=%0b)",
                                                     idle_cnt, wr_inflight, rd_inflight))
                end
            end
        end
    endtask

endclass
