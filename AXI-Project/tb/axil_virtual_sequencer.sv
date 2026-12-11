//------------------------------------------------------------------------------
// File:        tb/axil_virtual_sequencer.sv
// Holds:       Virtual sequencer coordinating write, read, slave sequencers,
//              and reset controller.
// Why:         Central sequence control hub for tests and virtual sequences (5.10).
// Connects to: tb/axil_tb.sv, tb/axil_virtual_seqs.sv.
//------------------------------------------------------------------------------

class axil_virtual_sequencer extends uvm_sequencer #(uvm_sequence_item);
    `uvm_component_utils(axil_virtual_sequencer)

    axil_wr_sequencer    wr_sqr;
    axil_rd_sequencer    rd_sqr;
    axil_slave_sequencer slv_sqr[NUM_SLAVES];
    axil_reset_ctrl      reset_ctrl;
    axil_env_config      env_cfg;

    function new(string name = "axil_virtual_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction

endclass
