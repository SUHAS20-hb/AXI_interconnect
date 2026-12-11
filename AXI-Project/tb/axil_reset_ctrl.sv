//------------------------------------------------------------------------------
// File:        tb/axil_reset_ctrl.sv
// Holds:       Synchronous reset controller UVM component.
// Why:         Drives initial reset and mid-flight reset pulses (EI-C1..C4),
//              classifies bus reset phase, and notifies coverage (5.2, 5.9).
// Connects to: tb/axil_tb.sv, tb/axil_virtual_sequencer.sv, tb/top.sv.
//------------------------------------------------------------------------------

// Declared in tb_defs.sv scope inside axil_test_pkg; top.sv samples it on posedge ACLK.
bit g_rst_req = 1'b1;

class axil_reset_ctrl extends uvm_component;
    `uvm_component_utils(axil_reset_ctrl)

    virtual axil_if m_vif;
    uvm_analysis_port #(reset_phase_e) reset_ap;

    function new(string name = "axil_reset_ctrl", uvm_component parent = null);
        super.new(name, parent);
        reset_ap = new("reset_ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axil_if)::get(this, "", "m_vif", m_vif))
            `uvm_fatal("NOVIF", "m_vif not found in axil_reset_ctrl")
    endfunction

    // Classify current master-bus phase for cg_reset before asserting reset.
    function reset_phase_e sample_bus_phase();
        if ((m_vif.BVALID && !m_vif.BREADY) || (m_vif.RVALID && !m_vif.RREADY))
            return RST_STALLED_RESP;
        if (m_vif.ARVALID && !m_vif.RVALID)
            return RST_WAIT_R;
        if (m_vif.AWVALID && !m_vif.WVALID)
            return RST_AFTER_AW;
        if (m_vif.WVALID && !m_vif.BVALID)
            return RST_AFTER_W;
        if (m_vif.AWVALID || m_vif.WVALID)
            return RST_WAIT_B;
        return RST_IDLE;
    endfunction

    task automatic apply_reset(int unsigned cycles = 5, bit report_cov = 1'b0,
                               reset_phase_e explicit_phase = RST_IDLE,
                               bit use_explicit_phase = 1'b0);
        reset_phase_e ph;
        ph = use_explicit_phase ? explicit_phase : sample_bus_phase();
        if (report_cov)
            reset_ap.write(ph);

        g_rst_req = 1'b1;
        repeat (cycles) @(posedge m_vif.ACLK);
        g_rst_req = 1'b0;
        // Wait until synchronous ARESETn deasserts on bus.
        do @(posedge m_vif.ACLK);
        while (m_vif.ARESETn !== 1'b1);
    endtask

    // Wait for a specific AXI handshake state then inject synchronous reset (EI-C1..C4).
    task automatic inject_reset_at(reset_phase_e target_phase, int unsigned rst_cycles = 5);
        int unsigned guard = 0;
        case (target_phase)
            RST_IDLE: begin
                apply_reset(rst_cycles, 1'b1, RST_IDLE, 1'b1);
            end
            RST_AFTER_AW: begin
                while (!(m_vif.AWVALID && m_vif.AWREADY) && guard < 200) begin
                    @(posedge m_vif.ACLK);
                    guard++;
                end
                apply_reset(rst_cycles, 1'b1, RST_AFTER_AW, 1'b1);
            end
            RST_AFTER_W: begin
                while (!(m_vif.WVALID && m_vif.WREADY) && guard < 200) begin
                    @(posedge m_vif.ACLK);
                    guard++;
                end
                apply_reset(rst_cycles, 1'b1, RST_AFTER_W, 1'b1);
            end
            RST_WAIT_B: begin
                while (!((m_vif.AWVALID && m_vif.AWREADY) || (m_vif.WVALID && m_vif.WREADY)) && guard < 200) begin
                    @(posedge m_vif.ACLK);
                    guard++;
                end
                repeat (2) @(posedge m_vif.ACLK);
                apply_reset(rst_cycles, 1'b1, RST_WAIT_B, 1'b1);
            end
            RST_WAIT_R: begin
                while (!(m_vif.ARVALID && m_vif.ARREADY) && guard < 200) begin
                    @(posedge m_vif.ACLK);
                    guard++;
                end
                @(posedge m_vif.ACLK);
                apply_reset(rst_cycles, 1'b1, RST_WAIT_R, 1'b1);
            end
            RST_STALLED_RESP: begin
                while (!((m_vif.BVALID && !m_vif.BREADY) || (m_vif.RVALID && !m_vif.RREADY)) && guard < 200) begin
                    @(posedge m_vif.ACLK);
                    guard++;
                end
                apply_reset(rst_cycles, 1'b1, RST_STALLED_RESP, 1'b1);
            end
        endcase
    endtask

endclass
