//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_driver.sv
// Holds:       Reactive AXI4-Lite slave response driver (AW/W/B and AR/R).
// Why:         Accepts AW/W in any order with configurable ready & response
//              delays, updates backing memory on OKAY writes only (D9, D11),
//              supports stuck mode (EI-C7), and injects Category D slave
//              violations (EI-D4..D7) (Section 5.6).
// Connects to: slave_Agent_top/axil_slave_agent.sv, rtl/axil_if.sv (slv_drv_cb).
//------------------------------------------------------------------------------

class axil_slave_driver extends uvm_driver #(axil_slave_xtn);
    `uvm_component_utils(axil_slave_driver)

    axil_slave_config cfg;
    virtual axil_if   vif;
    int unsigned      txn_cnt = 0;

    function new(string name = "axil_slave_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_slave_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_slave_config not found in axil_slave_driver")
        vif = cfg.vif;
    endfunction

    task automatic clear_signals();
        vif.slv_drv_cb.AWREADY <= 1'b0;
        vif.slv_drv_cb.WREADY  <= 1'b0;
        vif.slv_drv_cb.BVALID  <= 1'b0;
        vif.slv_drv_cb.BRESP   <= 2'b00;
        vif.slv_drv_cb.ARREADY <= 1'b0;
        vif.slv_drv_cb.RVALID  <= 1'b0;
        vif.slv_drv_cb.RDATA   <= 32'h0;
        vif.slv_drv_cb.RRESP   <= 2'b00;
    endtask

    task automatic wait_for_reset_release();
        clear_signals();
        do begin
            @(vif.slv_drv_cb);
            clear_signals();
        end while (vif.slv_drv_cb.ARESETn !== 1'b1);
    endtask

    // Independent reactive write path (AW, W in either order -> B response).
    task automatic run_write_path();
        bit [31:0]   awaddr_l;
        bit [31:0]   wdata_l;
        bit [3:0]    wstrb_l;
        int unsigned aw_dly;
        int unsigned w_dly;
        int unsigned resp_dly;
        axil_resp_e  resp;

        forever begin
            aw_dly   = $urandom_range(cfg.aw_ready_min, cfg.aw_ready_max);
            w_dly    = $urandom_range(cfg.w_ready_min,  cfg.w_ready_max);
            resp_dly = $urandom_range(cfg.resp_delay_min, cfg.resp_delay_max);

            // Accept AW and W concurrently and independently (REQ-08, EI-B1).
            fork
                begin
                    if (aw_dly == 0) begin
                        vif.slv_drv_cb.AWREADY <= 1'b1;
                        do @(vif.slv_drv_cb);
                        while (vif.slv_drv_cb.AWVALID !== 1'b1);
                    end else begin
                        vif.slv_drv_cb.AWREADY <= 1'b0;
                        do @(vif.slv_drv_cb);
                        while (vif.slv_drv_cb.AWVALID !== 1'b1);
                        repeat (aw_dly - 1) @(vif.slv_drv_cb);
                        vif.slv_drv_cb.AWREADY <= 1'b1;
                        @(vif.slv_drv_cb);
                    end
                    awaddr_l = vif.slv_drv_cb.AWADDR;
                    vif.slv_drv_cb.AWREADY <= 1'b0;

                    // EI-D4: assert BVALID immediately after AW before W handshake completes.
                    if (cfg.inj_viol == VIOL_B_BEFORE_AWW) begin
                        cfg.inj_viol = VIOL_NONE;
                        vif.slv_drv_cb.BVALID <= 1'b1;
                        vif.slv_drv_cb.BRESP  <= RESP_OKAY;
                        @(vif.slv_drv_cb);
                        vif.slv_drv_cb.BVALID <= 1'b0;
                    end
                end

                begin
                    if (w_dly == 0) begin
                        vif.slv_drv_cb.WREADY <= 1'b1;
                        do @(vif.slv_drv_cb);
                        while (vif.slv_drv_cb.WVALID !== 1'b1);
                    end else begin
                        vif.slv_drv_cb.WREADY <= 1'b0;
                        do @(vif.slv_drv_cb);
                        while (vif.slv_drv_cb.WVALID !== 1'b1);
                        repeat (w_dly - 1) @(vif.slv_drv_cb);
                        vif.slv_drv_cb.WREADY <= 1'b1;
                        @(vif.slv_drv_cb);
                    end
                    wdata_l = vif.slv_drv_cb.WDATA;
                    wstrb_l = vif.slv_drv_cb.WSTRB;
                    vif.slv_drv_cb.WREADY <= 1'b0;
                end
            join

            txn_cnt++;
            if (cfg.stuck_mode && (txn_cnt > cfg.stuck_after_n)) begin
                // EI-C7: intentionally stall BVALID forever until reset/watchdog fires.
                forever @(vif.slv_drv_cb);
            end

            resp = cfg.wr_err_policy.decide_resp(awaddr_l);
            // D9: update backing memory only on OKAY writes.
            if (resp == RESP_OKAY)
                cfg.mem.write(awaddr_l, wdata_l, wstrb_l);

            repeat (resp_dly) @(vif.slv_drv_cb);

            // EI-D6: drive illegal EXOKAY response.
            if (cfg.inj_viol == VIOL_EXOKAY) begin
                cfg.inj_viol = VIOL_NONE;
                vif.slv_drv_cb.BRESP <= RESP_EXOKAY;
            end else begin
                vif.slv_drv_cb.BRESP <= resp;
            end
            vif.slv_drv_cb.BVALID <= 1'b1;

            @(vif.slv_drv_cb);
            // EI-D7: mutate BRESP while BVALID is high and BREADY is low.
            if (cfg.inj_viol == VIOL_CHG_BRESP && vif.slv_drv_cb.BREADY !== 1'b1) begin
                cfg.inj_viol = VIOL_NONE;
                vif.slv_drv_cb.BRESP <= (resp == RESP_OKAY) ? RESP_SLVERR : RESP_OKAY;
                @(vif.slv_drv_cb);
            end

            while (vif.slv_drv_cb.BREADY !== 1'b1)
                @(vif.slv_drv_cb);
            vif.slv_drv_cb.BVALID <= 1'b0;
        end
    endtask

    // Independent reactive read path (AR -> R response).
    task automatic run_read_path();
        bit [31:0]   araddr_l;
        bit [31:0]   rdata_l;
        int unsigned ar_dly;
        int unsigned resp_dly;
        axil_resp_e  resp;

        forever begin
            ar_dly   = $urandom_range(cfg.ar_ready_min, cfg.ar_ready_max);
            resp_dly = $urandom_range(cfg.resp_delay_min, cfg.resp_delay_max);

            if (ar_dly == 0) begin
                vif.slv_drv_cb.ARREADY <= 1'b1;
                do begin
                    @(vif.slv_drv_cb);
                    // EI-D5: assert RVALID spuriously before AR handshake completes.
                    if (cfg.inj_viol == VIOL_R_BEFORE_AR) begin
                        cfg.inj_viol = VIOL_NONE;
                        vif.slv_drv_cb.RDATA  <= 32'hDEAD_BEEF;
                        vif.slv_drv_cb.RRESP  <= RESP_OKAY;
                        vif.slv_drv_cb.RVALID <= 1'b1;
                        @(vif.slv_drv_cb);
                        vif.slv_drv_cb.RVALID <= 1'b0;
                    end
                end while (vif.slv_drv_cb.ARVALID !== 1'b1);
            end else begin
                vif.slv_drv_cb.ARREADY <= 1'b0;
                do begin
                    @(vif.slv_drv_cb);
                    if (cfg.inj_viol == VIOL_R_BEFORE_AR) begin
                        cfg.inj_viol = VIOL_NONE;
                        vif.slv_drv_cb.RDATA  <= 32'hDEAD_BEEF;
                        vif.slv_drv_cb.RRESP  <= RESP_OKAY;
                        vif.slv_drv_cb.RVALID <= 1'b1;
                        @(vif.slv_drv_cb);
                        vif.slv_drv_cb.RVALID <= 1'b0;
                    end
                end while (vif.slv_drv_cb.ARVALID !== 1'b1);
                repeat (ar_dly - 1) @(vif.slv_drv_cb);
                vif.slv_drv_cb.ARREADY <= 1'b1;
                @(vif.slv_drv_cb);
            end
            araddr_l = vif.slv_drv_cb.ARADDR;
            vif.slv_drv_cb.ARREADY <= 1'b0;

            txn_cnt++;
            if (cfg.stuck_mode && (txn_cnt > cfg.stuck_after_n)) begin
                forever @(vif.slv_drv_cb);
            end

            resp    = cfg.rd_err_policy.decide_resp(araddr_l);
            rdata_l = cfg.mem.read(araddr_l);

            repeat (resp_dly) @(vif.slv_drv_cb);

            vif.slv_drv_cb.RDATA  <= rdata_l;
            vif.slv_drv_cb.RRESP  <= resp;
            vif.slv_drv_cb.RVALID <= 1'b1;

            do @(vif.slv_drv_cb);
            while (vif.slv_drv_cb.RREADY !== 1'b1);
            vif.slv_drv_cb.RVALID <= 1'b0;
        end
    endtask

    task run_phase(uvm_phase phase);
        // Drain any optional config sequence items cleanly without blocking reactive bus loops.
        fork
            forever begin
                axil_slave_xtn req;
                seq_item_port.get_next_item(req);
                seq_item_port.item_done();
            end
            forever begin
                wait_for_reset_release();
                fork
                    run_write_path();
                    run_read_path();
                    begin
                        do @(vif.slv_drv_cb);
                        while (vif.slv_drv_cb.ARESETn === 1'b1);
                    end
                join_any
                disable fork;
            end
        join
    endtask

endclass
