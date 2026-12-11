//------------------------------------------------------------------------------
// File:        wr_Agent_top/axil_write_agent.sv
// Holds:       Write master UVM agent (sequencer, driver, monitor).
// Why:         Encapsulates master-side AW/W/B components per Section 12.
// Connects to: wr_Agent_top/axil_write_agent_top.sv.
//------------------------------------------------------------------------------

class axil_write_agent extends uvm_agent;
    `uvm_component_utils(axil_write_agent)

    axil_wagent_config cfg;
    axil_wr_sequencer  sqr;
    axil_wr_driver     drv;
    axil_wr_monitor    mon;

    function new(string name = "axil_write_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_wagent_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "axil_wagent_config not found in axil_write_agent")
        mon = axil_wr_monitor::type_id::create("mon", this);
        uvm_config_db#(axil_wagent_config)::set(this, "mon", "cfg", cfg);

        if (cfg.is_active == UVM_ACTIVE) begin
            sqr = axil_wr_sequencer::type_id::create("sqr", this);
            drv = axil_wr_driver::type_id::create("drv", this);
            uvm_config_db#(axil_wagent_config)::set(this, "drv", "cfg", cfg);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (cfg.is_active == UVM_ACTIVE)
            drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction

endclass
