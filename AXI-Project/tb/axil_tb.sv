//------------------------------------------------------------------------------
// File:        tb/axil_tb.sv
// Holds:       Top-level UVM verification environment (axil_tb).
// Why:         Instantiates and connects write/read/slave agent tops,
//              scoreboard, coverage, reset controller, watchdog, and virtual
//              sequencer (Section 5.1, 12.1).
// Connects to: test/axil_vtest_lib.sv, all agent_tops, tb/ components.
//------------------------------------------------------------------------------

class axil_tb extends uvm_env;
    `uvm_component_utils(axil_tb)

    axil_env_config        env_cfg;
    axil_write_agent_top   wagent_top;
    axil_read_agent_top    ragent_top;
    axil_slave_agent_top   slv_agent_top;
    axil_scoreboard        sb;
    axil_coverage          cov;
    axil_reset_ctrl        reset_ctrl;
    axil_watchdog          watchdog;
    axil_virtual_sequencer v_sqr;

    function new(string name = "axil_tb", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(axil_env_config)::get(this, "", "env_cfg", env_cfg))
            `uvm_fatal("NOCFG", "axil_env_config not found in axil_tb")

        wagent_top    = axil_write_agent_top::type_id::create("wagent_top",    this);
        ragent_top    = axil_read_agent_top ::type_id::create("ragent_top",    this);
        slv_agent_top = axil_slave_agent_top::type_id::create("slv_agent_top", this);

        uvm_config_db#(axil_env_config)::set(this, "wagent_top",    "env_cfg", env_cfg);
        uvm_config_db#(axil_env_config)::set(this, "ragent_top",    "env_cfg", env_cfg);
        uvm_config_db#(axil_env_config)::set(this, "slv_agent_top", "env_cfg", env_cfg);

        reset_ctrl = axil_reset_ctrl::type_id::create("reset_ctrl", this);
        uvm_config_db#(virtual axil_if)::set(this, "reset_ctrl", "m_vif", env_cfg.m_vif);

        if (env_cfg.has_scoreboard) begin
            sb = axil_scoreboard::type_id::create("sb", this);
            uvm_config_db#(axil_env_config)::set(this, "sb", "env_cfg", env_cfg);
        end
        if (env_cfg.has_coverage) begin
            cov = axil_coverage::type_id::create("cov", this);
            uvm_config_db#(axil_env_config)::set(this, "cov", "env_cfg", env_cfg);
        end
        if (env_cfg.has_watchdog) begin
            watchdog = axil_watchdog::type_id::create("watchdog", this);
            uvm_config_db#(axil_env_config)::set(this, "watchdog", "env_cfg", env_cfg);
        end

        v_sqr = axil_virtual_sequencer::type_id::create("v_sqr", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        if (env_cfg.has_scoreboard) begin
            wagent_top.agent.mon.ap.connect(sb.wr_m_imp);
            ragent_top.agent.mon.ap.connect(sb.rd_m_imp);
            slv_agent_top.agent[0].mon.ap.connect(sb.s0_imp);
            slv_agent_top.agent[1].mon.ap.connect(sb.s1_imp);
            slv_agent_top.agent[2].mon.ap.connect(sb.s2_imp);
        end

        if (env_cfg.has_coverage) begin
            wagent_top.agent.mon.ap.connect(cov.wr_imp);
            ragent_top.agent.mon.ap.connect(cov.rd_imp);
            for (int i = 0; i < NUM_SLAVES; i++)
                slv_agent_top.agent[i].mon.ap.connect(cov.slv_imp);
            reset_ctrl.reset_ap.connect(cov.rst_imp);
        end

        v_sqr.wr_sqr     = wagent_top.agent.sqr;
        v_sqr.rd_sqr     = ragent_top.agent.sqr;
        for (int i = 0; i < NUM_SLAVES; i++)
            v_sqr.slv_sqr[i] = slv_agent_top.agent[i].sqr;
        v_sqr.reset_ctrl = reset_ctrl;
        v_sqr.env_cfg    = env_cfg;
    endfunction

endclass
