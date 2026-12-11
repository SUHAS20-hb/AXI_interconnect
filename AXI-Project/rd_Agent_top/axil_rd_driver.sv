//------------------------------------------------------------------------------
// File:        rd_Agent_top/axil_rd_driver.sv
// Holds:       Active read master driver (AR and RREADY channels).
// Why:         Drives read transactions with configurable delays (REQ-09),
//              zero-idle back-to-back reads (REQ-11), and reset abort (5.5).
// Connects to: rd_Agent_top/axil_read_agent.sv, rtl/axil_if.sv (rd_drv_cb).
//------------------------------------------------------------------------------

class axil_rd_driver extends uvm_driver #(axil_read_xtn);
    `uvm_component_utils(axil_rd_driver)

    axil_ragent_config cfg;
    virtual axil_if    vif;

    function new(string name = "axil_rd_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_ragent_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_ragent_config not found in axil_rd_driver")
        vif = cfg.vif;
    endfunction

    task automatic clear_signals();
        vif.rd_drv_cb.ARVALID <= 1'b0;
        vif.rd_drv_cb.ARADDR  <= 32'h0;
        vif.rd_drv_cb.ARPROT  <= 3'b0;
        vif.rd_drv_cb.RREADY  <= 1'b0;
    endtask

    task automatic wait_for_reset_release();
        clear_signals();
        do begin
            @(vif.rd_drv_cb);
            clear_signals();
        end while (vif.rd_drv_cb.ARESETn !== 1'b1);
    endtask

    task automatic drive_read_txn(axil_read_xtn txn);
        repeat (txn.ar_delay) @(vif.rd_drv_cb);
        vif.rd_drv_cb.ARADDR  <= txn.addr;
        vif.rd_drv_cb.ARPROT  <= txn.prot;
        vif.rd_drv_cb.ARVALID <= 1'b1;

        do @(vif.rd_drv_cb);
        while (vif.rd_drv_cb.ARREADY !== 1'b1);
        vif.rd_drv_cb.ARVALID <= 1'b0;

        // Pre-assert RREADY when r_ready_delay == 0 to hit zero-delay handshake (C01).
        if (txn.r_ready_delay == 0) begin
            vif.rd_drv_cb.RREADY <= 1'b1;
            do @(vif.rd_drv_cb);
            while (vif.rd_drv_cb.RVALID !== 1'b1);
        end else begin
            vif.rd_drv_cb.RREADY <= 1'b0;
            do @(vif.rd_drv_cb);
            while (vif.rd_drv_cb.RVALID !== 1'b1);
            repeat (txn.r_ready_delay) @(vif.rd_drv_cb);
            vif.rd_drv_cb.RREADY <= 1'b1;
            @(vif.rd_drv_cb);
        end

        txn.rdata = vif.rd_drv_cb.RDATA;
        txn.rresp = axil_resp_e'(vif.rd_drv_cb.RRESP);
        vif.rd_drv_cb.RREADY <= 1'b0;
    endtask

    task run_phase(uvm_phase phase);
        axil_read_xtn req;
        wait_for_reset_release();

        forever begin
            seq_item_port.get_next_item(req);
            req.aborted = 1'b0;

            if (vif.rd_drv_cb.ARESETn !== 1'b1)
                wait_for_reset_release();

            fork
                drive_read_txn(req);
                begin
                    do @(vif.rd_drv_cb);
                    while (vif.rd_drv_cb.ARESETn === 1'b1);
                end
            join_any
            disable fork;

            if (vif.rd_drv_cb.ARESETn !== 1'b1) begin
                req.aborted = 1'b1;
                `uvm_info("RD_DRV", $sformatf("Read aborted by reset: %s", req.convert2string()), UVM_MEDIUM)
                wait_for_reset_release();
            end

            seq_item_port.item_done();
        end
    endtask

endclass
