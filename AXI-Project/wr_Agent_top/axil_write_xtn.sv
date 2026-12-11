//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_write_xtn.sv
// Holds:       Write transaction item (AW, W, B fields, ordering & delay knobs).
// Why:         Sequence item exchanged between write sequences, driver, monitor,
//              scoreboard, and coverage (Section 5.3).
// Connects to: wr_Agent_top/, tb/axil_scoreboard.sv, tb/axil_coverage.sv.
//------------------------------------------------------------------------------

class axil_write_xtn extends uvm_sequence_item;
    `uvm_object_utils(axil_write_xtn)

    // Randomized stimulus fields
    rand bit [31:0]   addr;
    rand bit [31:0]   wdata;
    rand bit [3:0]    wstrb;
    rand bit [2:0]    prot;
    rand aw_w_order_e aw_w_order;
    rand int unsigned aw_delay;
    rand int unsigned w_delay;
    rand int unsigned b_ready_delay;

    // Non-rand control knobs set by sequences before randomization
    addr_class_e    addr_class      = MIXED;
    delay_profile_e delay_profile   = DLY_LIGHT;
    bit             allow_unaligned = 1'b0;
    bit             avoid_addr_en   = 1'b0; // D15 concurrent R/W avoidance
    bit [31:0]      avoid_word_addr = 32'h0;
    viol_type_e     inj_viol        = VIOL_NONE;

    // Observed response & timing fields populated by monitor
    axil_resp_e       bresp;
    bit               aborted;
    bit               aw_seen;
    bit               w_seen;
    bit               b_seen;
    aw_w_order_e      obs_order;
    longint unsigned  aw_time;
    longint unsigned  w_time;
    longint unsigned  b_time;
    int unsigned      obs_aw_delay;
    int unsigned      obs_w_delay;
    int unsigned      obs_b_delay;

    // D12: word-aligned by default unless dedicated unaligned_test enables byte offsets.
    constraint c_align {
        if (!allow_unaligned) addr[1:0] == 2'b00;
    }

    // Section 5.4: address class targeting.
    constraint c_addr_class {
        if (addr_class == S0_ONLY) {
            addr inside {[S0_BASE:S0_END]};
        } else if (addr_class == S1_ONLY) {
            addr inside {[S1_BASE:S1_END]};
        } else if (addr_class == S2_ONLY) {
            addr inside {[S2_BASE:S2_END]};
        } else if (addr_class == MAPPED_ANY) {
            addr inside {[S0_BASE:S0_END], [S1_BASE:S1_END], [S2_BASE:S2_END]};
        } else if (addr_class == UNMAPPED) {
            addr inside {[HOLE_BASE:HOLE_END], [HIGH_UNMAPPED_BASE:32'hFFFF_FFFF]};
        } else if (addr_class == BOUNDARY) {
            addr inside {
                32'h0000_0000, 32'h0000_0FFC,
                32'h0000_1000, 32'h0000_1FFC,
                32'h0000_2000, 32'h0000_3FFC,
                32'h0000_4000, 32'h0000_7FFC,
                32'h0000_8000, 32'hFFFF_FFFC
            };
        } else {
            addr dist {
                [S0_BASE:S0_END]                   := 25,
                [S1_BASE:S1_END]                   := 25,
                [S2_BASE:S2_END]                   := 25,
                [HOLE_BASE:HOLE_END]               := 15,
                [HIGH_UNMAPPED_BASE:32'hFFFF_FFFF] := 10
            };
        }
    }

    // D15: avoid colliding with a concurrent read to the same 32-bit word.
    constraint c_avoid_concurrent {
        if (avoid_addr_en) {
            {addr[31:2], 2'b00} != {avoid_word_addr[31:2], 2'b00};
        }
    }

    // Section 5.4: weighted strobe distribution covering all-ones, zero, single, half, alternating.
    constraint c_wstrb {
        wstrb dist {
            4'b1111 := 40,
            4'b0000 := 10,
            4'b0001 := 5,
            4'b0010 := 5,
            4'b0100 := 5,
            4'b1000 := 5,
            4'b0011 := 8,
            4'b1100 := 8,
            4'b1010 := 5,
            4'b0101 := 5,
            4'b0110 := 1,
            4'b0111 := 1,
            4'b1001 := 1,
            4'b1011 := 1,
            4'b1101 := 1,
            4'b1110 := 1
        };
    }

    // Section 5.4: delay profile bounds.
    constraint c_delays {
        if (delay_profile == DLY_NONE) {
            aw_delay == 0;
            w_delay == 0;
            b_ready_delay == 0;
        } else if (delay_profile == DLY_LIGHT) {
            aw_delay inside {[0:2]};
            w_delay inside {[0:2]};
            b_ready_delay inside {[0:2]};
        } else if (delay_profile == DLY_HEAVY) {
            aw_delay inside {[0:20]};
            w_delay inside {[0:20]};
            b_ready_delay inside {[0:20]};
        } else if (delay_profile == DLY_CORNER) {
            aw_delay inside {0, 20};
            w_delay inside {0, 20};
            b_ready_delay inside {0, 20};
        } else {
            aw_delay inside {[0:10]};
            w_delay inside {[0:10]};
            b_ready_delay inside {[0:10]};
        }
    }

    function new(string name = "axil_write_xtn");
        super.new(name);
    endfunction

    function void do_copy(uvm_object rhs);
        axil_write_xtn rhs_xtn;
        super.do_copy(rhs);
        if (!$cast(rhs_xtn, rhs))
            `uvm_fatal("CAST", "Failed cast in axil_write_xtn::do_copy")
        addr          = rhs_xtn.addr;
        wdata         = rhs_xtn.wdata;
        wstrb         = rhs_xtn.wstrb;
        prot          = rhs_xtn.prot;
        aw_w_order    = rhs_xtn.aw_w_order;
        aw_delay      = rhs_xtn.aw_delay;
        w_delay       = rhs_xtn.w_delay;
        b_ready_delay = rhs_xtn.b_ready_delay;
        delay_profile = rhs_xtn.delay_profile;
        inj_viol      = rhs_xtn.inj_viol;
        bresp         = rhs_xtn.bresp;
        aborted       = rhs_xtn.aborted;
        aw_seen       = rhs_xtn.aw_seen;
        w_seen        = rhs_xtn.w_seen;
        b_seen        = rhs_xtn.b_seen;
        obs_order     = rhs_xtn.obs_order;
        aw_time       = rhs_xtn.aw_time;
        w_time        = rhs_xtn.w_time;
        b_time        = rhs_xtn.b_time;
        obs_aw_delay  = rhs_xtn.obs_aw_delay;
        obs_w_delay   = rhs_xtn.obs_w_delay;
        obs_b_delay   = rhs_xtn.obs_b_delay;
    endfunction

    function string convert2string();
        return $sformatf("WR addr=0x%08h data=0x%08h strb=%b prot=%0d order=%s bresp=%s aborted=%0b",
                         addr, wdata, wstrb, prot, aw_w_order.name(), bresp.name(), aborted);
    endfunction

endclass
