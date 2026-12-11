//------------------------------------------------------------------------------
// File:        test/axil_test_pkg.sv
// Holds:       Single UVM package pulling in all testbench files in strict
//              dependency order (Section 12.2).
// Why:         Provides one clean compile unit imported by top.sv and sva/.
// Connects to: All files in tb/, wr_Agent_top/, rd_Agent_top/, slave_Agent_top/,
//              and test/axil_vtest_lib.sv.
//------------------------------------------------------------------------------

package axil_test_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // 1. Shared definitions and address map
    `include "tb_defs.sv"
    `include "axil_addr_map.sv"

    // 2. Transactions, memory/error models, and configs
    `include "axil_write_xtn.sv"
    `include "axil_read_xtn.sv"
    `include "axil_slave_xtn.sv"
    `include "axil_err_policy.sv"
    `include "axil_slave_memory.sv"
    `include "axil_wagent_config.sv"
    `include "axil_ragent_config.sv"
    `include "axil_slave_config.sv"
    `include "axil_reset_ctrl.sv"
    `include "axil_env_config.sv"

    // 3. Write master agent
    `include "axil_wr_sequencer.sv"
    `include "axil_wr_driver.sv"
    `include "axil_wr_monitor.sv"
    `include "axil_wr_seqs.sv"
    `include "axil_write_agent.sv"
    `include "axil_write_agent_top.sv"

    // 4. Read master agent
    `include "axil_rd_sequencer.sv"
    `include "axil_rd_driver.sv"
    `include "axil_rd_monitor.sv"
    `include "axil_rd_seqs.sv"
    `include "axil_read_agent.sv"
    `include "axil_read_agent_top.sv"

    // 5. Reactive slave agents
    `include "axil_slave_sequencer.sv"
    `include "axil_slave_driver.sv"
    `include "axil_slave_monitor.sv"
    `include "axil_slave_seqs.sv"
    `include "axil_slave_agent.sv"
    `include "axil_slave_agent_top.sv"

    // 6. Environment infrastructure and virtual sequences
    `include "axil_watchdog.sv"
    `include "axil_scoreboard.sv"
    `include "axil_coverage.sv"
    `include "axil_virtual_sequencer.sv"
    `include "axil_virtual_seqs.sv"
    `include "axil_tb.sv"

    // 7. Test library
    `include "axil_vtest_lib.sv"

endpackage
