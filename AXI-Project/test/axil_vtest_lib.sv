//------------------------------------------------------------------------------
// File:        test/axil_vtest_lib.sv
// Holds:       UVM test library: hello_uvm_test, axil_base_test, and all 21
//              verification tests from Section 9.
// Why:         Maps each test plan entry to concrete UVM config + virtual seqs.
// Connects to: test/axil_test_pkg.sv, tb/axil_tb.sv, tb/axil_virtual_seqs.sv.
//------------------------------------------------------------------------------

// M0 exit-criteria sanity test (D16)
class hello_uvm_test extends uvm_test;
    `uvm_component_utils(hello_uvm_test)
    function new(string name = "hello_uvm_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction
    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        g_rst_req = 1'b0;
        #50ns;
        `uvm_info("HELLO_UVM", "UVM 1.2 environment elaborated and ran cleanly.", UVM_LOW)
        phase.drop_objection(this);
    endtask
endclass

// Common base test configuring agents, interfaces, and helper runner
class axil_base_test extends uvm_test;
    `uvm_component_utils(axil_base_test)

    axil_env_config env_cfg;
    axil_tb         env;

    function new(string name = "axil_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void configure_env();
        env_cfg.has_scoreboard       = 1'b1;
        env_cfg.has_coverage         = 1'b1;
        env_cfg.has_watchdog         = 1'b1;
        env_cfg.watchdog_cycles      = 200;
        env_cfg.expect_watchdog_hang = 1'b0;
        sva_reset_tracker();
        sva_set_liveness(1'b1, 64);
    endfunction

    function void build_phase(uvm_phase phase);
        virtual axil_if m_vif;
        virtual axil_if s_vif[NUM_SLAVES];
        super.build_phase(phase);

        env_cfg            = axil_env_config::type_id::create("env_cfg");
        env_cfg.wagent_cfg = axil_wagent_config::type_id::create("wagent_cfg");
        env_cfg.ragent_cfg = axil_ragent_config::type_id::create("ragent_cfg");

        if (!uvm_config_db#(virtual axil_if)::get(this, "", "m_vif", m_vif))
            `uvm_fatal("NOVIF", "m_vif not found in axil_base_test")
        if (!uvm_config_db#(virtual axil_if)::get(this, "", "s0_vif", s_vif[0]))
            `uvm_fatal("NOVIF", "s0_vif not found")
        if (!uvm_config_db#(virtual axil_if)::get(this, "", "s1_vif", s_vif[1]))
            `uvm_fatal("NOVIF", "s1_vif not found")
        if (!uvm_config_db#(virtual axil_if)::get(this, "", "s2_vif", s_vif[2]))
            `uvm_fatal("NOVIF", "s2_vif not found")

        env_cfg.m_vif          = m_vif;
        env_cfg.wagent_cfg.vif = m_vif;
        env_cfg.ragent_cfg.vif = m_vif;

        for (int i = 0; i < NUM_SLAVES; i++) begin
            env_cfg.slv_cfg[i] = axil_slave_config::type_id::create($sformatf("slv_cfg_%0d", i));
            env_cfg.slv_cfg[i].set_slave_id(i);
            env_cfg.slv_cfg[i].vif = s_vif[i];
        end

        configure_env();

        uvm_config_db#(axil_env_config)::set(this, "env", "env_cfg", env_cfg);
        env = axil_tb::type_id::create("env", this);
    endfunction

    task automatic run_vseq(axil_vseq_base vseq, int unsigned drain_cycles = 10);
        env.reset_ctrl.apply_reset(5);
        vseq.start(env.v_sqr);
        repeat (drain_cycles) @(posedge env_cfg.m_vif.ACLK);
    endtask

endclass

// 1. smoke_test
class smoke_test extends axil_base_test;
    `uvm_component_utils(smoke_test)
    function new(string name = "smoke_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_smoke_vseq vseq = axil_smoke_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 2. addr_sweep_test
class addr_sweep_test extends axil_base_test;
    `uvm_component_utils(addr_sweep_test)
    function new(string name = "addr_sweep_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_addr_sweep_vseq vseq = axil_addr_sweep_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 3. rand_traffic_test
class rand_traffic_test extends axil_base_test;
    `uvm_component_utils(rand_traffic_test)
    function new(string name = "rand_traffic_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_rand_traffic_vseq vseq = axil_rand_traffic_vseq::type_id::create("vseq");
        vseq.num_txns      = 120;
        vseq.addr_class    = MIXED;
        vseq.delay_profile = DLY_LIGHT;
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 4. strobe_test (EI-C5)
class strobe_test extends axil_base_test;
    `uvm_component_utils(strobe_test)
    function new(string name = "strobe_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_strobe_vseq vseq = axil_strobe_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 5. order_test (EI-B3)
class order_test extends axil_base_test;
    `uvm_component_utils(order_test)
    function new(string name = "order_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_order_vseq vseq = axil_order_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 6. backpressure_test (EI-B1, EI-B2)
class backpressure_test extends axil_base_test;
    `uvm_component_utils(backpressure_test)
    function new(string name = "backpressure_test", uvm_component parent = null); super.new(name, parent); endfunction
    virtual function void configure_env();
        super.configure_env();
        sva_set_liveness(1'b1, 150);
    endfunction
    task run_phase(uvm_phase phase);
        axil_rand_traffic_vseq vseq = axil_rand_traffic_vseq::type_id::create("vseq");
        vseq.num_txns      = 100;
        vseq.addr_class    = MIXED;
        vseq.delay_profile = DLY_HEAVY;
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 7. corner_delay_test (EI-B7)
class corner_delay_test extends axil_base_test;
    `uvm_component_utils(corner_delay_test)
    function new(string name = "corner_delay_test", uvm_component parent = null); super.new(name, parent); endfunction
    virtual function void configure_env();
        super.configure_env();
        sva_set_liveness(1'b1, 150);
    endfunction
    task run_phase(uvm_phase phase);
        axil_rand_traffic_vseq vseq = axil_rand_traffic_vseq::type_id::create("vseq");
        vseq.num_txns      = 80;
        vseq.addr_class    = MIXED;
        vseq.delay_profile = DLY_CORNER;
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 8. b2b_test (EI-B4)
class b2b_test extends axil_base_test;
    `uvm_component_utils(b2b_test)
    function new(string name = "b2b_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_b2b_vseq vseq = axil_b2b_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 9. concurrent_test (EI-B5)
class concurrent_test extends axil_base_test;
    `uvm_component_utils(concurrent_test)
    function new(string name = "concurrent_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_concurrent_vseq vseq = axil_concurrent_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 10. slverr_wr_test (EI-A1)
class slverr_wr_test extends axil_base_test;
    `uvm_component_utils(slverr_wr_test)
    function new(string name = "slverr_wr_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_slverr_vseq vseq = axil_slverr_vseq::type_id::create("vseq");
        vseq.test_writes = 1'b1;
        vseq.test_reads  = 1'b0;
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 11. slverr_rd_test (EI-A2)
class slverr_rd_test extends axil_base_test;
    `uvm_component_utils(slverr_rd_test)
    function new(string name = "slverr_rd_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_slverr_vseq vseq = axil_slverr_vseq::type_id::create("vseq");
        vseq.test_writes = 1'b0;
        vseq.test_reads  = 1'b1;
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 12. mixed_resp_test (EI-A6)
class mixed_resp_test extends axil_base_test;
    `uvm_component_utils(mixed_resp_test)
    function new(string name = "mixed_resp_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_rand_traffic_vseq vseq = axil_rand_traffic_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        env.reset_ctrl.apply_reset(5);
        env_cfg.slv_cfg[0].wr_err_policy.set_none();
        env_cfg.slv_cfg[0].rd_err_policy.set_none();
        env_cfg.slv_cfg[1].wr_err_policy.set_always();
        env_cfg.slv_cfg[1].rd_err_policy.set_always();
        env_cfg.slv_cfg[2].wr_err_policy.set_every_nth(2);
        env_cfg.slv_cfg[2].rd_err_policy.set_every_nth(2);

        vseq.num_txns      = 90;
        vseq.addr_class    = MIXED;
        vseq.delay_profile = DLY_LIGHT;
        vseq.start(env.v_sqr);
        repeat (10) @(posedge env_cfg.m_vif.ACLK);
        phase.drop_objection(this);
    endtask
endclass

// 13. decerr_test (EI-A3, EI-A4)
class decerr_test extends axil_base_test;
    `uvm_component_utils(decerr_test)
    function new(string name = "decerr_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_rand_traffic_vseq vseq = axil_rand_traffic_vseq::type_id::create("vseq");
        vseq.num_txns      = 60;
        vseq.addr_class    = UNMAPPED;
        vseq.delay_profile = DLY_LIGHT;
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 14. boundary_test (EI-A5)
class boundary_test extends axil_base_test;
    `uvm_component_utils(boundary_test)
    function new(string name = "boundary_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_rand_traffic_vseq vseq = axil_rand_traffic_vseq::type_id::create("vseq");
        vseq.num_txns      = 80;
        vseq.addr_class    = BOUNDARY;
        vseq.delay_profile = DLY_LIGHT;
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 15. reset_midflight_test (EI-C1..C4)
class reset_midflight_test extends axil_base_test;
    `uvm_component_utils(reset_midflight_test)
    function new(string name = "reset_midflight_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_reset_midflight_vseq vseq = axil_reset_midflight_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 16. unaligned_test (EI-C6, D12)
class unaligned_test extends axil_base_test;
    `uvm_component_utils(unaligned_test)
    function new(string name = "unaligned_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_wr_single_seq ws;
        axil_rd_single_seq rs;
        bit [31:0] addrs[4] = '{32'h0000_0001, 32'h0000_1002, 32'h0000_4003, 32'h0000_2001};
        phase.raise_objection(this);
        env.reset_ctrl.apply_reset(5);
        foreach (addrs[i]) begin
            ws = axil_wr_single_seq::type_id::create($sformatf("uws_%0d", i));
            ws.addr = addrs[i]; ws.wdata = 32'h1357_2468 + i;
            ws.wstrb = 4'b1111; ws.allow_unaligned = 1'b1; ws.delay_profile = DLY_LIGHT;
            ws.start(env.v_sqr.wr_sqr);

            rs = axil_rd_single_seq::type_id::create($sformatf("urs_%0d", i));
            rs.addr = addrs[i]; rs.allow_unaligned = 1'b1; rs.delay_profile = DLY_LIGHT;
            rs.start(env.v_sqr.rd_sqr);
        end
        repeat (10) @(posedge env_cfg.m_vif.ACLK);
        phase.drop_objection(this);
    endtask
endclass

// 17. prot_test (EI-C8)
class prot_test extends axil_base_test;
    `uvm_component_utils(prot_test)
    function new(string name = "prot_test", uvm_component parent = null); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
        axil_prot_vseq vseq = axil_prot_vseq::type_id::create("vseq");
        phase.raise_objection(this);
        run_vseq(vseq);
        phase.drop_objection(this);
    endtask
endclass

// 18. slow_slave_test (EI-B6)
class slow_slave_test extends axil_base_test;
    `uvm_component_utils(slow_slave_test)
    function new(string name = "slow_slave_test", uvm_component parent = null); super.new(name, parent); endfunction
    virtual function void configure_env();
        super.configure_env();
        env_cfg.watchdog_cycles = 300;
        sva_set_liveness(1'b1, 128);
        for (int i = 0; i < NUM_SLAVES; i++) begin
            env_cfg.slv_cfg[i].resp_delay_min = 25;
            env_cfg.slv_cfg[i].resp_delay_max = 40;
        end
    endfunction
    task run_phase(uvm_phase phase);
        axil_rand_traffic_vseq vseq = axil_rand_traffic_vseq::type_id::create("vseq");
        vseq.num_txns      = 30;
        vseq.addr_class    = MAPPED_ANY;
        vseq.delay_profile = DLY_NONE;
        phase.raise_objection(this);
        env.reset_ctrl.apply_reset(5);
        // Preserve slow response latencies instead of overwriting via profile helper
        for (int i = 0; i < NUM_SLAVES; i++) begin
            env_cfg.slv_cfg[i].resp_delay_min = 25;
            env_cfg.slv_cfg[i].resp_delay_max = 40;
        end
        begin
            axil_wr_rand_seq ws = axil_wr_rand_seq::type_id::create("ws");
            axil_rd_rand_seq rs = axil_rd_rand_seq::type_id::create("rs");
            ws.num_txns = 15; ws.addr_class = MAPPED_ANY; ws.delay_profile = DLY_NONE;
            rs.num_txns = 15; rs.addr_class = MAPPED_ANY; rs.delay_profile = DLY_NONE;
            ws.start(env.v_sqr.wr_sqr);
            rs.start(env.v_sqr.rd_sqr);
        end
        repeat (10) @(posedge env_cfg.m_vif.ACLK);
        phase.drop_objection(this);
    endtask
endclass

// 19. stuck_slave_test (EI-C7: expects watchdog detection in Config A)
class stuck_slave_test extends axil_base_test;
    `uvm_component_utils(stuck_slave_test)
    function new(string name = "stuck_slave_test", uvm_component parent = null); super.new(name, parent); endfunction
    virtual function void configure_env();
        super.configure_env();
        env_cfg.watchdog_cycles      = 40;
        env_cfg.expect_watchdog_hang = 1'b1;
        env_cfg.has_coverage         = 1'b0;
        sva_set_liveness(1'b0, 64); // Disable liveness SVA so watchdog cleanly captures hang
    endfunction
    task run_phase(uvm_phase phase);
        axil_wr_single_seq ws = axil_wr_single_seq::type_id::create("stuck_ws");
        phase.raise_objection(this);
        env.reset_ctrl.apply_reset(5);
        env_cfg.slv_cfg[0].stuck_mode    = 1'b1;
        env_cfg.slv_cfg[0].stuck_after_n = 0;

        ws.addr = 32'h0000_0000; ws.wdata = 32'h1234_5678; ws.delay_profile = DLY_NONE;
        fork
            ws.start(env.v_sqr.wr_sqr);
            begin
                wait (env.watchdog.timed_out === 1'b1);
                // Clear stuck mode and reset so driver aborts ws cleanly via item_done().
                env_cfg.slv_cfg[0].stuck_mode = 1'b0;
                env.reset_ctrl.apply_reset(5);
            end
        join

        if (!env.watchdog.timed_out)
            `uvm_error("STUCK_TEST", "Watchdog failed to detect stuck slave (EI-C7)")
        phase.drop_objection(this);
    endtask
endclass

// 20. violation_selftest (Category D expected-failure validation)
class violation_selftest extends axil_base_test;
    `uvm_component_utils(violation_selftest)
    function new(string name = "violation_selftest", uvm_component parent = null); super.new(name, parent); endfunction
    virtual function void configure_env();
        super.configure_env();
        // Disable scoreboard & coverage since Category D drives illegal AXI traffic
        env_cfg.has_scoreboard = 1'b0;
        env_cfg.has_coverage   = 1'b0;
        env_cfg.has_watchdog   = 1'b0;
    endfunction
    task run_phase(uvm_phase phase);
        axil_violation_vseq vseq = axil_violation_vseq::type_id::create("vseq");
        string expected_ids[8] = '{"A02", "A03", "A04", "A06", "A08", "A09", "A10", "A12"};
        phase.raise_objection(this);
        run_vseq(vseq);

        foreach (expected_ids[i]) begin
            string id = expected_ids[i];
            if (!g_sva_fail_cnt.exists(id) || g_sva_fail_cnt[id] == 0)
                `uvm_error("CAT_D", $sformatf("Expected assertion %s did NOT fire", id))
        end
        if (g_sva_unexpected_cnt != 0)
            `uvm_error("CAT_D", $sformatf("%0d unexpected assertion failures occurred",
                                          g_sva_unexpected_cnt))
        phase.drop_objection(this);
    endtask
endclass

// 21. full_random_test (multi-seed regression closure test)
class full_random_test extends axil_base_test;
    `uvm_component_utils(full_random_test)
    function new(string name = "full_random_test", uvm_component parent = null); super.new(name, parent); endfunction
    virtual function void configure_env();
        super.configure_env();
        sva_set_liveness(1'b1, 150);
    endfunction
    task run_phase(uvm_phase phase);
        axil_smoke_vseq          s_vseq = axil_smoke_vseq::type_id::create("s_vseq");
        axil_addr_sweep_vseq     a_vseq = axil_addr_sweep_vseq::type_id::create("a_vseq");
        axil_strobe_vseq         st_vseq = axil_strobe_vseq::type_id::create("st_vseq");
        axil_order_vseq          o_vseq = axil_order_vseq::type_id::create("o_vseq");
        axil_b2b_vseq            b_vseq = axil_b2b_vseq::type_id::create("b_vseq");
        axil_concurrent_vseq     c_vseq = axil_concurrent_vseq::type_id::create("c_vseq");
        axil_slverr_vseq         e_vseq = axil_slverr_vseq::type_id::create("e_vseq");
        axil_prot_vseq           p_vseq = axil_prot_vseq::type_id::create("p_vseq");
        axil_reset_midflight_vseq r_vseq = axil_reset_midflight_vseq::type_id::create("r_vseq");
        axil_rand_traffic_vseq   rnd_vseq = axil_rand_traffic_vseq::type_id::create("rnd_vseq");

        phase.raise_objection(this);
        env.reset_ctrl.apply_reset(5);

        s_vseq.start(env.v_sqr);
        a_vseq.start(env.v_sqr);
        st_vseq.start(env.v_sqr);
        o_vseq.start(env.v_sqr);
        b_vseq.start(env.v_sqr);
        c_vseq.start(env.v_sqr);
        e_vseq.start(env.v_sqr);
        p_vseq.start(env.v_sqr);
        r_vseq.start(env.v_sqr);

        // Constrained-random burst with corner delays and random error probability
        env_cfg.slv_cfg[0].wr_err_policy.set_probability(15);
        env_cfg.slv_cfg[1].rd_err_policy.set_probability(15);
        rnd_vseq.num_txns      = 120;
        rnd_vseq.addr_class    = MIXED;
        rnd_vseq.delay_profile = DLY_CORNER;
        rnd_vseq.start(env.v_sqr);

        repeat (10) @(posedge env_cfg.m_vif.ACLK);
        phase.drop_objection(this);
    endtask
endclass
