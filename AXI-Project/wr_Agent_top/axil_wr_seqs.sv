//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_wr_seqs.sv
// Holds:       Reusable write master sequences (directed single, random,
//              boundary, strobe sweep, order sweep, prot sweep, violation).
// Why:         Provides modular stimulus blocks invoked by tests & virtual seqs.
// Connects to: wr_Agent_top/axil_wr_sequencer.sv, tb/axil_virtual_seqs.sv.
//------------------------------------------------------------------------------

class axil_wr_base_seq extends uvm_sequence #(axil_write_xtn);
    `uvm_object_utils(axil_wr_base_seq)

    function new(string name = "axil_wr_base_seq");
        super.new(name);
    endfunction

endclass

// Directed single write sequence
class axil_wr_single_seq extends axil_wr_base_seq;
    `uvm_object_utils(axil_wr_single_seq)

    bit [31:0]      addr            = 32'h0;
    bit [31:0]      wdata           = 32'h0;
    bit [3:0]       wstrb           = 4'b1111;
    bit [2:0]       prot            = 3'b000;
    aw_w_order_e    order           = SIMULTANEOUS;
    delay_profile_e delay_profile   = DLY_NONE;
    bit             allow_unaligned = 1'b0;
    viol_type_e     inj_viol        = VIOL_NONE;
    int             fixed_b_dly     = -1; // >=0 forces exact BREADY delay (used by EI-D7)

    function new(string name = "axil_wr_single_seq");
        super.new(name);
    endfunction

    task body();
        axil_write_xtn req;
        req = axil_write_xtn::type_id::create("req");
        req.delay_profile   = delay_profile;
        req.allow_unaligned = allow_unaligned;
        req.inj_viol        = inj_viol;
        start_item(req);
        if (!req.randomize() with {
            addr       == local::addr;
            wdata      == local::wdata;
            wstrb      == local::wstrb;
            prot       == local::prot;
            aw_w_order == local::order;
            if (local::fixed_b_dly >= 0) b_ready_delay == local::fixed_b_dly;
        }) `uvm_fatal("RAND", "axil_wr_single_seq randomize failed")
        finish_item(req);
    endtask

endclass

// Constrained-random write sequence
class axil_wr_rand_seq extends axil_wr_base_seq;
    `uvm_object_utils(axil_wr_rand_seq)

    int unsigned    num_txns        = 20;
    addr_class_e    addr_class      = MIXED;
    delay_profile_e delay_profile   = DLY_LIGHT;
    bit             allow_unaligned = 1'b0;
    bit             avoid_addr_en   = 1'b0;
    bit [31:0]      avoid_word_addr = 32'h0;
    bit             fix_order_en    = 1'b0;
    aw_w_order_e    fixed_order     = SIMULTANEOUS;
    bit [31:0]      last_addr;

    function new(string name = "axil_wr_rand_seq");
        super.new(name);
    endfunction

    task body();
        axil_write_xtn req;
        for (int unsigned i = 0; i < num_txns; i++) begin
            req = axil_write_xtn::type_id::create($sformatf("wr_req_%0d", i));
            req.addr_class      = addr_class;
            req.delay_profile   = delay_profile;
            req.allow_unaligned = allow_unaligned;
            req.avoid_addr_en   = avoid_addr_en;
            req.avoid_word_addr = avoid_word_addr;
            start_item(req);
            if (!req.randomize() with {
                if (local::fix_order_en) aw_w_order == local::fixed_order;
            }) `uvm_fatal("RAND", "axil_wr_rand_seq randomize failed")
            last_addr = req.addr;
            finish_item(req);
        end
    endtask

endclass

// Sweeps all 16 WSTRB patterns across a target word address (EI-C5)
class axil_wr_strobe_sweep_seq extends axil_wr_base_seq;
    `uvm_object_utils(axil_wr_strobe_sweep_seq)

    bit [31:0]      base_addr     = 32'h0000_0000;
    delay_profile_e delay_profile = DLY_LIGHT;

    function new(string name = "axil_wr_strobe_sweep_seq");
        super.new(name);
    endfunction

    task body();
        axil_write_xtn req;
        for (int s = 0; s < 16; s++) begin
            req = axil_write_xtn::type_id::create($sformatf("strb_req_%0d", s));
            req.delay_profile = delay_profile;
            start_item(req);
            if (!req.randomize() with {
                addr  == local::base_addr + (s * 4);
                wstrb == 4'(local::s);
            }) `uvm_fatal("RAND", "axil_wr_strobe_sweep_seq randomize failed")
            finish_item(req);
        end
    endtask

endclass

// Sweeps all 8 AWPROT values (EI-C8)
class axil_wr_prot_sweep_seq extends axil_wr_base_seq;
    `uvm_object_utils(axil_wr_prot_sweep_seq)

    bit [31:0] base_addr = 32'h0000_0000;

    function new(string name = "axil_wr_prot_sweep_seq");
        super.new(name);
    endfunction

    task body();
        axil_write_xtn req;
        for (int p = 0; p < 8; p++) begin
            req = axil_write_xtn::type_id::create($sformatf("prot_wr_%0d", p));
            req.delay_profile = DLY_LIGHT;
            start_item(req);
            if (!req.randomize() with {
                addr  == local::base_addr + (p * 4);
                prot  == 3'(local::p);
                wstrb == 4'b1111;
            }) `uvm_fatal("RAND", "axil_wr_prot_sweep_seq randomize failed")
            finish_item(req);
        end
    endtask

endclass
