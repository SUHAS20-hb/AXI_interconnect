//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_write_agent_top.sv
// Holds:       Wrapper top for write agent (Maven Silicon RAM TB pattern).
// Why:         Builds axil_write_agent using axil_env_config (Section 12.1).
// Connects to: tb/axil_tb.sv.
//------------------------------------------------------------------------------

class axil_write_agent_top extends uvm_env;
    `uvm_component_utils(axil_write_agent_top)

    axil_env_config  env_cfg;
    axil_write_agent agent;

    function new(string name = "axil_write_agent_top", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_env_config)::get(this, "", "env_cfg", env_cfg))
            `uvm_fatal("NOCFG", "axil_env_config not found in axil_write_agent_top")
        agent = axil_write_agent::type_id::create("agent", this);
        uvm_config_db#(axil_wagent_config)::set(this, "agent", "cfg", env_cfg.wagent_cfg);
    endfunction

endclass
