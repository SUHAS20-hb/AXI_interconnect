//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_wagent_config.sv
// Holds:       Configuration object for the write master agent.
// Why:         Passes virtual interface handle, active/passive mode, and delay
//              profile from test/env config down to write agent components.
// Connects to: tb/axil_env_config.sv, wr_Agent_top/axil_write_agent.sv.
//------------------------------------------------------------------------------

class axil_wagent_config extends uvm_object;
    `uvm_object_utils(axil_wagent_config)

    virtual axil_if         vif;
    uvm_active_passive_enum is_active     = UVM_ACTIVE;
    delay_profile_e         delay_profile = DLY_LIGHT;

    function new(string name = "axil_wagent_config");
        super.new(name);
    endfunction

endclass
