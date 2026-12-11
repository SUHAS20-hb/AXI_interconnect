//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_sequencer.sv
// Holds:       Optional UVM sequencer for slave policy/config updates.
// Why:         Allows virtual sequences to update slave error policies or stuck
//              mode via axil_slave_seqs (Section 12.1).
// Connects to: slave_Agent_top/axil_slave_agent.sv, tb/axil_virtual_sequencer.sv.
//------------------------------------------------------------------------------

class axil_slave_sequencer extends uvm_sequencer #(axil_slave_xtn);
    `uvm_component_utils(axil_slave_sequencer)

    axil_slave_config cfg;

    function new(string name = "axil_slave_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction

endclass
