//------------------------------------------------------------------------------
// File:        tb/axil_addr_map.sv
// Holds:       Single source of truth for AXI4-Lite address regions (Section 4.2),
//              decode_addr(), and slave memory init_value().
// Why:         Shared by scoreboard, coverage, slave memory, and sequences so no
//              module duplicates address-decode constants (D4, Section 5.6).
// Connects to: Included after tb_defs.sv in test/axil_test_pkg.sv.
//------------------------------------------------------------------------------

localparam bit [31:0] S0_BASE            = 32'h0000_0000;
localparam bit [31:0] S0_END             = 32'h0000_0FFF;
localparam bit [31:0] S1_BASE            = 32'h0000_1000;
localparam bit [31:0] S1_END             = 32'h0000_1FFF;
localparam bit [31:0] HOLE_BASE          = 32'h0000_2000;
localparam bit [31:0] HOLE_END           = 32'h0000_3FFF;
localparam bit [31:0] S2_BASE            = 32'h0000_4000;
localparam bit [31:0] S2_END             = 32'h0000_7FFF;
localparam bit [31:0] HIGH_UNMAPPED_BASE = 32'h0000_8000;

function automatic axil_target_e decode_addr(bit [31:0] addr);
    if (addr >= S0_BASE && addr <= S0_END)
        return TGT_S0;
    else if (addr >= S1_BASE && addr <= S1_END)
        return TGT_S1;
    else if (addr >= S2_BASE && addr <= S2_END)
        return TGT_S2;
    else
        return TGT_UNMAPPED;
endfunction

// Normalize to 32-bit word address (D12).
function automatic bit [31:0] word_align(bit [31:0] addr);
    return {addr[31:2], 2'b00};
endfunction

// Deterministic initial content encoding slave_id in top nibble (Section 5.6).
// Bit 0 is odd for aligned words so stuck-at-0 faults on RDATA[0] (BUG-14) stand out.
function automatic bit [31:0] init_value(int slave_id, bit [31:0] addr);
    bit [31:0] waddr;
    waddr = word_align(addr);
    return (((32'(slave_id) + 32'hA) << 28) | (waddr & 32'h0FFF_FFFC)) ^ 32'h05A5_0001;
endfunction
