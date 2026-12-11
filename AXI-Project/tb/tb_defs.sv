//------------------------------------------------------------------------------
// File:        tb/tb_defs.sv
// Holds:       Shared parameters, enums, delay helper, and global SVA
//              expected-failure tracking utilities.
// Why:         Single shared definitions file across write, read, slave agents,
//              scoreboard, coverage, and SVA checkers (Section 12.2, 14.3).
// Connects to: Included first in test/axil_test_pkg.sv; imported by sva/.
//------------------------------------------------------------------------------

parameter int AXIL_ADDR_W = 32;
parameter int AXIL_DATA_W = 32;
parameter int AXIL_STRB_W = 4;
parameter int NUM_SLAVES  = 3;

typedef enum bit {
    AXIL_WRITE = 1'b0,
    AXIL_READ  = 1'b1
} axil_kind_e;

typedef enum bit [1:0] {
    RESP_OKAY   = 2'b00,
    RESP_EXOKAY = 2'b01,
    RESP_SLVERR = 2'b10,
    RESP_DECERR = 2'b11
} axil_resp_e;

typedef enum int {
    TGT_S0       = 0,
    TGT_S1       = 1,
    TGT_S2       = 2,
    TGT_UNMAPPED = 3
} axil_target_e;

typedef enum int {
    AW_FIRST     = 0,
    W_FIRST      = 1,
    SIMULTANEOUS = 2
} aw_w_order_e;

typedef enum int {
    MAPPED_ANY = 0,
    S0_ONLY    = 1,
    S1_ONLY    = 2,
    S2_ONLY    = 3,
    BOUNDARY   = 4,
    UNMAPPED   = 5,
    MIXED      = 6
} addr_class_e;

typedef enum int {
    DLY_NONE   = 0,
    DLY_LIGHT  = 1,
    DLY_HEAVY  = 2,
    DLY_RANDOM = 3,
    DLY_CORNER = 4
} delay_profile_e;

typedef enum int {
    ERR_NONE         = 0,
    ERR_PROBABILITY  = 1,
    ERR_EVERY_NTH    = 2,
    ERR_ADDRESS_LIST = 3,
    ERR_ALWAYS       = 4
} err_mode_e;

typedef enum int {
    RST_IDLE         = 0,
    RST_AFTER_AW     = 1,
    RST_AFTER_W      = 2,
    RST_WAIT_B       = 3,
    RST_WAIT_R       = 4,
    RST_STALLED_RESP = 5
} reset_phase_e;

typedef enum int {
    VIOL_NONE         = 0,
    VIOL_DROP_AWVALID = 1,
    VIOL_CHG_AWADDR   = 2,
    VIOL_CHG_WDATA    = 3,
    VIOL_B_BEFORE_AWW = 4,
    VIOL_R_BEFORE_AR  = 5,
    VIOL_EXOKAY       = 6,
    VIOL_CHG_BRESP    = 7,
    VIOL_X_PAYLOAD    = 8
} viol_type_e;

// Global SVA tracking state used by Category D expected-failure validation (Section 6.4).
int unsigned g_sva_fail_cnt[string];
bit          g_sva_expected[string];
int unsigned g_sva_unexpected_cnt = 0;
bit          g_sva_liveness_en    = 1'b1;
int unsigned g_sva_liveness_max   = 64;

function automatic void sva_reset_tracker();
    g_sva_fail_cnt.delete();
    g_sva_expected.delete();
    g_sva_unexpected_cnt = 0;
endfunction

function automatic void sva_set_expected(string id, bit en = 1'b1);
    if (en)
        g_sva_expected[id] = 1'b1;
    else if (g_sva_expected.exists(id))
        g_sva_expected.delete(id);
endfunction

function automatic void sva_set_liveness(bit en, int unsigned max_cyc = 64);
    g_sva_liveness_en  = en;
    g_sva_liveness_max = max_cyc;
endfunction

// Called by SVA assert failure action blocks; suppresses UVM_ERROR when failure is expected.
function automatic void sva_record_fail(string id, string msg);
    if (!g_sva_fail_cnt.exists(id))
        g_sva_fail_cnt[id] = 0;
    g_sva_fail_cnt[id]++;

    if (g_sva_expected.exists(id) && g_sva_expected[id]) begin
        `uvm_info("SVA_EXP", $sformatf("[%s] Expected SVA trigger: %s (count=%0d)",
                                       id, msg, g_sva_fail_cnt[id]), UVM_LOW)
    end else begin
        g_sva_unexpected_cnt++;
        `uvm_error("SVA_FAIL", $sformatf("[%s] %s", id, msg))
    end
endfunction
