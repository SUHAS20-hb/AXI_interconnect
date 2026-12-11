//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_seqs.sv
// Holds:       Slave error-policy and stuck-mode configuration sequences.
// Why:         Allows tests and virtual sequences to reprogram slave error
//              injection cleanly at runtime (Section 5.6, 12.1).
// Connects to: slave_Agent_top/axil_slave_sequencer.sv, tb/axil_virtual_seqs.sv.
//------------------------------------------------------------------------------

class axil_slave_policy_seq extends uvm_sequence #(axil_slave_xtn);
    `uvm_object_utils(axil_slave_policy_seq)
    `uvm_declare_p_sequencer(axil_slave_sequencer)

    bit          set_write    = 1'b1;
    bit          set_read     = 1'b1;
    err_mode_e   err_mode     = ERR_NONE;
    int unsigned prob_pct     = 50;
    int unsigned every_n      = 2;
    bit [31:0]   addr_list[];

    function new(string name = "axil_slave_policy_seq");
        super.new(name);
    endfunction

    function void apply_to_policy(axil_err_policy p);
        case (err_mode)
            ERR_NONE:         p.set_none();
            ERR_PROBABILITY:  p.set_probability(prob_pct);
            ERR_EVERY_NTH:    p.set_every_nth(every_n);
            ERR_ADDRESS_LIST: p.set_address_list(addr_list);
            ERR_ALWAYS:       p.set_always();
            default:          p.set_none();
        endcase
    endfunction

    task body();
        if (p_sequencer.cfg == null)
            `uvm_fatal("NOCFG", "Slave sequencer missing cfg handle")
        if (set_write) apply_to_policy(p_sequencer.cfg.wr_err_policy);
        if (set_read)  apply_to_policy(p_sequencer.cfg.rd_err_policy);
    endtask

endclass
