//------------------------------------------------------------------------------
// File:        tb/axil_coverage.sv
// Holds:       Functional coverage collector implementing all 10 covergroups
//              (Section 8).
// Why:         Measures stimulus & protocol reachability across transactions,
//              addresses, strobes, orderings, delays, B2B, concurrency, reset,
//              PROT, and error policies.
// Connects to: tb/axil_tb.sv (monitors + reset_ctrl).
//------------------------------------------------------------------------------

`uvm_analysis_imp_decl(_cov_wr)
`uvm_analysis_imp_decl(_cov_rd)
`uvm_analysis_imp_decl(_cov_slv)
`uvm_analysis_imp_decl(_cov_rst)

class axil_coverage extends uvm_component;
    `uvm_component_utils(axil_coverage)

    uvm_analysis_imp_cov_wr  #(axil_write_xtn, axil_coverage) wr_imp;
    uvm_analysis_imp_cov_rd  #(axil_read_xtn,  axil_coverage) rd_imp;
    uvm_analysis_imp_cov_slv #(axil_slave_xtn, axil_coverage) slv_imp;
    uvm_analysis_imp_cov_rst #(reset_phase_e,  axil_coverage) rst_imp;

    axil_env_config env_cfg;
    virtual axil_if m_vif;

    // Sample variables updated immediately before covergroup .sample() calls
    axil_kind_e     s_kind;
    axil_target_e   s_target;
    axil_resp_e     s_resp;
    bit [31:0]      s_addr;
    bit [3:0]       s_wstrb;
    bit [2:0]       s_prot;
    aw_w_order_e    s_order;
    delay_profile_e s_dly_prof;
    int unsigned    s_aw_dly, s_w_dly, s_ar_dly, s_b_dly, s_r_dly, s_slv_dly;
    bit [1:0]       s_delay_src; // 0=write master, 1=read master, 2=slave response

    axil_kind_e     s_prev_kind = AXIL_WRITE;
    axil_target_e   s_prev_tgt  = TGT_S0;
    bit             has_prev    = 1'b0;
    bit             s_same_tgt  = 1'b0;
    bit             s_zero_gap  = 1'b0;
    longint unsigned prev_end_cyc = 0;

    bit             s_conc_rw        = 1'b0;
    bit             s_conc_same_slv  = 1'b0;
    reset_phase_e   s_rst_phase      = RST_IDLE;
    int             s_slv_id         = 0;
    err_mode_e      s_err_mode       = ERR_NONE;

    // 1. Transaction kind x decoded target x response
    covergroup cg_txn;
        cp_kind: coverpoint s_kind;
        cp_tgt:  coverpoint s_target;
        cp_resp: coverpoint s_resp {
            bins okay   = {RESP_OKAY};
            bins slverr = {RESP_SLVERR};
            bins decerr = {RESP_DECERR};
            // EXOKAY is illegal in AXI4-Lite (ARM IHI 0022).
            illegal_bins exokay = {RESP_EXOKAY};
        }
        cx_txn: cross cp_kind, cp_tgt, cp_resp {
            // Mapped slaves never return DECERR in Config A; unmapped only returns DECERR.
            illegal_bins decerr_on_mapped   = binsof(cp_tgt) intersect {TGT_S0, TGT_S1, TGT_S2} &&
                                              binsof(cp_resp.decerr);
            illegal_bins non_decerr_unmap   = binsof(cp_tgt) intersect {TGT_UNMAPPED} &&
                                              !binsof(cp_resp.decerr);
        }
    endgroup

    // 2. Address boundaries and interior regions x kind
    covergroup cg_addr;
        cp_kind: coverpoint s_kind;
        cp_addr: coverpoint s_addr {
            bins s0_first   = {32'h0000_0000};
            bins s0_mid     = {[32'h0000_0004 : 32'h0000_0FF8]};
            bins s0_last    = {32'h0000_0FFC};
            bins s1_first   = {32'h0000_1000};
            bins s1_mid     = {[32'h0000_1004 : 32'h0000_1FF8]};
            bins s1_last    = {32'h0000_1FFC};
            bins hole_first = {32'h0000_2000};
            bins hole_mid   = {[32'h0000_2004 : 32'h0000_3FF8]};
            bins hole_last  = {32'h0000_3FFC};
            bins s2_first   = {32'h0000_4000};
            bins s2_mid     = {[32'h0000_4004 : 32'h0000_7FF8]};
            bins s2_last    = {32'h0000_7FFC};
            bins high_first = {32'h0000_8000};
            bins high_mid   = {[32'h0000_8004 : 32'hFFFF_FFF8]};
            bins high_top   = {32'hFFFF_FFFC};
        }
        cx_addr: cross cp_kind, cp_addr;
    endgroup

    // 3. Write strobes x target slave
    covergroup cg_strobe;
        cp_strb: coverpoint s_wstrb {
            bins zero     = {4'b0000};
            bins all_ones = {4'b1111};
            bins b0       = {4'b0001};
            bins b1       = {4'b0010};
            bins b2       = {4'b0100};
            bins b3       = {4'b1000};
            bins low_half = {4'b0011};
            bins hi_half  = {4'b1100};
            bins alt_a    = {4'b1010};
            bins alt_5    = {4'b0101};
            bins others   = default;
        }
        cp_tgt: coverpoint s_target {
            bins mapped[] = {TGT_S0, TGT_S1, TGT_S2};
            // Unmapped writes drop data (D7); detailed strobe cross focuses on mapped slaves.
            ignore_bins unmapped = {TGT_UNMAPPED};
        }
        cx_strobe: cross cp_strb, cp_tgt;
    endgroup

    // 4. AW/W ordering x backpressure profile (writes only)
    covergroup cg_order;
        cp_order: coverpoint s_order;
        cp_prof:  coverpoint s_dly_prof {
            bins profiles[] = {DLY_NONE, DLY_LIGHT, DLY_HEAVY, DLY_CORNER};
            // DLY_RANDOM spans underlying delay bins already measured in cg_delay.
            ignore_bins rnd = {DLY_RANDOM};
        }
        cx_order: cross cp_order, cp_prof;
    endgroup

    // 5. Channel delay histograms (master and slave)
    covergroup cg_delay;
        cp_aw: coverpoint s_aw_dly iff (s_delay_src == 2'd0) {
            bins d0 = {0}; bins d1 = {1}; bins d2_4 = {[2:4]}; bins d5_16 = {[5:16]}; bins d_hi = {[17:$]};
        }
        cp_w: coverpoint s_w_dly iff (s_delay_src == 2'd0) {
            bins d0 = {0}; bins d1 = {1}; bins d2_4 = {[2:4]}; bins d5_16 = {[5:16]}; bins d_hi = {[17:$]};
        }
        cp_b: coverpoint s_b_dly iff (s_delay_src == 2'd0) {
            bins d0 = {0}; bins d1 = {1}; bins d2_4 = {[2:4]}; bins d5_16 = {[5:16]}; bins d_hi = {[17:$]};
        }
        cp_ar: coverpoint s_ar_dly iff (s_delay_src == 2'd1) {
            bins d0 = {0}; bins d1 = {1}; bins d2_4 = {[2:4]}; bins d5_16 = {[5:16]}; bins d_hi = {[17:$]};
        }
        cp_r: coverpoint s_r_dly iff (s_delay_src == 2'd1) {
            bins d0 = {0}; bins d1 = {1}; bins d2_4 = {[2:4]}; bins d5_16 = {[5:16]}; bins d_hi = {[17:$]};
        }
        cp_slv: coverpoint s_slv_dly iff (s_delay_src == 2'd2) {
            bins d0 = {0}; bins d1 = {1}; bins d2_4 = {[2:4]}; bins d5_16 = {[5:16]}; bins d_hi = {[17:$]};
        }
    endgroup

    // 6. Back-to-back transaction pairs x same_target x zero_gap
    covergroup cg_b2b;
        cp_prev: coverpoint s_prev_kind;
        cp_curr: coverpoint s_kind;
        cp_same: coverpoint s_same_tgt;
        cp_gap:  coverpoint s_zero_gap;
        cx_b2b:  cross cp_prev, cp_curr, cp_same, cp_gap;
    endgroup

    // 7. Concurrent read and write in flight x same_slave
    covergroup cg_concurrent;
        cp_conc: coverpoint s_conc_rw {
            bins concurrent = {1'b1};
            ignore_bins idle = {1'b0};
        }
        cp_same: coverpoint s_conc_same_slv;
        cx_conc: cross cp_conc, cp_same;
    endgroup

    // 8. Reset injection phases (EI-C1..C4)
    covergroup cg_reset;
        cp_phase: coverpoint s_rst_phase;
    endgroup

    // 9. PROT encodings 0..7 x kind
    covergroup cg_prot;
        cp_prot: coverpoint s_prot;
        cp_kind: coverpoint s_kind;
        cx_prot: cross cp_prot, cp_kind;
    endgroup

    // 10. Slave error policy mode coverage
    covergroup cg_error_policy;
        cp_slv:  coverpoint s_slv_id { bins slv[] = {0, 1, 2}; }
        cp_kind: coverpoint s_kind;
        cp_mode: coverpoint s_err_mode;
        cx_err:  cross cp_slv, cp_kind, cp_mode;
    endgroup

    function new(string name = "axil_coverage", uvm_component parent = null);
        super.new(name, parent);
        wr_imp  = new("wr_imp",  this);
        rd_imp  = new("rd_imp",  this);
        slv_imp = new("slv_imp", this);
        rst_imp = new("rst_imp", this);

        cg_txn          = new();
        cg_addr         = new();
        cg_strobe       = new();
        cg_order        = new();
        cg_delay        = new();
        cg_b2b          = new();
        cg_concurrent   = new();
        cg_reset        = new();
        cg_prot         = new();
        cg_error_policy = new();
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_env_config)::get(this, "", "env_cfg", env_cfg))
            `uvm_fatal("NOCFG", "axil_env_config not found in axil_coverage")
        m_vif = env_cfg.m_vif;
    endfunction

    // Monitor concurrent in-flight R and W on master bus for cg_concurrent.
    task run_phase(uvm_phase phase);
        bit        wr_act = 0;
        bit        rd_act = 0;
        bit [31:0] wr_a   = 0;
        bit [31:0] rd_a   = 0;
        bit        conc_sampled = 0;

        forever begin
            @(m_vif.wr_mon_cb);
            if (!env_cfg.has_coverage || m_vif.wr_mon_cb.ARESETn !== 1'b1) begin
                wr_act       = 0;
                rd_act       = 0;
                conc_sampled = 0;
                continue;
            end

            if (m_vif.wr_mon_cb.AWVALID && m_vif.wr_mon_cb.AWREADY) begin
                wr_act = 1;
                wr_a   = m_vif.wr_mon_cb.AWADDR;
            end else if (m_vif.wr_mon_cb.WVALID && m_vif.wr_mon_cb.WREADY) begin
                wr_act = 1;
            end
            if (m_vif.wr_mon_cb.BVALID && m_vif.wr_mon_cb.BREADY) begin
                wr_act       = 0;
                conc_sampled = 0;
            end

            if (m_vif.rd_mon_cb.ARVALID && m_vif.rd_mon_cb.ARREADY) begin
                rd_act = 1;
                rd_a   = m_vif.rd_mon_cb.ARADDR;
            end
            if (m_vif.rd_mon_cb.RVALID && m_vif.rd_mon_cb.RREADY) begin
                rd_act       = 0;
                conc_sampled = 0;
            end

            if (wr_act && rd_act && !conc_sampled) begin
                s_conc_rw       = 1'b1;
                s_conc_same_slv = (decode_addr(wr_a) == decode_addr(rd_a));
                cg_concurrent.sample();
                conc_sampled = 1'b1;
            end
        end
    endtask

    function void write_cov_wr(axil_write_xtn t);
        longint unsigned start_cyc;
        if (!env_cfg.has_coverage || t.aborted)
            return;

        s_kind     = AXIL_WRITE;
        s_target   = decode_addr(t.addr);
        s_resp     = t.bresp;
        s_addr     = word_align(t.addr);
        s_wstrb    = t.wstrb;
        s_prot     = t.prot;
        s_order    = t.obs_order;
        s_dly_prof = t.delay_profile;
        s_aw_dly    = t.obs_aw_delay;
        s_w_dly     = t.obs_w_delay;
        s_b_dly     = t.obs_b_delay;
        s_delay_src = 2'd0;

        cg_txn.sample();
        cg_addr.sample();
        cg_strobe.sample();
        cg_order.sample();
        cg_delay.sample();
        cg_prot.sample();

        start_cyc = (t.aw_time < t.w_time) ? t.aw_time : t.w_time;
        if (has_prev) begin
            s_same_tgt = (s_target == s_prev_tgt);
            s_zero_gap = (start_cyc <= prev_end_cyc + 1);
            cg_b2b.sample();
        end
        has_prev     = 1'b1;
        s_prev_kind  = AXIL_WRITE;
        s_prev_tgt   = s_target;
        prev_end_cyc = t.b_time;
    endfunction

    function void write_cov_rd(axil_read_xtn t);
        if (!env_cfg.has_coverage || t.aborted)
            return;

        s_kind    = AXIL_READ;
        s_target  = decode_addr(t.addr);
        s_resp    = t.rresp;
        s_addr    = word_align(t.addr);
        s_prot    = t.prot;
        s_ar_dly    = t.obs_ar_delay;
        s_r_dly     = t.obs_r_delay;
        s_delay_src = 2'd1;

        cg_txn.sample();
        cg_addr.sample();
        cg_delay.sample();
        cg_prot.sample();

        if (has_prev) begin
            s_same_tgt = (s_target == s_prev_tgt);
            s_zero_gap = (t.ar_time <= prev_end_cyc + 1);
            cg_b2b.sample();
        end
        has_prev     = 1'b1;
        s_prev_kind  = AXIL_READ;
        s_prev_tgt   = s_target;
        prev_end_cyc = t.r_time;
    endfunction

    function void write_cov_slv(axil_slave_xtn t);
        if (!env_cfg.has_coverage || t.aborted)
            return;

        s_slv_dly   = t.resp_delay;
        s_delay_src = 2'd2;
        s_slv_id    = t.slave_id;
        s_kind    = t.kind;
        s_err_mode = (t.kind == AXIL_WRITE) ? env_cfg.slv_cfg[t.slave_id].wr_err_policy.mode
                                            : env_cfg.slv_cfg[t.slave_id].rd_err_policy.mode;
        cg_delay.sample();
        cg_error_policy.sample();
    endfunction

    function void write_cov_rst(reset_phase_e ph);
        if (!env_cfg.has_coverage)
            return;
        s_rst_phase = ph;
        cg_reset.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        if (!env_cfg.has_coverage)
            return;
        `uvm_info("COV_RPT", $sformatf(
            "Coverage summary: overall=%.2f%% | txn=%.2f%% addr=%.2f%% strobe=%.2f%% order=%.2f%% delay=%.2f%% b2b=%.2f%% conc=%.2f%% rst=%.2f%% prot=%.2f%% err=%.2f%%",
            $get_coverage(),
            cg_txn.get_inst_coverage(),
            cg_addr.get_inst_coverage(),
            cg_strobe.get_inst_coverage(),
            cg_order.get_inst_coverage(),
            cg_delay.get_inst_coverage(),
            cg_b2b.get_inst_coverage(),
            cg_concurrent.get_inst_coverage(),
            cg_reset.get_inst_coverage(),
            cg_prot.get_inst_coverage(),
            cg_error_policy.get_inst_coverage()), UVM_LOW)
    endfunction

endclass
