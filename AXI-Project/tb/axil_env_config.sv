//------------------------------------------------------------------------------
// File:        tb/axil_env_config.sv
// Holds:       Top-level environment configuration object.
// Why:         Centralizes master/slave agent configs, scoreboard/coverage
//              enables, watchdog limits, and reset handle (Section 5.2, 12.1).
// Connects to: test/axil_vtest_lib.sv, tb/axil_tb.sv, agent_tops.
//------------------------------------------------------------------------------

class axil_env_config extends uvm_object;
    `uvm_object_utils(axil_env_config)

    axil_wagent_config wagent_cfg;
    axil_ragent_config ragent_cfg;
    axil_slave_config  slv_cfg[NUM_SLAVES];

    virtual axil_if    m_vif;
    bit                has_scoreboard       = 1'b1;
    bit                has_coverage         = 1'b1;
    bit                has_watchdog         = 1'b1;
    int unsigned       watchdog_cycles      = 200;
    bit                expect_watchdog_hang = 1'b0;

    function new(string name = "axil_env_config");
        super.new(name);
    endfunction

endclass
