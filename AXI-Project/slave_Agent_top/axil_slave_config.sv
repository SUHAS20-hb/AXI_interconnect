//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_config.sv
// Holds:       Per-slave agent configuration (VIF, delays, stuck mode, memory,
//              and separate read/write error policies).
// Why:         Central runtime control handle for reactive slave behavior (5.6).
// Connects to: tb/axil_env_config.sv, slave_Agent_top/axil_slave_agent.sv.
//------------------------------------------------------------------------------

class axil_slave_config extends uvm_object;
    `uvm_object_utils(axil_slave_config)

    int                     slave_id = 0;
    virtual axil_if         vif;
    uvm_active_passive_enum is_active = UVM_ACTIVE;

    // Ready & response delay bounds (cycles)
    int unsigned aw_ready_min   = 0;
    int unsigned aw_ready_max   = 2;
    int unsigned w_ready_min    = 0;
    int unsigned w_ready_max    = 2;
    int unsigned ar_ready_min   = 0;
    int unsigned ar_ready_max   = 2;
    int unsigned resp_delay_min = 0;
    int unsigned resp_delay_max = 2;

    // Stuck slave simulation mode for EI-C7 / stuck_slave_test
    bit          stuck_mode     = 1'b0;
    int unsigned stuck_after_n  = 0;

    // Category D slave-side protocol violation injection knob (EI-D4..D7)
    viol_type_e  inj_viol       = VIOL_NONE;

    // Separate read & write error policies and persistent backing store (D17)
    axil_err_policy   wr_err_policy;
    axil_err_policy   rd_err_policy;
    axil_slave_memory mem;

    function new(string name = "axil_slave_config");
        super.new(name);
        wr_err_policy = axil_err_policy::type_id::create("wr_err_policy");
        rd_err_policy = axil_err_policy::type_id::create("rd_err_policy");
        mem           = axil_slave_memory::type_id::create("mem");
    endfunction

    function void set_slave_id(int id);
        slave_id     = id;
        mem.slave_id = id;
    endfunction

    function void set_delay_profile(delay_profile_e prof);
        case (prof)
            DLY_NONE: begin
                aw_ready_min = 0; aw_ready_max = 0;
                w_ready_min  = 0; w_ready_max  = 0;
                ar_ready_min = 0; ar_ready_max = 0;
                resp_delay_min = 0; resp_delay_max = 0;
            end
            DLY_LIGHT: begin
                aw_ready_min = 0; aw_ready_max = 2;
                w_ready_min  = 0; w_ready_max  = 2;
                ar_ready_min = 0; ar_ready_max = 2;
                resp_delay_min = 0; resp_delay_max = 2;
            end
            DLY_HEAVY: begin
                aw_ready_min = 0; aw_ready_max = 15;
                w_ready_min  = 0; w_ready_max  = 15;
                ar_ready_min = 0; ar_ready_max = 15;
                resp_delay_min = 0; resp_delay_max = 15;
            end
            DLY_CORNER: begin
                aw_ready_min = 0; aw_ready_max = 20;
                w_ready_min  = 0; w_ready_max  = 20;
                ar_ready_min = 0; ar_ready_max = 20;
                resp_delay_min = 0; resp_delay_max = 20;
            end
            default: begin
                aw_ready_min = 0; aw_ready_max = 8;
                w_ready_min  = 0; w_ready_max  = 8;
                ar_ready_min = 0; ar_ready_max = 8;
                resp_delay_min = 0; resp_delay_max = 8;
            end
        endcase
    endfunction

endclass
