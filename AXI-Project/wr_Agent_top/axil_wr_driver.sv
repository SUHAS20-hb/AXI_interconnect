//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_wr_driver.sv
// Holds:       Active write master driver (AW, W, BREADY channels).
// Why:         Drives write transactions with independent AW/W ordering (REQ-08),
//              channel delays (REQ-09), mid-flight reset abort (5.5, 5.9), and
//              Category D violation hooks (EI-D1, EI-D2, EI-D3, EI-D8).
// Connects to: wr_Agent_top/axil_write_agent.sv, rtl/axil_if.sv (wr_drv_cb).
//------------------------------------------------------------------------------

class axil_wr_driver extends uvm_driver #(axil_write_xtn);
    `uvm_component_utils(axil_wr_driver)

    axil_wagent_config cfg;
    virtual axil_if    vif;

    function new(string name = "axil_wr_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_wagent_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_wagent_config not found in axil_wr_driver")
        vif = cfg.vif;
    endfunction

    task automatic clear_signals();
        vif.wr_drv_cb.AWVALID <= 1'b0;
        vif.wr_drv_cb.AWADDR  <= 32'h0;
        vif.wr_drv_cb.AWPROT  <= 3'b0;
        vif.wr_drv_cb.WVALID  <= 1'b0;
        vif.wr_drv_cb.WDATA   <= 32'h0;
        vif.wr_drv_cb.WSTRB   <= 4'b0;
        vif.wr_drv_cb.BREADY  <= 1'b0;
    endtask

    task automatic wait_for_reset_release();
        clear_signals();
        do begin
            @(vif.wr_drv_cb);
            clear_signals();
        end while (vif.wr_drv_cb.ARESETn !== 1'b1);
    endtask

    // Drive AW channel; supports EI-D1, EI-D2, and EI-D8 checker validation.
    task automatic drive_aw(axil_write_xtn txn);
        repeat (txn.aw_delay) @(vif.wr_drv_cb);

        if (txn.inj_viol == VIOL_X_PAYLOAD) begin
            vif.wr_drv_cb.AWADDR  <= 32'hxxxx_xxxx;
            vif.wr_drv_cb.AWPROT  <= txn.prot;
            vif.wr_drv_cb.AWVALID <= 1'b1;
            @(vif.wr_drv_cb);
            // Restore valid address so transaction can finish or reset can clean up.
            vif.wr_drv_cb.AWADDR  <= txn.addr;
        end else begin
            vif.wr_drv_cb.AWADDR  <= txn.addr;
            vif.wr_drv_cb.AWPROT  <= txn.prot;
            vif.wr_drv_cb.AWVALID <= 1'b1;
        end

        @(vif.wr_drv_cb);
        if (txn.inj_viol == VIOL_DROP_AWVALID && vif.wr_drv_cb.AWREADY !== 1'b1) begin
            vif.wr_drv_cb.AWVALID <= 1'b0; // EI-D1: drops AWVALID while stalled
            @(vif.wr_drv_cb);
            vif.wr_drv_cb.AWVALID <= 1'b1;
            @(vif.wr_drv_cb);
        end else if (txn.inj_viol == VIOL_CHG_AWADDR && vif.wr_drv_cb.AWREADY !== 1'b1) begin
            vif.wr_drv_cb.AWADDR  <= txn.addr ^ 32'h0000_0004; // EI-D2: mutates AWADDR while stalled
            @(vif.wr_drv_cb);
        end

        while (vif.wr_drv_cb.AWREADY !== 1'b1)
            @(vif.wr_drv_cb);
        vif.wr_drv_cb.AWVALID <= 1'b0;
    endtask

    // Drive W channel; supports EI-D3 checker validation.
    task automatic drive_w(axil_write_xtn txn);
        repeat (txn.w_delay) @(vif.wr_drv_cb);
        vif.wr_drv_cb.WDATA  <= txn.wdata;
        vif.wr_drv_cb.WSTRB  <= txn.wstrb;
        vif.wr_drv_cb.WVALID <= 1'b1;

        @(vif.wr_drv_cb);
        if (txn.inj_viol == VIOL_CHG_WDATA && vif.wr_drv_cb.WREADY !== 1'b1) begin
            vif.wr_drv_cb.WDATA <= txn.wdata ^ 32'h0000_0001; // EI-D3: mutates WDATA while stalled
            @(vif.wr_drv_cb);
        end

        while (vif.wr_drv_cb.WREADY !== 1'b1)
            @(vif.wr_drv_cb);
        vif.wr_drv_cb.WVALID <= 1'b0;
    endtask

    task automatic drive_write_txn(axil_write_xtn txn);
        case (txn.aw_w_order)
            AW_FIRST: begin
                drive_aw(txn);
                drive_w(txn);
            end
            W_FIRST: begin
                drive_w(txn);
                drive_aw(txn);
            end
            default: begin
                fork
                    drive_aw(txn);
                    drive_w(txn);
                join
            end
        endcase

        // Pre-assert BREADY when b_ready_delay == 0 to hit zero-delay handshake (C01).
        if (txn.b_ready_delay == 0) begin
            vif.wr_drv_cb.BREADY <= 1'b1;
            do @(vif.wr_drv_cb);
            while (vif.wr_drv_cb.BVALID !== 1'b1);
        end else begin
            vif.wr_drv_cb.BREADY <= 1'b0;
            do @(vif.wr_drv_cb);
            while (vif.wr_drv_cb.BVALID !== 1'b1);
            repeat (txn.b_ready_delay) @(vif.wr_drv_cb);
            vif.wr_drv_cb.BREADY <= 1'b1;
            @(vif.wr_drv_cb);
        end

        txn.bresp = axil_resp_e'(vif.wr_drv_cb.BRESP);
        vif.wr_drv_cb.BREADY <= 1'b0;
    endtask

    task run_phase(uvm_phase phase);
        axil_write_xtn req;
        wait_for_reset_release();

        forever begin
            seq_item_port.get_next_item(req);
            req.aborted = 1'b0;

            if (vif.wr_drv_cb.ARESETn !== 1'b1)
                wait_for_reset_release();

            // Race transaction execution against synchronous reset assertion (Section 5.5, 5.9).
            fork
                drive_write_txn(req);
                begin
                    do @(vif.wr_drv_cb);
                    while (vif.wr_drv_cb.ARESETn === 1'b1);
                end
            join_any
            disable fork;

            if (vif.wr_drv_cb.ARESETn !== 1'b1) begin
                req.aborted = 1'b1;
                `uvm_info("WR_DRV", $sformatf("Write aborted by reset: %s", req.convert2string()), UVM_MEDIUM)
                wait_for_reset_release();
            end

            seq_item_port.item_done();
        end
    endtask

endclass
