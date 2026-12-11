//------------------------------------------------------------------------------
// File:        rd_Agent_top/axil_read_agent.sv
// Holds:       Read master UVM agent (sequencer, driver, monitor).
// Why:         Encapsulates master-side AR/R components per Section 12.
// Connects to: rd_Agent_top/axil_read_agent_top.sv.
//------------------------------------------------------------------------------

class axil_read_agent extends uvm_agent;
    `uvm_component_utils(axil_read_agent)

    axil_ragent_config cfg;
    axil_rd_sequencer  sqr;
    axil_rd_driver     drv;
    axil_rd_monitor    mon;

    function new(string name = "axil_read_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_ragent_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_ragent_config not found in axil_read_agent")
        mon = axil_rd_monitor::type_id::create("mon", this);
        uvm_config_db#(axil_ragent_config)::set(this, "mon", "cfg", cfg);

        if (cfg.is_active == UVM_ACTIVE) begin
            sqr = axil_rd_sequencer::type_id::create("sqr", this);
            drv = axil_rd_driver::type_id::create("drv", this);
            uvm_config_db#(axil_ragent_config)::set(this, "drv", "cfg", cfg);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (cfg.is_active == UVM_ACTIVE)
            drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction

endclass
