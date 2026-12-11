//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_agent.sv
// Holds:       Reactive slave UVM agent (sequencer, driver, monitor).
// Why:         Encapsulates one reactive slave port per Section 12.
// Connects to: slave_Agent_top/axil_slave_agent_top.sv.
//------------------------------------------------------------------------------

class axil_slave_agent extends uvm_agent;
    `uvm_component_utils(axil_slave_agent)

    axil_slave_config    cfg;
    axil_slave_sequencer sqr;
    axil_slave_driver    drv;
    axil_slave_monitor   mon;

    function new(string name = "axil_slave_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_slave_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_slave_config not found in axil_slave_agent")
        mon = axil_slave_monitor::type_id::create("mon", this);
        uvm_config_db#(axil_slave_config)::set(this, "mon", "cfg", cfg);

        if (cfg.is_active == UVM_ACTIVE) begin
            sqr = axil_slave_sequencer::type_id::create("sqr", this);
            drv = axil_slave_driver::type_id::create("drv", this);
            uvm_config_db#(axil_slave_config)::set(this, "drv", "cfg", cfg);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (cfg.is_active == UVM_ACTIVE) begin
            sqr.cfg = cfg;
            drv.seq_item_port.connect(sqr.seq_item_export);
        end
    endfunction

endclass
