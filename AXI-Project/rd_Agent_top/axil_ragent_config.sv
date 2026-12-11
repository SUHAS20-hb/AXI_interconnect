//------------------------------------------------------------------------------
// File:        rd_Agent_top/axil_ragent_config.sv
// Holds:       Configuration object for the read master agent.
// Why:         Passes virtual interface handle, active/passive mode, and delay
//              profile from test/env config down to read agent components.
// Connects to: tb/axil_env_config.sv, rd_Agent_top/axil_read_agent.sv.
//------------------------------------------------------------------------------

class axil_ragent_config extends uvm_object;
    `uvm_object_utils(axil_ragent_config)

    virtual axil_if         vif;
    uvm_active_passive_enum is_active     = UVM_ACTIVE;
    delay_profile_e         delay_profile = DLY_LIGHT;

    function new(string name = "axil_ragent_config");
        super.new(name);
    endfunction

endclass
