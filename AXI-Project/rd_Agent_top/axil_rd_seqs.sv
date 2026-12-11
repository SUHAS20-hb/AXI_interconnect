//------------------------------------------------------------------------------
// File:        rd_Agent_top/axil_rd_seqs.sv
// Holds:       Reusable read master sequences (directed single, random,
//              prot sweep).
// Why:         Mirrors wr_Agent_top/axil_wr_seqs.sv for read traffic.
// Connects to: rd_Agent_top/axil_rd_sequencer.sv, tb/axil_virtual_seqs.sv.
//------------------------------------------------------------------------------

class axil_rd_base_seq extends uvm_sequence #(axil_read_xtn);
    `uvm_object_utils(axil_rd_base_seq)

    function new(string name = "axil_rd_base_seq");
        super.new(name);
    endfunction

endclass

class axil_rd_single_seq extends axil_rd_base_seq;
    `uvm_object_utils(axil_rd_single_seq)

    bit [31:0]      addr            = 32'h0;
    bit [2:0]       prot            = 3'b000;
    delay_profile_e delay_profile   = DLY_NONE;
    bit             allow_unaligned = 1'b0;

    function new(string name = "axil_rd_single_seq");
        super.new(name);
    endfunction

    task body();
        axil_read_xtn req;
        req = axil_read_xtn::type_id::create("req");
        req.delay_profile   = delay_profile;
        req.allow_unaligned = allow_unaligned;
        start_item(req);
        if (!req.randomize() with {
            addr == local::addr;
            prot == local::prot;
        }) `uvm_fatal("RAND", "axil_rd_single_seq randomize failed")
        finish_item(req);
    endtask

endclass

class axil_rd_rand_seq extends axil_rd_base_seq;
    `uvm_object_utils(axil_rd_rand_seq)

    int unsigned    num_txns        = 20;
    addr_class_e    addr_class      = MIXED;
    delay_profile_e delay_profile   = DLY_LIGHT;
    bit             allow_unaligned = 1'b0;
    bit             avoid_addr_en   = 1'b0;
    bit [31:0]      avoid_word_addr = 32'h0;
    bit [31:0]      last_addr;

    function new(string name = "axil_rd_rand_seq");
        super.new(name);
    endfunction

    task body();
        axil_read_xtn req;
        for (int unsigned i = 0; i < num_txns; i++) begin
            req = axil_read_xtn::type_id::create($sformatf("rd_req_%0d", i));
            req.addr_class      = addr_class;
            req.delay_profile   = delay_profile;
            req.allow_unaligned = allow_unaligned;
            req.avoid_addr_en   = avoid_addr_en;
            req.avoid_word_addr = avoid_word_addr;
            start_item(req);
            if (!req.randomize())
                `uvm_fatal("RAND", "axil_rd_rand_seq randomize failed")
            last_addr = req.addr;
            finish_item(req);
        end
    endtask

endclass

// Sweeps all 8 ARPROT values (EI-C8)
class axil_rd_prot_sweep_seq extends axil_rd_base_seq;
    `uvm_object_utils(axil_rd_prot_sweep_seq)

    bit [31:0] base_addr = 32'h0000_0000;

    function new(string name = "axil_rd_prot_sweep_seq");
        super.new(name);
    endfunction

    task body();
        axil_read_xtn req;
        for (int p = 0; p < 8; p++) begin
            req = axil_read_xtn::type_id::create($sformatf("prot_rd_%0d", p));
            req.delay_profile = DLY_LIGHT;
            start_item(req);
            if (!req.randomize() with {
                addr == local::base_addr + (p * 4);
                prot == 3'(local::p);
            }) `uvm_fatal("RAND", "axil_rd_prot_sweep_seq randomize failed")
            finish_item(req);
        end
    endtask

endclass
