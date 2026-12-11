//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_slave_xtn.sv
// Holds:       Observed slave-port transaction item (read or write).
// Why:         Captures what the DUT forwarded to a slave port and what the
//              slave returned, for scoreboard and coverage checks (5.3, 5.7).
// Connects to: slave_Agent_top/axil_slave_monitor.sv, tb/axil_scoreboard.sv.
//------------------------------------------------------------------------------

class axil_slave_xtn extends uvm_sequence_item;
    `uvm_object_utils(axil_slave_xtn)

    int          slave_id;
    axil_kind_e  kind;
    bit [31:0]   addr;
    bit [2:0]    prot;
    bit [31:0]   wdata;
    bit [3:0]    wstrb;
    axil_resp_e  resp;
    bit [31:0]   rdata;
    int unsigned resp_delay;
    bit          aborted;
    bit          aw_seen;
    bit          w_seen;

    // Optional policy-update fields when used by axil_slave_seqs
    err_mode_e   err_mode = ERR_NONE;
    bit          apply_cfg = 1'b0;

    function new(string name = "axil_slave_xtn");
        super.new(name);
    endfunction

    function void do_copy(uvm_object rhs);
        axil_slave_xtn rhs_xtn;
        super.do_copy(rhs);
        if (!$cast(rhs_xtn, rhs))
            `uvm_fatal("CAST", "Failed cast in axil_slave_xtn::do_copy")
        slave_id   = rhs_xtn.slave_id;
        kind       = rhs_xtn.kind;
        addr       = rhs_xtn.addr;
        prot       = rhs_xtn.prot;
        wdata      = rhs_xtn.wdata;
        wstrb      = rhs_xtn.wstrb;
        resp       = rhs_xtn.resp;
        rdata      = rhs_xtn.rdata;
        resp_delay = rhs_xtn.resp_delay;
        aborted    = rhs_xtn.aborted;
        aw_seen    = rhs_xtn.aw_seen;
        w_seen     = rhs_xtn.w_seen;
    endfunction

    function string convert2string();
        if (kind == AXIL_WRITE) begin
            return $sformatf("SLV%0d WR addr=0x%08h data=0x%08h strb=%b prot=%0d resp=%s dly=%0d aborted=%0b",
                             slave_id, addr, wdata, wstrb, prot, resp.name(), resp_delay, aborted);
        end else begin
            return $sformatf("SLV%0d RD addr=0x%08h prot=%0d rdata=0x%08h resp=%s dly=%0d aborted=%0b",
                             slave_id, addr, prot, rdata, resp.name(), resp_delay, aborted);
        end
    endfunction

endclass
