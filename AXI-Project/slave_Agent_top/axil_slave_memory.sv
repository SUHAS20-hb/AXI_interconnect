//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_memory.sv
// Holds:       Sparse 32-bit word memory model for slave agents & scoreboard shadow.
// Why:         Provides deterministic init_value(slave_id, addr) contents on first
//              read and byte-lane write updates via WSTRB (D9, D11, D12, D17).
// Connects to: slave_Agent_top/axil_slave_driver.sv, tb/axil_scoreboard.sv.
//------------------------------------------------------------------------------

class axil_slave_memory extends uvm_object;
    `uvm_object_utils(axil_slave_memory)

    int        slave_id = 0;
    bit [31:0] mem[bit [31:0]];

    function new(string name = "axil_slave_memory");
        super.new(name);
    endfunction

    function void clear();
        mem.delete();
    endfunction

    function bit [31:0] read(bit [31:0] addr);
        bit [31:0] waddr;
        waddr = word_align(addr);
        if (!mem.exists(waddr))
            mem[waddr] = init_value(slave_id, waddr);
        return mem[waddr];
    endfunction

    // Update only byte lanes where wstrb[b] == 1 (REQ-03, D11).
    function void write(bit [31:0] addr, bit [31:0] wdata, bit [3:0] wstrb);
        bit [31:0] waddr;
        bit [31:0] cur;
        waddr = word_align(addr);
        cur   = read(waddr);
        for (int b = 0; b < 4; b++) begin
            if (wstrb[b])
                cur[b*8 +: 8] = wdata[b*8 +: 8];
        end
        mem[waddr] = cur;
    endfunction

endclass
