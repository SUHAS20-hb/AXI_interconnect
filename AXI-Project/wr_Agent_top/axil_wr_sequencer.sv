//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_wr_sequencer.sv
// Holds:       UVM sequencer for write transactions.
// Why:         Connects write sequences to axil_wr_driver (Section 12.1).
// Connects to: wr_Agent_top/axil_write_agent.sv, tb/axil_virtual_sequencer.sv.
//------------------------------------------------------------------------------

class axil_wr_sequencer extends uvm_sequencer #(axil_write_xtn);
    `uvm_component_utils(axil_wr_sequencer)

    function new(string name = "axil_wr_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction

endclass
