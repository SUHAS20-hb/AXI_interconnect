//------------------------------------------------------------------------------
// File:        rd_Agent_top/axil_read_xtn.sv
// Holds:       Read transaction item (AR and R fields and delay knobs).
// Why:         Sequence item exchanged between read sequences, driver, monitor,
//              scoreboard, and coverage (Section 5.3).
// Connects to: rd_Agent_top/, tb/axil_scoreboard.sv, tb/axil_coverage.sv.
//------------------------------------------------------------------------------

class axil_read_xtn extends uvm_sequence_item;
    `uvm_object_utils(axil_read_xtn)

    // Randomized stimulus fields
    rand bit [31:0]   addr;
    rand bit [2:0]    prot;
    rand int unsigned ar_delay;
    rand int unsigned r_ready_delay;

    // Non-rand control knobs
    addr_class_e    addr_class      = MIXED;
    delay_profile_e delay_profile   = DLY_LIGHT;
    bit             allow_unaligned = 1'b0;
    bit             avoid_addr_en   = 1'b0;
    bit [31:0]      avoid_word_addr = 32'h0;

    // Observed response & timing fields populated by monitor
    bit [31:0]       rdata;
    axil_resp_e      rresp;
    bit              aborted;
    bit              ar_seen;
    bit              r_seen;
    longint unsigned ar_time;
    longint unsigned r_time;
    int unsigned     obs_ar_delay;
    int unsigned     obs_r_delay;

    constraint c_align {
        if (!allow_unaligned) addr[1:0] == 2'b00;
    }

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

    // D15: keep concurrent read off the same word as an active write.
    constraint c_avoid_concurrent {
        if (avoid_addr_en) {
            {addr[31:2], 2'b00} != {avoid_word_addr[31:2], 2'b00};
        }
    }

    constraint c_delays {
        if (delay_profile == DLY_NONE) {
            ar_delay == 0;
            r_ready_delay == 0;
        } else if (delay_profile == DLY_LIGHT) {
            ar_delay inside {[0:2]};
            r_ready_delay inside {[0:2]};
        } else if (delay_profile == DLY_HEAVY) {
            ar_delay inside {[0:20]};
            r_ready_delay inside {[0:20]};
        } else if (delay_profile == DLY_CORNER) {
            ar_delay inside {0, 20};
            r_ready_delay inside {0, 20};
        } else {
            ar_delay inside {[0:10]};
            r_ready_delay inside {[0:10]};
        }
    }

    function new(string name = "axil_read_xtn");
        super.new(name);
    endfunction

    function void do_copy(uvm_object rhs);
        axil_read_xtn rhs_xtn;
        super.do_copy(rhs);
        if (!$cast(rhs_xtn, rhs))
            `uvm_fatal("CAST", "Failed cast in axil_read_xtn::do_copy")
        addr          = rhs_xtn.addr;
        prot          = rhs_xtn.prot;
        ar_delay      = rhs_xtn.ar_delay;
        r_ready_delay = rhs_xtn.r_ready_delay;
        delay_profile = rhs_xtn.delay_profile;
        rdata         = rhs_xtn.rdata;
        rresp         = rhs_xtn.rresp;
        aborted       = rhs_xtn.aborted;
        ar_seen       = rhs_xtn.ar_seen;
        r_seen        = rhs_xtn.r_seen;
        ar_time       = rhs_xtn.ar_time;
        r_time        = rhs_xtn.r_time;
        obs_ar_delay  = rhs_xtn.obs_ar_delay;
        obs_r_delay   = rhs_xtn.obs_r_delay;
    endfunction

    function string convert2string();
        return $sformatf("RD addr=0x%08h prot=%0d rdata=0x%08h rresp=%s aborted=%0b",
                         addr, prot, rdata, rresp.name(), aborted);
    endfunction

endclass
