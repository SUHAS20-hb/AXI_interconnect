//------------------------------------------------------------------------------
// File:        slave_Agent_top/axil_err_policy.sv
// Holds:       Programmable error-injection policy for reactive slave agents.
// Why:         Controls when a slave responds OKAY vs SLVERR across five modes
//              (NONE, PROBABILITY, EVERY_NTH, ADDRESS_LIST, ALWAYS) (Section 5.6).
// Connects to: slave_Agent_top/axil_slave_config.sv, axil_slave_driver.sv.
//------------------------------------------------------------------------------

class axil_err_policy extends uvm_object;
    `uvm_object_utils(axil_err_policy)

    err_mode_e   mode       = ERR_NONE;
    int unsigned prob_pct   = 0;        // 0..100 for ERR_PROBABILITY
    int unsigned every_n    = 1;        // >=1 for ERR_EVERY_NTH
    bit [31:0]   addr_list[$];          // Word-aligned addresses for ERR_ADDRESS_LIST
    int unsigned txn_count  = 0;

    function new(string name = "axil_err_policy");
        super.new(name);
    endfunction

    function void reset_count();
        txn_count = 0;
    endfunction

    function void set_none();
        mode      = ERR_NONE;
        txn_count = 0;
    endfunction

    function void set_probability(int unsigned pct);
        mode      = ERR_PROBABILITY;
        prob_pct  = (pct > 100) ? 100 : pct;
        txn_count = 0;
    endfunction

    function void set_every_nth(int unsigned n);
        mode      = ERR_EVERY_NTH;
        every_n   = (n == 0) ? 1 : n;
        txn_count = 0;
    endfunction

    function void set_address_list(bit [31:0] addrs[]);
        mode = ERR_ADDRESS_LIST;
        addr_list.delete();
        foreach (addrs[i])
            addr_list.push_back(word_align(addrs[i]));
        txn_count = 0;
    endfunction

    function void set_always();
        mode      = ERR_ALWAYS;
        txn_count = 0;
    endfunction

    // Decide response for one incoming slave request at addr.
    function axil_resp_e decide_resp(bit [31:0] addr);
        bit [31:0] waddr;
        txn_count++;
        waddr = word_align(addr);

        case (mode)
            ERR_NONE: return RESP_OKAY;
            ERR_ALWAYS: return RESP_SLVERR;
            ERR_PROBABILITY: begin
                if ($urandom_range(1, 100) <= prob_pct)
                    return RESP_SLVERR;
                return RESP_OKAY;
            end
            ERR_EVERY_NTH: begin
                if ((txn_count % every_n) == 0)
                    return RESP_SLVERR;
                return RESP_OKAY;
            end
            ERR_ADDRESS_LIST: begin
                foreach (addr_list[i]) begin
                    if (addr_list[i] == waddr)
                        return RESP_SLVERR;
                end
                return RESP_OKAY;
            end
            default: return RESP_OKAY;
        endcase
    endfunction

endclass
