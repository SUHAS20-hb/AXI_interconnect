//------------------------------------------------------------------------------
// File:        tb/axil_scoreboard.sv
// Holds:       Self-checking reference model, queue-based transaction matcher,
//              per-slave shadow memory, and reset-unknown byte tracker.
// Why:         Verifies REQ-02..REQ-08, REQ-10..REQ-14, D9..D12, D15, D17.
// Connects to: tb/axil_tb.sv (subscribes to wr, rd, and slave 0..2 monitors).
//------------------------------------------------------------------------------

`uvm_analysis_imp_decl(_wr_m)
`uvm_analysis_imp_decl(_rd_m)
`uvm_analysis_imp_decl(_s0)
`uvm_analysis_imp_decl(_s1)
`uvm_analysis_imp_decl(_s2)

class axil_sb_master_item;
    axil_kind_e kind;
    bit [31:0]  addr;
    bit [2:0]   prot;
    bit [31:0]  wdata;
    bit [3:0]   wstrb;
    bit [31:0]  rdata;
    axil_resp_e resp;
    bit         concurrent_same_word;
endclass

class axil_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(axil_scoreboard)

    uvm_analysis_imp_wr_m #(axil_write_xtn, axil_scoreboard) wr_m_imp;
    uvm_analysis_imp_rd_m #(axil_read_xtn,  axil_scoreboard) rd_m_imp;
    uvm_analysis_imp_s0   #(axil_slave_xtn, axil_scoreboard) s0_imp;
    uvm_analysis_imp_s1   #(axil_slave_xtn, axil_scoreboard) s1_imp;
    uvm_analysis_imp_s2   #(axil_slave_xtn, axil_scoreboard) s2_imp;

    axil_env_config   env_cfg;
    virtual axil_if   m_vif;

    axil_sb_master_item master_q[$];
    axil_slave_xtn      slave_q[NUM_SLAVES][$];
    axil_slave_memory   shadow[NUM_SLAVES];
    // Per-slave, per-word 4-bit unknown byte mask after interrupted writes (5.8).
    bit [3:0]           unknown_bytes[NUM_SLAVES][bit [31:0]];

    // In-flight tracking on master interface for D15 overlap and reset unknown marking
    bit        wr_inflight      = 1'b0;
    bit        wr_addr_valid    = 1'b0;
    bit [31:0] inflight_wr_addr = 32'h0;
    bit        rd_inflight      = 1'b0;
    bit [31:0] inflight_rd_addr = 32'h0;
    bit        rd_had_overlap   = 1'b0;

    int unsigned matched_wr_cnt = 0;
    int unsigned matched_rd_cnt = 0;
    int unsigned decerr_cnt     = 0;

    function new(string name = "axil_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        wr_m_imp = new("wr_m_imp", this);
        rd_m_imp = new("rd_m_imp", this);
        s0_imp   = new("s0_imp",   this);
        s1_imp   = new("s1_imp",   this);
        s2_imp   = new("s2_imp",   this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_env_config)::get(this, "", "env_cfg", env_cfg))
            `uvm_fatal("NOCFG", "axil_env_config not found in axil_scoreboard")
        m_vif = env_cfg.m_vif;

        for (int i = 0; i < NUM_SLAVES; i++) begin
            shadow[i] = axil_slave_memory::type_id::create($sformatf("shadow_%0d", i));
            shadow[i].slave_id = i;
        end
    endfunction

    function void mark_word_unknown(bit [31:0] addr);
        axil_target_e tgt;
        bit [31:0]    waddr;
        tgt = decode_addr(addr);
        if (tgt == TGT_UNMAPPED)
            return;
        waddr = word_align(addr);
        unknown_bytes[int'(tgt)][waddr] = 4'b1111;
    endfunction

    function void on_reset();
        foreach (master_q[i]) begin
            if (master_q[i].kind == AXIL_WRITE)
                mark_word_unknown(master_q[i].addr);
        end
        for (int p = 0; p < NUM_SLAVES; p++) begin
            foreach (slave_q[p][j]) begin
                if (slave_q[p][j].kind == AXIL_WRITE)
                    mark_word_unknown(slave_q[p][j].addr);
            end
            slave_q[p].delete();
        end
        if (wr_inflight && wr_addr_valid)
            mark_word_unknown(inflight_wr_addr);

        master_q.delete();
        wr_inflight    = 1'b0;
        wr_addr_valid  = 1'b0;
        rd_inflight    = 1'b0;
        rd_had_overlap = 1'b0;
    endfunction

    // Watch master bus for concurrent same-word read/write (D15) and reset assertion.
    task run_phase(uvm_phase phase);
        forever begin
            @(m_vif.wr_mon_cb);
            if (m_vif.wr_mon_cb.ARESETn !== 1'b1) begin
                on_reset();
                continue;
            end

            if (m_vif.wr_mon_cb.AWVALID && m_vif.wr_mon_cb.AWREADY) begin
                wr_inflight      = 1'b1;
                wr_addr_valid    = 1'b1;
                inflight_wr_addr = m_vif.wr_mon_cb.AWADDR;
                if (rd_inflight && (word_align(inflight_rd_addr) == word_align(inflight_wr_addr)))
                    rd_had_overlap = 1'b1;
            end else if (m_vif.wr_mon_cb.WVALID && m_vif.wr_mon_cb.WREADY) begin
                wr_inflight = 1'b1;
            end
            if (m_vif.wr_mon_cb.BVALID && m_vif.wr_mon_cb.BREADY) begin
                wr_inflight   = 1'b0;
                wr_addr_valid = 1'b0;
            end

            if (m_vif.rd_mon_cb.ARVALID && m_vif.rd_mon_cb.ARREADY) begin
                rd_inflight      = 1'b1;
                inflight_rd_addr = m_vif.rd_mon_cb.ARADDR;
                rd_had_overlap   = (wr_inflight && wr_addr_valid &&
                                    (word_align(inflight_rd_addr) == word_align(inflight_wr_addr)));
            end
            if (m_vif.rd_mon_cb.RVALID && m_vif.rd_mon_cb.RREADY) begin
                rd_inflight = 1'b0;
            end
        end
    endtask

    function void write_wr_m(axil_write_xtn t);
        axil_sb_master_item m;
        if (t.aborted) begin
            if (t.aw_seen)
                mark_word_unknown(t.addr);
            return;
        end
        m                       = new();
        m.kind                  = AXIL_WRITE;
        m.addr                  = t.addr;
        m.prot                  = t.prot;
        m.wdata                 = t.wdata;
        m.wstrb                 = t.wstrb;
        m.resp                  = t.bresp;
        m.concurrent_same_word  = 1'b0;
        master_q.push_back(m);
        try_match();
    endfunction

    function void write_rd_m(axil_read_xtn t);
        axil_sb_master_item m;
        if (t.aborted)
            return;
        m                      = new();
        m.kind                 = AXIL_READ;
        m.addr                 = t.addr;
        m.prot                 = t.prot;
        m.rdata                = t.rdata;
        m.resp                 = t.rresp;
        m.concurrent_same_word = rd_had_overlap;
        master_q.push_back(m);
        try_match();
    endfunction

    function void handle_slave_xtn(int port, axil_slave_xtn s);
        axil_slave_xtn cp;
        if (s.aborted) begin
            if (s.kind == AXIL_WRITE && s.aw_seen)
                mark_word_unknown(s.addr);
            return;
        end
        cp = new();
        cp.do_copy(s);
        slave_q[port].push_back(cp);
        try_match();
    endfunction

    function void write_s0(axil_slave_xtn t); handle_slave_xtn(0, t); endfunction
    function void write_s1(axil_slave_xtn t); handle_slave_xtn(1, t); endfunction
    function void write_s2(axil_slave_xtn t); handle_slave_xtn(2, t); endfunction

    function bit same_payload(axil_sb_master_item m, axil_slave_xtn s);
        if (m.kind != s.kind || m.addr != s.addr || m.prot != s.prot)
            return 1'b0;
        if (m.kind == AXIL_WRITE)
            return (m.wdata == s.wdata && m.wstrb == s.wstrb);
        return 1'b1;
    endfunction

    function void check_shadow_read(int port, axil_sb_master_item m);
        bit [31:0] waddr;
        bit [31:0] exp_data;
        bit [3:0]  unk_mask;

        if (m.concurrent_same_word)
            return; // D15: concurrent same-word R/W ordering is undefined

        waddr    = word_align(m.addr);
        exp_data = shadow[port].read(waddr);
        unk_mask = unknown_bytes[port].exists(waddr) ? unknown_bytes[port][waddr] : 4'b0000;

        for (int b = 0; b < 4; b++) begin
            if (!unk_mask[b] && (m.rdata[b*8 +: 8] !== exp_data[b*8 +: 8])) begin
                `uvm_error("SB_SHADOW", $sformatf(
                    "Slave %0d read byte[%0d] mismatch at 0x%08h: got=0x%08h exp=0x%08h",
                    port, b, m.addr, m.rdata, exp_data))
                break;
            end
        end
    endfunction

    // Queue-based matcher handles arbitrary master/slave monitor arrival order (Section 5.8).
    function void try_match();
        int idx = 0;
        while (idx < master_q.size()) begin
            axil_sb_master_item m = master_q[idx];
            axil_target_e exp_tgt = decode_addr(m.addr);

            if (exp_tgt == TGT_UNMAPPED) begin
                if (m.resp != RESP_DECERR) begin
                    `uvm_error("SB_DECERR", $sformatf(
                        "Unmapped %s at 0x%08h returned %s instead of DECERR (REQ-06/07)",
                        m.kind.name(), m.addr, m.resp.name()))
                end
                // Check no slave port received this unmapped access (REQ-02, REQ-13).
                for (int p = 0; p < NUM_SLAVES; p++) begin
                    foreach (slave_q[p][j]) begin
                        if (slave_q[p][j].kind == m.kind && slave_q[p][j].addr == m.addr) begin
                            `uvm_error("SB_UNMAPPED_LEAK", $sformatf(
                                "Unmapped %s at 0x%08h leaked to slave %0d (REQ-13)",
                                m.kind.name(), m.addr, p))
                            slave_q[p].delete(j);
                            break;
                        end
                    end
                end
                decerr_cnt++;
                master_q.delete(idx);
                continue;
            end

            // Mapped target (0..2)
            begin
                int exp_port = int'(exp_tgt);
                int match_j = -1;
                int kind_j  = -1;

                foreach (slave_q[exp_port][j]) begin
                    if (same_payload(m, slave_q[exp_port][j])) begin
                        match_j = j;
                        break;
                    end
                    if (kind_j == -1 && slave_q[exp_port][j].kind == m.kind)
                        kind_j = j;
                end

                if (match_j != -1) begin
                    axil_slave_xtn s = slave_q[exp_port][match_j];
                    if (m.resp != s.resp) begin
                        `uvm_error("SB_RESP", $sformatf(
                            "%s resp mismatch on S%0d addr=0x%08h: master=%s slave=%s (REQ-05)",
                            m.kind.name(), exp_port, m.addr, m.resp.name(), s.resp.name()))
                    end
                    if (m.kind == AXIL_WRITE) begin
                        if (s.resp == RESP_OKAY) begin
                            bit [31:0] waddr = word_align(m.addr);
                            shadow[exp_port].write(waddr, m.wdata, m.wstrb);
                            if (unknown_bytes[exp_port].exists(waddr))
                                unknown_bytes[exp_port][waddr] &= ~m.wstrb;
                        end
                        matched_wr_cnt++;
                    end else begin
                        if (s.resp == RESP_OKAY) begin
                            if (m.rdata !== s.rdata) begin
                                `uvm_error("SB_RDATA", $sformatf(
                                    "Read data mismatch on S%0d addr=0x%08h: master=0x%08h slave=0x%08h (REQ-04)",
                                    exp_port, m.addr, m.rdata, s.rdata))
                            end
                            check_shadow_read(exp_port, m);
                        end
                        matched_rd_cnt++;
                    end
                    slave_q[exp_port].delete(match_j);
                    master_q.delete(idx);
                    continue;
                end

                // Check if DUT misrouted to another slave port (REQ-02).
                begin
                    bit found_wrong = 1'b0;
                    for (int p = 0; p < NUM_SLAVES; p++) begin
                        if (p == exp_port) continue;
                        foreach (slave_q[p][j]) begin
                            if (same_payload(m, slave_q[p][j])) begin
                                `uvm_error("SB_MISROUTE", $sformatf(
                                    "%s addr=0x%08h routed to S%0d instead of S%0d (REQ-02)",
                                    m.kind.name(), m.addr, p, exp_port))
                                slave_q[p].delete(j);
                                master_q.delete(idx);
                                found_wrong = 1'b1;
                                break;
                            end
                        end
                        if (found_wrong) break;
                    end
                    if (found_wrong)
                        continue;
                end

                // If same-kind item sits on expected slave port with corrupted fields (REQ-03/04).
                if (kind_j != -1) begin
                    axil_slave_xtn s = slave_q[exp_port][kind_j];
                    `uvm_error("SB_INTEGRITY", $sformatf(
                        "Field corruption on S%0d %s: master(addr=0x%08h prot=%0d wdata=0x%08h wstrb=%b) vs slave(addr=0x%08h prot=%0d wdata=0x%08h wstrb=%b)",
                        exp_port, m.kind.name(), m.addr, m.prot, m.wdata, m.wstrb,
                        s.addr, s.prot, s.wdata, s.wstrb))
                    slave_q[exp_port].delete(kind_j);
                    master_q.delete(idx);
                    continue;
                end

                // If DUT erroneously returned DECERR for a mapped address (e.g. BUG-01).
                if (m.resp == RESP_DECERR) begin
                    `uvm_error("SB_DECODE", $sformatf(
                        "Mapped %s at 0x%08h (expected S%0d) returned DECERR",
                        m.kind.name(), m.addr, exp_port))
                    master_q.delete(idx);
                    continue;
                end

                // Otherwise wait for matching slave transaction to arrive.
                idx++;
            end
        end
    endfunction

    function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if (env_cfg.expect_watchdog_hang)
            return;

        if (master_q.size() != 0) begin
            `uvm_error("SB_EOT", $sformatf("%0d unmatched master transactions at end of test (REQ-12)",
                                          master_q.size()))
        end
        for (int p = 0; p < NUM_SLAVES; p++) begin
            if (slave_q[p].size() != 0) begin
                `uvm_error("SB_EOT", $sformatf("%0d spurious slave[%0d] transactions at end of test (REQ-13)",
                                              slave_q[p].size(), p))
            end
        end
        `uvm_info("SB_STATS", $sformatf(
            "Scoreboard retired: writes=%0d reads=%0d decerr=%0d",
            matched_wr_cnt, matched_rd_cnt, decerr_cnt), UVM_LOW)
    endfunction

endclass
