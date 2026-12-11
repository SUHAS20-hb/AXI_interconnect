//------------------------------------------------------------------------------
// File:        rd_Agent_top/axil_rd_sequencer.sv
// Holds:       UVM sequencer for read transactions.
// Why:         Connects read sequences to axil_rd_driver (Section 12.1).
// Connects to: rd_Agent_top/axil_read_agent.sv, tb/axil_virtual_sequencer.sv.
//------------------------------------------------------------------------------

class axil_rd_sequencer extends uvm_sequencer #(axil_read_xtn);
    `uvm_component_utils(axil_rd_sequencer)

    function new(string name = "axil_rd_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction

endclass
