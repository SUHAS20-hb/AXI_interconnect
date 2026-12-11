//------------------------------------------------------------------------------
// File:        tb/axil_virtual_seqs.sv
// Holds:       Coordinated virtual sequences for all test scenarios (Section 9)
//              and Category A..D error injections (Section 6).
// Why:         Coordinates master traffic, slave policies, concurrency, and
//              mid-flight resets from one place (Section 5.10).
// Connects to: tb/axil_virtual_sequencer.sv, test/axil_vtest_lib.sv.
//------------------------------------------------------------------------------

class axil_vseq_base extends uvm_sequence #(uvm_sequence_item);
    `uvm_object_utils(axil_vseq_base)
    `uvm_declare_p_sequencer(axil_virtual_sequencer)

    function new(string name = "axil_vseq_base");
        super.new(name);
    endfunction

    task automatic do_wr(bit [31:0] addr, bit [31:0] data, bit [3:0] strb = 4'b1111,
                         bit [2:0] prot = 3'b000, aw_w_order_e ord = SIMULTANEOUS,
                         delay_profile_e prof = DLY_NONE, bit unaligned = 1'b0);
        axil_wr_single_seq seq = axil_wr_single_seq::type_id::create("wr_s");
        seq.addr            = addr;
        seq.wdata           = data;
        seq.wstrb           = strb;
        seq.prot            = prot;
        seq.order           = ord;
        seq.delay_profile   = prof;
        seq.allow_unaligned = unaligned;
        seq.start(p_sequencer.wr_sqr);
    endtask

    task automatic do_rd(bit [31:0] addr, bit [2:0] prot = 3'b000,
                         delay_profile_e prof = DLY_NONE, bit unaligned = 1'b0);
        axil_rd_single_seq seq = axil_rd_single_seq::type_id::create("rd_s");
        seq.addr            = addr;
        seq.prot            = prot;
        seq.delay_profile   = prof;
        seq.allow_unaligned = unaligned;
        seq.start(p_sequencer.rd_sqr);
    endtask

    task automatic set_slv_policy(int slv_id, bit wr, bit rd, err_mode_e mode,
                                  int unsigned prob = 50, int unsigned nth = 2);
        axil_slave_policy_seq seq = axil_slave_policy_seq::type_id::create("slv_pol");
        seq.set_write = wr;
        seq.set_read  = rd;
        seq.err_mode  = mode;
        seq.prob_pct  = prob;
        seq.every_n   = nth;
        seq.start(p_sequencer.slv_sqr[slv_id]);
    endtask

    task automatic set_slv_addr_policy(int slv_id, bit wr, bit rd, bit [31:0] addrs[]);
        axil_slave_policy_seq seq = axil_slave_policy_seq::type_id::create("slv_addr_pol");
        seq.set_write = wr;
        seq.set_read  = rd;
        seq.err_mode  = ERR_ADDRESS_LIST;
        seq.addr_list = addrs;
        seq.start(p_sequencer.slv_sqr[slv_id]);
    endtask

    task automatic set_all_delay_profiles(delay_profile_e prof);
        p_sequencer.env_cfg.wagent_cfg.delay_profile = prof;
        p_sequencer.env_cfg.ragent_cfg.delay_profile = prof;
        for (int i = 0; i < NUM_SLAVES; i++)
            p_sequencer.env_cfg.slv_cfg[i].set_delay_profile(prof);
    endtask

endclass

// 1. Smoke: 1 write + 1 read to each slave
class axil_smoke_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_smoke_vseq)
    function new(string name = "axil_smoke_vseq"); super.new(name); endfunction

    task body();
        set_all_delay_profiles(DLY_NONE);
        do_wr(32'h0000_0000, 32'h1122_3344);
        do_rd(32'h0000_0000);
        do_wr(32'h0000_1000, 32'h5566_7788);
        do_rd(32'h0000_1000);
        do_wr(32'h0000_4000, 32'h99AA_BBCC);
        do_rd(32'h0000_4000);
    endtask
endclass

// 2. Address sweep: first, mid, last word of S0, S1, Hole, S2, High unmapped
class axil_addr_sweep_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_addr_sweep_vseq)
    function new(string name = "axil_addr_sweep_vseq"); super.new(name); endfunction

    task body();
        bit [31:0] addrs[15] = '{
            32'h0000_0000, 32'h0000_0500, 32'h0000_0FFC, // S0
            32'h0000_1000, 32'h0000_1700, 32'h0000_1FFC, // S1
            32'h0000_2000, 32'h0000_2800, 32'h0000_3FFC, // Hole
            32'h0000_4000, 32'h0000_6000, 32'h0000_7FFC, // S2
            32'h0000_8000, 32'h1234_5678, 32'hFFFF_FFFC  // High unmapped
        };
        set_all_delay_profiles(DLY_LIGHT);
        foreach (addrs[i]) begin
            do_wr(addrs[i], 32'hA500_0000 + i, 4'b1111, 3'b000, SIMULTANEOUS, DLY_LIGHT);
            do_rd(addrs[i], 3'b000, DLY_LIGHT);
        end
    endtask
endclass

// 3. Constrained random traffic across configurable address class & delay profile
class axil_rand_traffic_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_rand_traffic_vseq)
    int unsigned    num_txns      = 80;
    addr_class_e    addr_class    = MIXED;
    delay_profile_e delay_profile = DLY_LIGHT;
    bit             fix_order_en  = 1'b0;
    aw_w_order_e    fixed_order   = SIMULTANEOUS;

    function new(string name = "axil_rand_traffic_vseq"); super.new(name); endfunction

    task body();
        axil_wr_rand_seq wr_seq = axil_wr_rand_seq::type_id::create("wr_seq");
        axil_rd_rand_seq rd_seq = axil_rd_rand_seq::type_id::create("rd_seq");

        set_all_delay_profiles(delay_profile);
        wr_seq.num_txns      = num_txns / 2;
        wr_seq.addr_class    = addr_class;
        wr_seq.delay_profile = delay_profile;
        wr_seq.fix_order_en  = fix_order_en;
        wr_seq.fixed_order   = fixed_order;

        rd_seq.num_txns      = num_txns / 2;
        rd_seq.addr_class    = addr_class;
        rd_seq.delay_profile = delay_profile;

        // Interleave writes and reads cleanly without same-word race
        wr_seq.start(p_sequencer.wr_sqr);
        rd_seq.start(p_sequencer.rd_sqr);
    endtask
endclass

// 4. Strobe sweep across S0, S1, S2 with readback verification (EI-C5)
class axil_strobe_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_strobe_vseq)
    function new(string name = "axil_strobe_vseq"); super.new(name); endfunction

    task body();
        bit [31:0] bases[3] = '{32'h0000_0100, 32'h0000_1100, 32'h0000_4100};
        set_all_delay_profiles(DLY_LIGHT);
        foreach (bases[s]) begin
            axil_wr_strobe_sweep_seq sw = axil_wr_strobe_sweep_seq::type_id::create("sw");
            sw.base_addr = bases[s];
            sw.start(p_sequencer.wr_sqr);
            for (int i = 0; i < 16; i++)
                do_rd(bases[s] + (i * 4), 3'b000, DLY_LIGHT);
        end
    endtask
endclass

// 5. AW/W ordering sweep (EI-B3)
class axil_order_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_order_vseq)
    function new(string name = "axil_order_vseq"); super.new(name); endfunction

    task body();
        aw_w_order_e orders[3] = '{AW_FIRST, W_FIRST, SIMULTANEOUS};
        delay_profile_e profs[3] = '{DLY_NONE, DLY_LIGHT, DLY_HEAVY};
        foreach (profs[p]) begin
            set_all_delay_profiles(profs[p]);
            foreach (orders[o]) begin
                for (int k = 0; k < 6; k++) begin
                    bit [31:0] a = (k % 3 == 0) ? 32'h0000_0040 + k*4 :
                                   (k % 3 == 1) ? 32'h0000_1040 + k*4 : 32'h0000_4040 + k*4;
                    do_wr(a, 32'hCAFE_0000 + p*16 + o*4 + k, 4'b1111, 3'b000, orders[o], profs[p]);
                    do_rd(a, 3'b000, profs[p]);
                end
            end
        end
    endtask
endclass

// 6. Zero-gap back-to-back sequence covering W->W, W->R, R->R, R->W same/diff slave (EI-B4)
class axil_b2b_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_b2b_vseq)
    function new(string name = "axil_b2b_vseq"); super.new(name); endfunction

    task body();
        set_all_delay_profiles(DLY_NONE);
        // W->W same slave, then different slave
        do_wr(32'h0000_0010, 32'h1111_0001);
        do_wr(32'h0000_0014, 32'h1111_0002);
        do_wr(32'h0000_1010, 32'h2222_0001);
        // W->R same slave (same address!) and different slave
        do_rd(32'h0000_1010);
        do_wr(32'h0000_4010, 32'h3333_0001);
        do_rd(32'h0000_0010);
        // R->R same slave and different slave (also catches BUG-07!)
        do_rd(32'h0000_0014);
        do_rd(32'h0000_1010);
        do_rd(32'h0000_4010);
        // R->W same slave and different slave
        do_wr(32'h0000_4014, 32'h3333_0002);
        do_rd(32'h0000_4014);
        do_wr(32'h0000_0018, 32'h1111_0003);
    endtask
endclass

// 7. Concurrent read & write sequence avoiding same-word collision (D15, EI-B5)
class axil_concurrent_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_concurrent_vseq)
    int unsigned num_pairs = 40;
    function new(string name = "axil_concurrent_vseq"); super.new(name); endfunction

    task body();
        set_all_delay_profiles(DLY_LIGHT);
        fork
            begin
                // Writes use even word indices (bit[2] == 0) across S0, S1, S2, unmapped
                for (int unsigned i = 0; i < num_pairs; i++) begin
                    bit [31:0] wa;
                    case (i % 4)
                        0: wa = 32'h0000_0200 + ((i & 32'hF) << 3);
                        1: wa = 32'h0000_1200 + ((i & 32'hF) << 3);
                        2: wa = 32'h0000_4200 + ((i & 32'hF) << 3);
                        default: wa = 32'h0000_2200 + ((i & 32'hF) << 3);
                    endcase
                    do_wr(wa, 32'h5000_0000 + i, 4'b1111, 3'b000, SIMULTANEOUS,
                          (i < 10) ? DLY_NONE : DLY_LIGHT);
                end
            end
            begin
                // Reads use odd word indices (bit[2] == 1) -> never collide with even writes (D15)
                for (int unsigned i = 0; i < num_pairs; i++) begin
                    bit [31:0] ra;
                    case ((i + (i/4)) % 4)
                        0: ra = 32'h0000_0204 + ((i & 32'hF) << 3);
                        1: ra = 32'h0000_1204 + ((i & 32'hF) << 3);
                        2: ra = 32'h0000_4204 + ((i & 32'hF) << 3);
                        default: ra = 32'h0000_2204 + ((i & 32'hF) << 3);
                    endcase
                    do_rd(ra, 3'b000, (i < 10) ? DLY_NONE : DLY_LIGHT);
                end
            end
        join
    endtask
endclass

// 8. Slave error injection across all 5 error policy modes (EI-A1, EI-A2, EI-A6)
class axil_slverr_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_slverr_vseq)
    bit test_writes = 1'b1;
    bit test_reads  = 1'b1;
    function new(string name = "axil_slverr_vseq"); super.new(name); endfunction

    task body();
        bit [31:0] bases[3] = '{32'h0000_0300, 32'h0000_1300, 32'h0000_4300};
        bit [31:0] err_list[];
        err_list = new[1];
        err_list[0] = 32'h0000_0304;
        set_all_delay_profiles(DLY_LIGHT);

        if (test_writes) begin
            for (int s = 0; s < NUM_SLAVES; s++) begin
                err_list[0] = bases[s] + 32'h4;
                set_slv_policy(s, 1, 0, ERR_ALWAYS);
                do_wr(bases[s], 32'hBAD0_0001);
                do_rd(bases[s]); // Must still return pre-error value (D9)

                set_slv_policy(s, 1, 0, ERR_EVERY_NTH, 0, 2);
                repeat (4) do_wr(bases[s] + 32'h8, 32'hBAD0_0002);

                set_slv_addr_policy(s, 1, 0, err_list);
                do_wr(bases[s] + 32'h4, 32'hBAD0_0003);
                do_wr(bases[s] + 32'hC, 32'h600D_0003);

                set_slv_policy(s, 1, 0, ERR_PROBABILITY, 50, 1);
                repeat (6) do_wr(bases[s] + 32'h10, $urandom());

                set_slv_policy(s, 1, 0, ERR_NONE);
            end
        end

        if (test_reads) begin
            for (int s = 0; s < NUM_SLAVES; s++) begin
                err_list[0] = bases[s] + 32'h4;
                set_slv_policy(s, 0, 1, ERR_ALWAYS);
                do_rd(bases[s]);

                set_slv_policy(s, 0, 1, ERR_EVERY_NTH, 0, 2);
                repeat (4) do_rd(bases[s] + 32'h8);

                set_slv_addr_policy(s, 0, 1, err_list);
                do_rd(bases[s] + 32'h4);
                do_rd(bases[s] + 32'hC);

                set_slv_policy(s, 0, 1, ERR_PROBABILITY, 50, 1);
                repeat (6) do_rd(bases[s] + 32'h10);

                set_slv_policy(s, 0, 1, ERR_NONE);
            end
        end
    endtask
endclass

// 9. Mid-flight reset injection at all 6 phases (EI-C1..C4)
class axil_reset_midflight_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_reset_midflight_vseq)
    function new(string name = "axil_reset_midflight_vseq"); super.new(name); endfunction

    task body();
        reset_phase_e phases[6] = '{
            RST_IDLE, RST_AFTER_AW, RST_AFTER_W, RST_WAIT_B, RST_WAIT_R, RST_STALLED_RESP
        };

        foreach (phases[idx]) begin
            set_all_delay_profiles(DLY_HEAVY);
            case (phases[idx])
                RST_IDLE: begin
                    p_sequencer.reset_ctrl.inject_reset_at(RST_IDLE, 4);
                end
                RST_AFTER_AW: begin
                    fork
                        do_wr(32'h0000_0400, 32'hDEAD_0001, 4'b1111, 3'b000, AW_FIRST, DLY_HEAVY);
                        p_sequencer.reset_ctrl.inject_reset_at(RST_AFTER_AW, 4);
                    join
                end
                RST_AFTER_W: begin
                    fork
                        do_wr(32'h0000_1400, 32'hDEAD_0002, 4'b1111, 3'b000, W_FIRST, DLY_HEAVY);
                        p_sequencer.reset_ctrl.inject_reset_at(RST_AFTER_W, 4);
                    join
                end
                RST_WAIT_B: begin
                    fork
                        do_wr(32'h0000_4400, 32'hDEAD_0003, 4'b1111, 3'b000, SIMULTANEOUS, DLY_HEAVY);
                        p_sequencer.reset_ctrl.inject_reset_at(RST_WAIT_B, 4);
                    join
                end
                RST_WAIT_R: begin
                    fork
                        do_rd(32'h0000_0404, 3'b000, DLY_HEAVY);
                        p_sequencer.reset_ctrl.inject_reset_at(RST_WAIT_R, 4);
                    join
                end
                RST_STALLED_RESP: begin
                    // Force BREADY low while slave responds rapidly so BVALID stalls before reset.
                    p_sequencer.env_cfg.slv_cfg[0].set_delay_profile(DLY_NONE);
                    fork
                        begin
                            axil_wr_single_seq s = axil_wr_single_seq::type_id::create("stall_wr");
                            s.addr = 32'h0000_0408; s.wdata = 32'hDEAD_0004;
                            s.delay_profile = DLY_HEAVY;
                            s.start(p_sequencer.wr_sqr);
                        end
                        p_sequencer.reset_ctrl.inject_reset_at(RST_STALLED_RESP, 4);
                    join
                end
            endcase

            // Verify clean post-reset recovery on next transaction (REQ-14).
            set_all_delay_profiles(DLY_NONE);
            do_wr(32'h0000_0500 + idx*4, 32'h600D_1000 + idx);
            do_rd(32'h0000_0500 + idx*4);
        end
    endtask
endclass

// 10. PROT sweep across all 8 encodings on writes & reads (EI-C8)
class axil_prot_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_prot_vseq)
    function new(string name = "axil_prot_vseq"); super.new(name); endfunction

    task body();
        axil_wr_prot_sweep_seq wp = axil_wr_prot_sweep_seq::type_id::create("wp");
        axil_rd_prot_sweep_seq rp = axil_rd_prot_sweep_seq::type_id::create("rp");
        set_all_delay_profiles(DLY_LIGHT);
        wp.base_addr = 32'h0000_0600;
        rp.base_addr = 32'h0000_0600;
        wp.start(p_sequencer.wr_sqr);
        rp.start(p_sequencer.rd_sqr);
    endtask
endclass

// 11. Category D checker self-test: injects EI-D1..EI-D8 and verifies assertions catch them
class axil_violation_vseq extends axil_vseq_base;
    `uvm_object_utils(axil_violation_vseq)
    function new(string name = "axil_violation_vseq"); super.new(name); endfunction

    task automatic drive_viol_wr(viol_type_e v, aw_w_order_e ord = AW_FIRST,
                                 bit [31:0] a = 32'h0000_0000, int b_dly = 0);
        axil_wr_single_seq seq = axil_wr_single_seq::type_id::create("viol_wr");
        seq.addr          = a;
        seq.wdata         = 32'hA5A5_5A5A;
        seq.wstrb         = 4'b1111;
        seq.order         = ord;
        seq.delay_profile = (b_dly > 0) ? DLY_HEAVY : DLY_NONE;
        seq.fixed_b_dly   = b_dly;
        seq.inj_viol      = v;
        seq.start(p_sequencer.wr_sqr);
    endtask

    task body();
        sva_reset_tracker();
        sva_set_liveness(1'b0, 64);

        // EI-D1: Master drops AWVALID before AWREADY -> A02
        set_all_delay_profiles(DLY_NONE);
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_min = 4;
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_max = 4;
        sva_set_expected("A02", 1'b1);
        drive_viol_wr(VIOL_DROP_AWVALID);
        sva_set_expected("A02", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        // EI-D2: Master changes AWADDR while stalled -> A03
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_min = 4;
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_max = 4;
        sva_set_expected("A03", 1'b1);
        drive_viol_wr(VIOL_CHG_AWADDR);
        sva_set_expected("A03", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        // EI-D3: Master changes WDATA while stalled -> A04
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_min = 0;
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_max = 0;
        p_sequencer.env_cfg.slv_cfg[0].w_ready_min  = 4;
        p_sequencer.env_cfg.slv_cfg[0].w_ready_max  = 4;
        sva_set_expected("A04", 1'b1);
        drive_viol_wr(VIOL_CHG_WDATA);
        sva_set_expected("A04", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        // EI-D4: Slave asserts BVALID before W handshake -> A09
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_min = 0;
        p_sequencer.env_cfg.slv_cfg[0].aw_ready_max = 0;
        p_sequencer.env_cfg.slv_cfg[0].w_ready_min  = 6;
        p_sequencer.env_cfg.slv_cfg[0].w_ready_max  = 6;
        p_sequencer.env_cfg.slv_cfg[0].inj_viol     = VIOL_B_BEFORE_AWW;
        sva_set_expected("A09", 1'b1);
        drive_viol_wr(VIOL_NONE, SIMULTANEOUS);
        sva_set_expected("A09", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        // EI-D5: Slave asserts RVALID before AR handshake -> A10
        set_all_delay_profiles(DLY_NONE);
        sva_set_expected("A10", 1'b1);
        p_sequencer.env_cfg.slv_cfg[0].inj_viol = VIOL_R_BEFORE_AR;
        repeat (6) @(posedge p_sequencer.env_cfg.m_vif.ACLK);
        sva_set_expected("A10", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        // EI-D6: Slave returns EXOKAY -> A08
        sva_set_expected("A08", 1'b1);
        p_sequencer.env_cfg.slv_cfg[0].inj_viol = VIOL_EXOKAY;
        drive_viol_wr(VIOL_NONE);
        sva_set_expected("A08", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        // EI-D7: Slave changes BRESP while BREADY low -> A06
        sva_set_expected("A06", 1'b1);
        p_sequencer.env_cfg.slv_cfg[0].inj_viol = VIOL_CHG_BRESP;
        drive_viol_wr(VIOL_NONE, SIMULTANEOUS, 32'h0000_0000, 5);
        sva_set_expected("A06", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        // EI-D8: Master drives X on AWADDR while AWVALID high -> A12
        set_all_delay_profiles(DLY_NONE);
        sva_set_expected("A12", 1'b1);
        drive_viol_wr(VIOL_X_PAYLOAD);
        sva_set_expected("A12", 1'b0);
        p_sequencer.reset_ctrl.apply_reset(4);

        sva_set_liveness(1'b1, 64);
    endtask
endclass
