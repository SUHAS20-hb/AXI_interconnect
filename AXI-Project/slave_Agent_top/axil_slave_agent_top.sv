//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_agent_top.sv
// Holds:       Wrapper top that builds all three reactive slave agents (S0..S2).
// Why:         Mirrors Maven Silicon agent_top layout for N slaves (Section 12).
// Connects to: tb/axil_tb.sv.
//------------------------------------------------------------------------------

class axil_slave_agent_top extends uvm_env;
    `uvm_component_utils(axil_slave_agent_top)

    axil_env_config  env_cfg;
    axil_slave_agent agent[NUM_SLAVES];

    function new(string name = "axil_slave_agent_top", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_env_config)::get(this, "", "env_cfg", env_cfg))
            `uvm_fatal("NOCFG", "axil_env_config not found in axil_slave_agent_top")

        for (int i = 0; i < NUM_SLAVES; i++) begin
            agent[i] = axil_slave_agent::type_id::create($sformatf("agent_%0d", i), this);
            uvm_config_db#(axil_slave_config)::set(this, $sformatf("agent_%0d", i),
                                                   "cfg", env_cfg.slv_cfg[i]);
        end
    endfunction

endclass
