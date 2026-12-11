# AXI4-Lite Interconnect Verification Environment with Error Injection

**UVM / SystemVerilog design-verification portfolio project: project brief and design document**

> This file is the single source of truth for the project. It contains no testbench code, only specs, tables, diagrams and pseudocode. Every design decision is in Section 3, every requirement has an ID (REQ-xx), and every test, assertion and coverage item traces back to a requirement.
>
> **Revision 2:** the file structure and agent split now follow the Maven Silicon RAM TB layout (Figure 3.7): separate write and read agents, `agent_top` wrapper folders, and `test` and `tb` folders (Section 12). Coding rules for all code, human or agent, are in Section 14.3.

---

## 0. How to use this document

1. Read Sections 1 to 4 and **freeze the decisions in Section 3** before writing any code.
2. Confirm every protocol rule against the official spec (ARM IHI 0022, AMBA AXI and ACE Protocol Specification, the AXI4-Lite section). Where this document and the spec disagree, the spec wins and you update this document.
3. Work milestone by milestone (Section 13). Do not start a milestone until the previous exit criteria are met.
4. Keep a `docs/decisions.md` log. Any change to a frozen decision gets a dated entry.
5. Report only numbers you have measured (coverage, bugs, seeds). Never pre-fill results.
6. All code, whether you or an agent writes it, follows Section 14.3: keep it simple, write code only where necessary, and explain it in comments.

---

## 1. Project summary

### 1.1 Objective

Build a reusable, constrained-random, coverage-driven UVM environment that verifies an AXI4-Lite 1-master to N-slave interconnect against a written specification. The environment must:

- check correctness with a self-checking scoreboard and protocol assertions,
- stress the DUT with **systematic error injection** (response errors, handshake and timing stress, reset disruption, protocol violations to validate your own checkers),
- close functional coverage with documented analysis,
- prove it finds bugs by running against a set of **deliberately injected DUT bugs**,
- run from a scripted multi-seed regression.

### 1.2 What this project demonstrates

| Skill hiring teams look for | Where it appears here |
|---|---|
| UVM environment from scratch (agents, sequences, scoreboard, env, tests) | Sections 5, 9 |
| Constrained-random and directed testing | Sections 5.4, 9 |
| SystemVerilog Assertions | Section 7 |
| Functional coverage and closure analysis | Section 8 |
| Bus protocol understanding (AMBA) | Sections 4, 5, 6 |
| Written verification plan and traceability | Sections 3, 4, 9 |
| Scripting and regression | Section 11 |
| Debug and bug-finding evidence | Section 10 |

### 1.3 Non-goals

- Not a full SoC. One master, three slaves plus a built-in default (decode error) slave.
- Not AXI4 full (no bursts, IDs, exclusive access, QoS, cache, region).
- Not a DUT design project. The DUT is deliberately small or borrowed; the testbench is the deliverable.
- Not formal verification (optional stretch only).

---

## 2. Scope and configurations

| Config | Description | Status |
|---|---|---|
| **A (core)** | DUT = AXI4-Lite interconnect (1 master port, 3 slave ports, internal default slave). Master side driven by active write and read master agents. Each slave port connected to a reactive **UVM slave agent** with a memory model and programmable error behavior. | Required |
| **B (extension)** | Replace one slave agent with a small register-slave RTL block (RW, RO, W1C, reserved registers that return SLVERR) and add a UVM register model (RAL) with adapter and predictor. | Stretch |
| **C (extension)** | Interconnect timeout (stuck slave returns an error), multiple outstanding transactions, or a second master with arbitration. | Stretch |

Finish Config A completely before touching B or C. A finished Config A is a defensible project on its own.

### 2.1 DUT source options

| Option | Pros | Cons |
|---|---|---|
| Open-source AXI4-Lite interconnect (for example the interconnect modules in `alexforencich/verilog-axi` or the crossbar in `ZipCPU/wb2axip`; check the current repo, licence and parameters before use) | Independent DUT is stronger evidence; less time on RTL | Must adapt to your address map; need to read and understand it for bug injection |
| Write a minimal interconnect yourself | Full control; easy to add bug switches | Verifying your own RTL is weaker evidence; say so in the README |

Whichever you pick, the DUT is not the deliverable. Timebox it.

---

## 3. Decisions to freeze before coding

Record the final choice for each in `docs/spec.md`. The "default" column is a sensible starting point.

| # | Decision | Recommended default | Reason |
|---|---|---|---|
| D1 | Data width | 32 bits | Keeps WSTRB at 4 bits; easy to read in waves |
| D2 | Address width | 32 bits | Standard |
| D3 | Slave count | 3 mapped slaves + internal default slave | Enough for routing, holes and boundaries |
| D4 | Address map | See 4.2 (with an unmapped hole) | Tests decode edges and DECERR |
| D5 | Outstanding transactions | 1 write and 1 read in flight at a time (read and write paths independent) | Simple to model; concurrency still tested |
| D6 | Address forwarded to slaves | Unmodified (full address) | Simplifies checking |
| D7 | Unmapped write behavior | Accept AW and W, drop data, return BRESP = DECERR | Avoids hangs; testable |
| D8 | Unmapped read behavior | Return RRESP = DECERR, RDATA = 0 | Deterministic |
| D9 | Slave behavior on error write | Slave model does **not** update memory when it returns SLVERR | Makes shadow memory rule simple |
| D10 | RDATA on an error read | Don't-care; scoreboard does not compare | Matches how the spec treats data on errors; confirm in spec |
| D11 | WSTRB = 0000 | Legal; slave model updates nothing and returns OKAY | Confirm against spec and document |
| D12 | Unaligned addresses | Default sequences use word-aligned addresses; unaligned only in a dedicated test with documented DUT behavior | Avoids undefined behavior in random tests |
| D13 | Reset | Single synchronous active-low reset (`ARESETn`) | Standard |
| D14 | Timeout | Not in DUT core; TB watchdog only (timeout in Config C) | Scope control |
| D15 | Same-address concurrent read and write | Sequences avoid it; scoreboard does not check data for such overlaps | Order is not defined between independent read and write paths |
| D16 | Simulator and UVM version | UVM 1.2 on a UVM-capable simulator that supports SVA and covergroups | Confirm it runs a hello-world UVM test before anything else |
| D17 | Slave memory contents on reset | TB slave memories persist across reset | Backing store is not part of the DUT |

---

## 4. DUT specification

### 4.1 Block diagram

```
                       +---------------------------------------------+
                       |         AXI4-Lite INTERCONNECT (DUT)        |
  AXI-Lite master      |                                             |      AXI-Lite slave ports
  port (from TB)       |  +---------+     +------------------------+ |
 ===================== |  | Address |---->| Write path:            | |====> S0  0x0000_0000 .. 0x0000_0FFF
  AW, W, B, AR, R      |  | decode  |     | AW/W routing, B return | |====> S1  0x0000_1000 .. 0x0000_1FFF
                       |  +---------+     +------------------------+ |====> S2  0x0000_4000 .. 0x0000_7FFF
                       |       |          +------------------------+ |
                       |       +--------->| Read path:             | |
                       |                  | AR routing, R return   | |
                       |                  +------------------------+ |
                       |  +---------------------------------------+  |
                       |  | Default slave: DECERR for unmapped    |  |
                       |  +---------------------------------------+  |
                       +---------------------------------------------+
```

### 4.2 Address map (proposed)

| Region | Base | End | Size | Target |
|---|---|---|---|---|
| S0 | `0x0000_0000` | `0x0000_0FFF` | 4 KB | Slave 0 |
| S1 | `0x0000_1000` | `0x0000_1FFF` | 4 KB | Slave 1 |
| (hole) | `0x0000_2000` | `0x0000_3FFF` | 8 KB | Unmapped, DECERR |
| S2 | `0x0000_4000` | `0x0000_7FFF` | 16 KB | Slave 2 |
| (rest) | `0x0000_8000` | `0xFFFF_FFFF` | | Unmapped, DECERR |

Regions are different sizes on purpose, and there is a hole between S1 and S2, so decode logic is tested at both edges of every region.

### 4.3 Interface signals (AXI4-Lite, 32-bit)

| Channel | Signal | Driven by | Notes |
|---|---|---|---|
| Global | `ACLK`, `ARESETn` | TB | Single clock, active-low reset |
| Write address (AW) | `AWADDR[31:0]`, `AWPROT[2:0]`, `AWVALID`, `AWREADY` | Master (VALID, ADDR, PROT); slave (READY) | |
| Write data (W) | `WDATA[31:0]`, `WSTRB[3:0]`, `WVALID`, `WREADY` | Master (VALID, DATA, STRB); slave (READY) | |
| Write response (B) | `BRESP[1:0]`, `BVALID`, `BREADY` | Slave (VALID, RESP); master (READY) | |
| Read address (AR) | `ARADDR[31:0]`, `ARPROT[2:0]`, `ARVALID`, `ARREADY` | Master (VALID, ADDR, PROT); slave (READY) | |
| Read data (R) | `RDATA[31:0]`, `RRESP[1:0]`, `RVALID`, `RREADY` | Slave (VALID, DATA, RESP); master (READY) | |

Response encodings used in this project: OKAY = `2'b00`, SLVERR = `2'b10`, DECERR = `2'b11`. EXOKAY (`2'b01`) is not supported in AXI4-Lite and must never appear. Confirm in the spec.

The interconnect presents a slave interface to the TB write and read master agents and a master interface to each TB slave agent. Role names in this document are from the TB's point of view: the **write and read master agents** drive the DUT's slave interface, and each **slave agent** is attached to one of the DUT's master interfaces.

### 4.4 Requirements (traceability anchors)

| ID | Requirement |
|---|---|
| REQ-01 | After reset deassertion the DUT drives no VALID (BVALID, RVALID towards the master; AWVALID, WVALID, ARVALID towards slaves) until a transaction is accepted. |
| REQ-02 | A transaction whose address lies in region *i* is forwarded only to slave port *i*. |
| REQ-03 | For writes, AWADDR, AWPROT, WDATA and WSTRB are forwarded to the selected slave unmodified. |
| REQ-04 | For reads, ARADDR and ARPROT are forwarded unmodified; RDATA and RRESP are returned to the master unmodified. |
| REQ-05 | BRESP from the selected slave (OKAY or SLVERR) is returned to the master unmodified. |
| REQ-06 | Unmapped write: the DUT accepts AW and W, returns BRESP = DECERR, and shows no activity on any slave port. |
| REQ-07 | Unmapped read: the DUT returns RRESP = DECERR with no activity on any slave port. |
| REQ-08 | AW and W may arrive in any order or simultaneously; the write completes correctly in all cases. |
| REQ-09 | On every channel the DUT drives, VALID and payload remain stable until the handshake completes, under arbitrary READY delays. |
| REQ-10 | A read and a write in flight at the same time both complete correctly without deadlock. |
| REQ-11 | Back-to-back transactions with zero idle cycles complete correctly. |
| REQ-12 | Exactly one B response per write and one R response per read; no spurious responses. |
| REQ-13 | Slave ports not selected by the current transaction show no VALID activity. |
| REQ-14 | Reset asserted at any point returns the DUT to idle; the first transaction after reset behaves correctly. |
| REQ-15 | No X or Z on control signals, and none on payload while the matching VALID is high. |
| REQ-16 | Every accepted transaction completes, provided the selected slave responds within its latency bound. |
| REQ-17 (stretch) | A slave that never responds causes an error response after a configured timeout. |

---

## 5. Verification architecture

### 5.1 Environment diagram

```
+------------------------------ uvm_test (axil_vtest_lib) -------------------------------+
|  tests configure: traffic mix, backpressure profile, error policies, resets             |
+-------------------------------------+---------------------------------------------------+
                                      |
+-------------------------------------v---------------------------------------------------+
|                                  env (axil_tb)                                           |
|                                                                                          |
|  +------------------+   +------------------+     virtual sequencer                       |
|  | wr_Agent_top     |   | rd_Agent_top     |     (handles to wr sqr, rd sqr,             |
|  |  write agent     |   |  read agent      |      slave configs, reset ctrl)             |
|  |  AW, W, B        |   |  AR, R           |                                             |
|  |  sqr, drv, mon   |   |  sqr, drv, mon   |                                             |
|  +--------+---------+   +--------+---------+                                             |
|           | write txn            | read txn                                              |
|           v                      v                                                       |
|  +----------------------------------------------------+                                  |
|  | Scoreboard (axil_scoreboard)                       |<------ slave txns (S0, S1, S2)   |
|  |  decode model, routing and integrity checks,       |                                  |
|  |  response checks, shadow memory per slave          |                                  |
|  +----------------------------------------------------+                                  |
|                                                                                          |
|  +------------------------- slave_Agent_top ---------------------------+                 |
|  |  slave agent 0        slave agent 1        slave agent 2            |                 |
|  |  (reactive: monitor, response driver, memory model, error policy)   |                 |
|  +---------------------------------------------------------------------+                 |
|                                                                                          |
|  Coverage collector (axil_coverage): subscribes to all monitors                          |
|  Reset controller (axil_reset_ctrl) and watchdog (axil_watchdog)                         |
+--------+-------------------------+----------------------------+--------------------------+
         |                         |                            |
   axil_if (master side)     axil_if (S0, S1, S2)         clock and reset
         |                         |                            |
   +-----v-------------------------v----------------------------v-----+
   |                DUT: AXI4-Lite interconnect (rtl)                   |
   +--------------------------------------------------------------------+
   SVA checker modules (sva/) are BOUND to the master-side interface and to each slave-side interface.
```

Both master-side agents connect to the **same master-side interface instance**. The write agent drives AW, W and BREADY; the read agent drives AR and RREADY. Each driver drives only its own signals, so there is no multiple-driver conflict, and each monitor samples its own channels. Because the two agents are independent, a read and a write can be in flight together (REQ-10) simply by running a write sequence and a read sequence in parallel from a virtual sequence.

### 5.2 Component responsibilities

| Component (file) | Responsibility |
|---|---|
| `axil_if` (`rtl/axil_if.sv`) | Interface with clocking blocks for driver and monitor and a modport per role. One master-side instance, three slave-side instances. |
| `axil_write_xtn`, `axil_read_xtn`, `axil_slave_xtn` | Transaction items (see 5.3). |
| Write agent (`wr_Agent_top/`) | Active agent for AW, W, B: sequencer, driver, monitor, config. |
| Read agent (`rd_Agent_top/`) | Active agent for AR, R: sequencer, driver, monitor, config. |
| Slave agents (`slave_Agent_top/`) | Reactive agent, one per slave port, with memory model and error policy. `axil_slave_agent_top` builds all three. |
| `axil_slave_memory` | Sparse memory model per slave; initial content from `init_value(slave_id, addr)`. |
| `axil_err_policy` | Error policy object (NONE, PROBABILITY, EVERY_NTH, ADDRESS_LIST, ALWAYS), separate for read and write. |
| `axil_scoreboard` | Reference model and checkers (see 5.8). |
| `axil_coverage` | Covergroups (Section 8). |
| `axil_reset_ctrl` | Applies the initial reset and mid-flight resets on request from a virtual sequence. |
| `axil_watchdog` | Detects no-progress (hangs) with a configurable limit; can be relaxed for slow or stuck-slave tests. |
| `axil_tb` | The environment: builds and connects agents, scoreboard, coverage, virtual sequencer. |
| `axil_env_config` | Holds the agent configs and environment-wide knobs. |
| `axil_virtual_sequencer`, `axil_virtual_seqs` | Coordinate write traffic, read traffic, slave error policies and reset events. |
| `tb_defs`, `axil_addr_map` | Enums, constants, the address map, decode function and the shared `init_value` function. |
| `axil_test_pkg`, `axil_vtest_lib` | Package that includes every file in dependency order; library of all tests. |
| SVA bind modules (`sva/`) | Protocol and DUT-specific assertions (Section 7). |

### 5.3 Transaction items

There is no shared base class; common enums live in `tb_defs` (simple code rule, Section 14.3). The scoreboard knows whether an item is a read or a write from the stream it arrived on.

**`axil_write_xtn` (write agent)**

| Field | Kind | Notes |
|---|---|---|
| `addr` | rand | Constrained by an address-class knob (see 5.4) |
| `wdata` | rand | |
| `wstrb` | rand | Weighted toward 1111 with all other patterns reachable |
| `prot` | rand | 3 bits, passed through |
| `aw_w_order` | rand | AW_FIRST, W_FIRST, SIMULTANEOUS |
| `aw_delay`, `w_delay` | rand | Cycles before asserting AWVALID and WVALID |
| `b_ready_delay` | rand | Cycles before asserting BREADY |
| `bresp` | observed | Filled by the monitor |
| Timestamps | observed | AW, W and B handshake times; used for ordering and delay coverage |

**`axil_read_xtn` (read agent)**

| Field | Kind | Notes |
|---|---|---|
| `addr` | rand | Same address-class knob |
| `prot` | rand | |
| `ar_delay` | rand | Cycles before asserting ARVALID |
| `r_ready_delay` | rand | Cycles before asserting RREADY |
| `rdata`, `rresp` | observed | Filled by the monitor |
| Timestamps | observed | AR and R handshake times |

**`axil_slave_xtn` (slave agent monitor)**

| Field | Kind | Notes |
|---|---|---|
| `kind` | observed | READ or WRITE (the slave agent handles both) |
| `addr`, `prot` | observed | As seen on the slave port |
| `wdata`, `wstrb` | observed | Writes only |
| `resp`, `rdata` | observed | What the slave returned |
| `resp_delay` | observed | Cycles the slave waited before responding |

### 5.4 Constraints and knobs (described, not coded)

- **Address class knob:** `MAPPED_ANY`, `S0_ONLY`, `S1_ONLY`, `S2_ONLY`, `BOUNDARY` (first and last word of each region, plus the word just outside), `UNMAPPED`, `MIXED` (weighted).
- **Alignment:** word-aligned by default (D12).
- **WSTRB distribution:** heavy weight on 1111; non-trivial weight on single-lane, half-word, non-contiguous (1010, 0101), and 0000.
- **Delay profile knob:** `NONE`, `LIGHT` (0 to 2), `HEAVY` (0 to 20+), `RANDOM`, and `CORNER` (0 or max only).
- **Concurrency avoidance:** when read and write are issued concurrently, constrain addresses to differ (D15).

### 5.5 Master agent behavior (pseudocode)

The write driver and the read driver are independent. Each runs its own loop.

```text
write driver main loop:
  loop forever:
    txn = get_next_item()
    if reset is active: wait for reset release
    case txn.aw_w_order:
      AW_FIRST:      start aw_thread; after the AW handshake start w_thread
      W_FIRST:       start w_thread;  after the W handshake start aw_thread
      SIMULTANEOUS:  start aw_thread and w_thread together
    aw_thread: wait txn.aw_delay; drive AWVALID with addr and prot; hold until AWREADY
    w_thread:  wait txn.w_delay;  drive WVALID with data and strb;  hold until WREADY
    join both threads
    wait for BVALID; wait txn.b_ready_delay; assert BREADY for one handshake
    item_done()
  on reset assertion at any time: drop AWVALID and WVALID, abort the current item, flag it aborted

read driver main loop:
  loop forever:
    txn = get_next_item()
    if reset is active: wait for reset release
    wait txn.ar_delay; drive ARVALID with addr and prot; hold until ARREADY
    wait for RVALID; wait txn.r_ready_delay; assert RREADY for one handshake
    item_done()
  on reset assertion at any time: drop ARVALID, abort the current item, flag it aborted
```

To issue a read and a write at the same time, a virtual sequence starts a write sequence on the write sequencer and a read sequence on the read sequencer in parallel (REQ-10). Keep their addresses different (D15).

### 5.6 Slave agent behavior (pseudocode)

```text
response driver per slave port:
  write path:
    accept AW after random aw_ready_delay (cfg range)
    accept W  after random w_ready_delay  (cfg range)   // either order, independent
    when both received:
        decide resp using error_policy.write
        if resp == OKAY: memory.update(addr, wdata, wstrb)
        wait resp_delay (cfg range)
        drive BVALID with resp until BREADY
  read path:
    accept AR after random ar_ready_delay
    decide resp using error_policy.read
    data = memory.read(addr)   // memory initialised with init_value(slave_id, addr)
    wait resp_delay
    drive RVALID with data and resp until RREADY
  stuck mode: after N transactions never assert response VALID (for watchdog tests)
```

**Memory initialisation trick:** initialise each slave's memory as a function of `(slave_id, address)`. A misrouted read then returns data that visibly belongs to the wrong slave, which makes routing bugs easy to spot in waves and in the scoreboard.

**Error policy object (per slave, separate for read and write):** `NONE`, `PROBABILITY(p)`, `ADDRESS_LIST`, `EVERY_NTH(n)`, `ALWAYS`. Tests and virtual sequences can change policies at run time.

### 5.7 Monitor behavior

- Passive; samples through the monitor clocking block.
- **Write monitor** (write agent): rebuilds one `axil_write_xtn` per write and publishes it at the B handshake. Records which of AW or W was accepted first and every channel delay.
- **Read monitor** (read agent): rebuilds one `axil_read_xtn` per read and publishes it at the R handshake.
- **Slave monitor** (each slave agent): rebuilds one `axil_slave_xtn` per transaction seen on its slave port.
- All monitors flag a transaction as aborted if reset interrupts it.
- All monitors publish to the scoreboard and the coverage collector.

### 5.8 Scoreboard (pseudocode)

```text
state:
  master_q               : pending master-side completed txns
  slave_q[0..2]          : completed slave-side txns, per port
  shadow[0..2]           : shadow memory per slave (independent of slave agent memory)
  unknown_addrs[0..2]    : addresses whose value is uncertain after an aborted write

on master_txn(m):          // from the write or read monitor, after the B or R handshake; m.resp means bresp (write) or rresp (read)
  push m to master_q; try_match()

on slave_txn(i, s):
  push s to slave_q[i]; try_match()

try_match():
  for each m in master_q:
    exp = decode(m.addr)
    if exp == UNMAPPED:
        check m.resp == DECERR                              // REQ-06, REQ-07
        check no slave_q[*] contains a txn matching m        // REQ-02, REQ-13
        retire m
    else:
        s = find in slave_q[exp] matching (kind, addr, wdata, wstrb, prot)   // REQ-02, REQ-03
        if s not found:
            if found in slave_q[other port]: ERROR misrouted
            else: keep m pending (slave txn may arrive later); timeout via watchdog
        else:
            check m.resp == s.resp                          // REQ-05
            if m.kind == WRITE and s.resp == OKAY:
                shadow[exp].update(addr, wdata, wstrb); clear unknown flag for written bytes
            if m.kind == READ and s.resp == OKAY:
                check m.rdata == s.rdata                    // REQ-04
                if addr not in unknown_addrs: check m.rdata == shadow[exp].read(addr)
            retire m and s

on reset assertion:
    for each in-flight write whose B was not observed: mark its addresses unknown
    flush master_q and slave_q; discard partial matches

end_of_test:
    any leftover entry in master_q or slave_q is an ERROR   // spurious or lost transactions (REQ-12, REQ-13)
```

Matching is queue-based because the master-side and slave-side completions can be observed in either order.

### 5.9 Reset handling

Reset in the middle of a transaction is one of the hardest parts of the project. Decide and document:

- The driver aborts its current item and reports it as aborted; the sequence continues cleanly after reset.
- Monitors discard partial transactions.
- The scoreboard flushes and marks uncertain addresses (5.8).
- Assertions that assume "no reset" use a disable condition on reset.

### 5.10 Virtual sequences

Virtual sequences coordinate: set slave error policies, set backpressure profiles, start master traffic, trigger a reset at a chosen transaction phase (AW sent, W sent, waiting for B, waiting for R), and wait for completion.

---

## 6. Error injection matrix

Four categories. Be ready to say which one each result belongs to.

### 6.1 Category A: response errors

| ID | Injection | Where | Expected DUT behavior | Checked by | Test |
|---|---|---|---|---|---|
| EI-A1 | Slave returns SLVERR on a write | Slave agent policy | BRESP = SLVERR at master; shadow memory not updated | Scoreboard | `slverr_wr_test` |
| EI-A2 | Slave returns SLVERR on a read | Slave agent policy | RRESP = SLVERR at master | Scoreboard | `slverr_rd_test` |
| EI-A3 | Write to unmapped address | Master stimulus | BRESP = DECERR; no slave activity | Scoreboard, isolation SVA | `decerr_test` |
| EI-A4 | Read from unmapped address | Master stimulus | RRESP = DECERR | Scoreboard | `decerr_test` |
| EI-A5 | Addresses at region edges and just outside | Master stimulus | Correct decode at boundaries | Scoreboard, coverage | `boundary_test` |
| EI-A6 | Error on one slave while others respond OKAY, back to back | Both | No cross-talk of response between slaves | Scoreboard | `mixed_resp_test` |

### 6.2 Category B: handshake and timing stress

| ID | Injection | Expected | Checked by | Test |
|---|---|---|---|---|
| EI-B1 | Random delays on AWREADY, WREADY, ARREADY (slave side) | Transactions complete; DUT holds VALID stable | SVA stability, scoreboard | `backpressure_test` |
| EI-B2 | Random delays on BREADY and RREADY (master side) | DUT holds BVALID/RVALID and payload | SVA stability | `backpressure_test` |
| EI-B3 | AW before W, W before AW, simultaneous | Same final result in all orderings | Scoreboard | `order_test` |
| EI-B4 | Zero-gap back-to-back transactions | All complete correctly | Scoreboard | `b2b_test` |
| EI-B5 | Simultaneous read and write | Both complete; no deadlock | Scoreboard, watchdog | `concurrent_test` |
| EI-B6 | Slow slave (large response delay) | Completes within bound | Watchdog, liveness SVA | `slow_slave_test` |
| EI-B7 | All delay corner values (0 and max) on every channel | No hang or corruption | Scoreboard | `corner_delay_test` |

### 6.3 Category C: disruptive conditions

| ID | Injection | Expected | Checked by | Test |
|---|---|---|---|---|
| EI-C1 | Reset after AW accepted, before W | DUT returns to idle; next txn correct | Reset SVA, scoreboard | `reset_midflight_test` |
| EI-C2 | Reset after W accepted, before B | Same | Same | `reset_midflight_test` |
| EI-C3 | Reset while waiting for R | Same | Same | `reset_midflight_test` |
| EI-C4 | Reset during a stalled response (BREADY low) | Same | Same | `reset_midflight_test` |
| EI-C5 | Partial and zero WSTRB patterns | Byte lanes updated exactly per WSTRB | Scoreboard shadow | `strobe_test` |
| EI-C6 | Unaligned addresses (dedicated test, D12) | Behavior matches documented DUT choice | Scoreboard | `unaligned_test` |
| EI-C7 | Stuck slave (never responds) | Config A: watchdog fires as expected. Config C: DUT times out. | Watchdog or timeout SVA | `stuck_slave_test` |
| EI-C8 | All PROT values | Passed through unchanged | Scoreboard | `prot_test` |

### 6.4 Category D: protocol-violation injection (validates your own checkers)

Here the stimulus deliberately breaks protocol rules, and the goal is to prove that **your assertions catch it**. The DUT's behavior under illegal input is not the thing being judged.

| ID | Violation driven | Assertion expected to fire |
|---|---|---|
| EI-D1 | Master drops AWVALID before AWREADY | AW stability |
| EI-D2 | Master changes AWADDR while stalled | AW payload stability |
| EI-D3 | Master changes WDATA or WSTRB while stalled | W payload stability |
| EI-D4 | Slave model asserts BVALID before W accepted | B-before-W-and-AW |
| EI-D5 | Slave model asserts RVALID before AR accepted | R-before-AR |
| EI-D6 | Slave model returns EXOKAY | No-EXOKAY |
| EI-D7 | Slave model changes BRESP while BREADY low | B payload stability |
| EI-D8 | X driven on a payload bit while VALID high | No-X check |

**Expected-failure mechanism:** the test declares which assertion IDs it expects. The environment passes the test only if each expected assertion fired at least once and no unexpected assertion fired. Decide how you will do this (assertion fail actions that increment named counters is one approach) and write it in `docs/spec.md`.

---

## 7. Assertion plan (SVA)

Write one **protocol checker module** parameterised by role (master side or slave side) and bind it to the master-side interface and to each slave-side interface, plus a small **DUT-specific checker** for routing rules. Use disable-on-reset throughout.

| ID | Property in plain English | Applies to | Type | Req |
|---|---|---|---|---|
| A01 | During and just after reset, VALID outputs are low | Both sides | assert | REQ-01 |
| A02 | AWVALID, once high, stays high until AWREADY | Master-driven | assert | REQ-09 |
| A03 | AWADDR and AWPROT stay stable while AWVALID and not AWREADY | Master-driven | assert | REQ-09 |
| A04 | WVALID holds until WREADY; WDATA and WSTRB stable while stalled | Master-driven | assert | REQ-09 |
| A05 | ARVALID holds until ARREADY; ARADDR and ARPROT stable while stalled | Master-driven | assert | REQ-09 |
| A06 | BVALID holds until BREADY; BRESP stable while stalled | Slave-driven | assert | REQ-09 |
| A07 | RVALID holds until RREADY; RDATA and RRESP stable while stalled | Slave-driven | assert | REQ-09 |
| A08 | BRESP and RRESP are never EXOKAY | Slave-driven | assert | Spec |
| A09 | BVALID not asserted until both the AW and W handshakes of that write have completed | Slave-driven | assert | REQ-12 |
| A10 | RVALID not asserted until the AR handshake has completed | Slave-driven | assert | REQ-12 |
| A11 | Number of B responses never exceeds completed AW and W pairs; same for R versus AR | Slave-driven | assert | REQ-12 |
| A12 | No X or Z on VALID and READY; none on payload while VALID is high | All | assert | REQ-15 |
| A13 | Forwarded address on slave port *i* lies inside region *i* | DUT-specific | assert | REQ-02 |
| A14 | Slave port *i* shows no VALID when no transaction targets it | DUT-specific | assert | REQ-13 |
| A15 | Bounded liveness: AW and W handshakes are followed by BVALID within N cycles (N configurable; relaxed or disabled for slow and stuck tests) | Master side | assert | REQ-16 |
| A16 | Bounded liveness for reads | Master side | assert | REQ-16 |
| C01 | Cover: zero-delay handshake on each channel | All | cover | |
| C02 | Cover: maximum-delay handshake on each channel | All | cover | |
| C03 | Cover: AW and W accepted in the same cycle | Master side | cover | REQ-08 |
| C04 | Cover: AW and AR accepted in the same cycle | Master side | cover | REQ-10 |
| C05 | Cover: back-to-back transactions with zero idle cycles | Master side | cover | REQ-11 |
| C06 | Cover: reset asserted while each channel's VALID is high | Master side | cover | REQ-14 |

Check each assertion against the spec wording while writing it. Include at least a note in the test plan on which injected bug each assertion caught.

---

## 8. Functional coverage plan

Coverage is sampled from the monitors. Keep covergroups small and readable; explain every `ignore_bins` and `illegal_bins` entry in `docs/coverage_plan.md`.

| Covergroup | Coverpoints and crosses | Notes |
|---|---|---|
| `cg_txn` | kind × target (S0, S1, S2, UNMAPPED) × resp (OKAY, SLVERR, DECERR) | Impossible combinations (for example DECERR on a mapped target, OKAY on unmapped) as `illegal_bins` |
| `cg_addr` | Region first word, region last word, one below, one above, mid-region, hole, top of address space | Per region and per kind |
| `cg_strobe` | WSTRB patterns (0000, 1111, each single lane, each half, 1010, 0101, other) × target | Writes only |
| `cg_order` | aw_w_order × kind × backpressure profile | |
| `cg_delay` | Delay bins per channel (0, 1, 2 to 4, 5 to 16, above 16) | AW, W, AR, B-ready, R-ready, slave response delay |
| `cg_b2b` | Previous and next transaction pair: (W,W), (W,R), (R,W), (R,R) × same-slave or different-slave | Zero-gap bin included |
| `cg_concurrent` | Read and write in flight simultaneously × same-slave or different-slave | Needs write and read sequences running in parallel |
| `cg_reset` | Reset phase (idle, AW sent, W sent, waiting B, waiting R, stalled response) | |
| `cg_prot` | PROT values 0 to 7 | Pass-through only |
| `cg_error_policy` | Error policy mode per slave × read or write | Confirms injection actually happened |

**Closure process:** run the regression, merge coverage, list holes, classify each hole as unreachable (document and exclude), reachable but untested (write a directed or constrained test), or a model mistake (fix the covergroup). Report both the percentage and the hole analysis. Also collect code coverage (line, branch, toggle if available) and explain what is uncovered in the DUT.

---

## 9. Test plan

| Test | Purpose | Key configuration | Reqs |
|---|---|---|---|
| `smoke_test` | One write and one read to each slave | No delays, no errors | REQ-02, 03, 04 |
| `addr_sweep_test` | First, last and middle words of every region, plus out-of-region | Directed | REQ-02, 06, 07 |
| `rand_traffic_test` | Long constrained-random mix across all slaves | Light backpressure, no errors | REQ-02 to 05, 11 |
| `strobe_test` | Every WSTRB pattern with readback compare | All slaves | REQ-03 |
| `order_test` | All three AW and W orderings | Heavy mix | REQ-08 |
| `backpressure_test` | Heavy random delays on all channels | Slave and master side | REQ-09 |
| `corner_delay_test` | Delays at 0 and max only | All channels | REQ-09 |
| `b2b_test` | Zero-gap transactions including write-then-read to same address | | REQ-11 |
| `concurrent_test` | Simultaneous read and write to different addresses | Write and read sequences run in parallel | REQ-10 |
| `slverr_wr_test`, `slverr_rd_test` | Slave error injection with all policy modes | Per-slave policies | REQ-05 |
| `mixed_resp_test` | Interleaved OKAY, SLVERR, DECERR across slaves | | REQ-05, 06, 07 |
| `decerr_test` | Unmapped reads and writes including the hole and above S2 | | REQ-06, 07 |
| `boundary_test` | Edge-of-region addresses | | REQ-02 |
| `reset_midflight_test` | Reset at each transaction phase, then check next transaction | | REQ-01, 14 |
| `unaligned_test` | Unaligned addresses (documented behavior) | | D12 |
| `prot_test` | All PROT values | | REQ-03, 04 |
| `slow_slave_test` | Large response delays | Watchdog and liveness limits raised | REQ-16 |
| `stuck_slave_test` | Slave never responds | Expected-failure or timeout (stretch) | REQ-16, 17 |
| `violation_selftest` | Category D injections; assertions must fire | Expected-failure mechanism | Checker validation |
| `full_random_test` | Everything randomised, errors and backpressure enabled | Used for seed regression | All |

### 9.1 Traceability matrix (fill during the project)

| Req | Tests | Assertions | Coverage | Status |
|---|---|---|---|---|
| REQ-01 | | A01 | cg_reset | |
| REQ-02 | | A13 | cg_txn, cg_addr | |
| … | | | | |

Every requirement must have at least one test, one checker (assertion or scoreboard rule) and one coverage item.

---

## 10. Bug injection (mutation) study

The most persuasive evidence that your testbench works is a table of bugs it caught. Put each bug behind a compile-time switch in the DUT (one `BUG_ID` selector or one macro per bug) so the regression can enable them one at a time.

### 10.1 Candidate bugs (pick 10 to 15)

| ID | Mutation | Likely detector |
|---|---|---|
| BUG-01 | Decode upper bound off by one (region end exclusive instead of inclusive) | Scoreboard, boundary test |
| BUG-02 | Decode uses too few address bits so addresses alias into a mapped slave instead of DECERR | Scoreboard, decerr test |
| BUG-03 | WSTRB not forwarded (forced to 1111) | Scoreboard shadow, strobe test |
| BUG-04 | WSTRB lane order swapped | Scoreboard shadow |
| BUG-05 | Unmapped access returns OKAY instead of DECERR | Scoreboard |
| BUG-06 | SLVERR from slave masked to OKAY | Scoreboard |
| BUG-07 | Read response mux select goes stale on back-to-back reads to different slaves | Scoreboard, data mismatch |
| BUG-08 | Write data lost when W arrives before AW | Scoreboard, order test |
| BUG-09 | BRESP or BVALID changes while BREADY is low | A06 |
| BUG-10 | Deadlock when AW and AR arrive in the same cycle | Watchdog, A15, concurrent test |
| BUG-11 | State not cleared on reset mid-write; next write misrouted or stuck | Reset test, scoreboard |
| BUG-12 | AWPROT dropped or cleared | Scoreboard |
| BUG-13 | Unmapped write: W data not consumed, W channel stalls | Watchdog, A15 |
| BUG-14 | Read data bit stuck for one slave or address pattern | Random traffic, scoreboard |
| BUG-15 | WREADY asserted before the slave is ready; data lost under backpressure | Backpressure test, scoreboard |

### 10.2 Bug log template (`docs/bug_log.md`)

| Bug ID | Description | Detected? | First detector (assertion, scoreboard check, watchdog) | Detecting test | Seeds tried / seeds that caught it | Notes (root cause, waveform reference) |
|---|---|---|---|---|---|---|
| | | | | | | |

Also record any bug the testbench **missed**, why, and what you changed to catch it. A missed bug with a fix is stronger evidence than a perfect table.

---

## 11. Regression and scripting

### 11.1 Requirements for the regression flow

- Run a list of tests, each with a list of seeds, in one command.
- Parse logs and count UVM warnings, errors and fatals; classify each run PASS or FAIL (including expected-failure tests).
- Merge coverage from all runs and write a summary (percentages per covergroup and overall).
- Produce a summary file (Markdown or CSV) with: total runs, pass and fail counts, failing seeds, coverage numbers.
- Support a per-bug mode: for each BUG_ID, rebuild the DUT with the bug enabled, run the regression, and record which tests and assertions failed first.
- Make every failing run reproducible from its test name and seed alone.

### 11.2 Suggested layout

| Script | Role |
|---|---|
| `Makefile` (or equivalent) | Compile, run one test with one seed, clean |
| `scripts/run_regression.py` | Loop over tests and seeds; launch runs |
| `scripts/parse_logs.py` | Extract pass or fail, error counts, assertion IDs fired |
| `scripts/merge_coverage.*` | Wrapper around your simulator's coverage merge and report commands |
| `scripts/run_bug_sweep.py` | Per-bug loop; fills the bug catch table |
| `scripts/make_summary.py` | Generates `results/summary.md` |

Simulator command syntax differs by tool, so keep simulator-specific commands in one place so the rest can be reused.

---

## 12. Repository structure

This layout follows the Maven Silicon RAM TB directory structure (Figure 3.7): `rtl`, `sim`, one `agent_top` folder per agent, `test`, and `tb`. Items marked **NEW** have no counterpart in the RAM figure.

```text
axil_top/                                 (overview)
├── rtl/
│   ├── axil_interconnect.v               # DUT (has BUG_ID switches)
│   ├── axil_default_slave.v              # DECERR slave (omit if inside the interconnect)
│   └── axil_if.sv                        # interface: 1 master-side instance, 3 slave-side
│
├── sim/
│   └── Makefile
│
├── wr_Agent_top/                         # AW, W, B channels (master side)
│   ├── axil_write_xtn.sv
│   ├── axil_wr_driver.sv
│   ├── axil_wr_monitor.sv
│   ├── axil_wr_seqs.sv
│   ├── axil_wr_sequencer.sv
│   ├── axil_write_agent.sv
│   ├── axil_write_agent_top.sv
│   └── axil_wagent_config.sv
│
├── rd_Agent_top/                         # AR, R channels (master side)
│   ├── axil_read_xtn.sv
│   ├── axil_rd_driver.sv
│   ├── axil_rd_monitor.sv
│   ├── axil_rd_seqs.sv
│   ├── axil_rd_sequencer.sv
│   ├── axil_read_agent.sv
│   ├── axil_read_agent_top.sv
│   └── axil_ragent_config.sv
│
├── slave_Agent_top/                      # NEW: reactive slaves, 3 instances
│   ├── axil_slave_xtn.sv
│   ├── axil_slave_driver.sv              # response driver
│   ├── axil_slave_monitor.sv
│   ├── axil_slave_seqs.sv                # error-policy and response sequences
│   ├── axil_slave_sequencer.sv           # optional: drop if the policy lives in the config
│   ├── axil_slave_agent.sv
│   ├── axil_slave_agent_top.sv           # builds slave 0, 1, 2
│   ├── axil_slave_config.sv              # delays, stuck mode
│   ├── axil_slave_memory.sv              # NEW: memory model
│   └── axil_err_policy.sv                # NEW: NONE / PROB / NTH / ADDR_LIST / ALWAYS
│
├── test/
│   ├── axil_test_pkg.sv
│   └── axil_vtest_lib.sv                 # all tests from Section 9
│
├── tb/
│   ├── top.sv
│   ├── axil_tb.sv                        # the environment
│   ├── tb_defs.sv
│   ├── axil_addr_map.sv                  # NEW
│   ├── axil_env_config.sv
│   ├── axil_virtual_sequencer.sv
│   ├── axil_virtual_seqs.sv
│   ├── axil_scoreboard.sv
│   ├── axil_coverage.sv                  # NEW
│   ├── axil_reset_ctrl.sv                # NEW
│   └── axil_watchdog.sv                  # NEW
│
├── sva/                                  # NEW
│   ├── axil_protocol_checker.sv
│   ├── axil_route_checker.sv
│   └── axil_bind.sv
│
├── scripts/                              # NEW: regression, log parsing, coverage merge, bug sweep
├── docs/                                 # NEW: spec, decisions, test plan, coverage plan, bug log
└── results/                              # NEW: generated summaries only
```

### 12.1 What each file holds, why it exists, what it connects to

**rtl and sim**

| File | Holds | Why | Connects to |
|---|---|---|---|
| `axil_interconnect.v` | Address decode, write and read routing, response return, BUG_ID switches | The DUT | `axil_if` signals; verified by everything |
| `axil_default_slave.v` | Logic that returns DECERR for unmapped accesses | Gives REQ-06 and REQ-07 a place to live | Inside or beside the interconnect |
| `axil_if.sv` | Signals for the five channels, clocking blocks, modports | Single point where TB and DUT meet | `top.sv`, agent configs (virtual interface), SVA binds |
| `Makefile` | Compile, run one test with one seed, clean | One-command runs | `scripts/` |

**wr_Agent_top** (the read agent mirrors it with `rd_` names)

| File | Holds | Why | Connects to |
|---|---|---|---|
| `axil_write_xtn.sv` | Write transaction fields (5.3) | Data passed between sequence, driver, monitor | All write-side files, scoreboard, coverage |
| `axil_wr_driver.sv` | Drives AW, W; accepts B | Turns items into pin activity | Sequencer, interface |
| `axil_wr_monitor.sv` | Samples AW, W, B; builds and publishes write items | Observes without driving | Scoreboard, coverage |
| `axil_wr_seqs.sv` | Write sequences: single, random, boundary, strobe sweep, unmapped | Reusable stimulus | Write sequencer, virtual sequences |
| `axil_wr_sequencer.sv` | Passes items from sequences to driver | Standard UVM plumbing | Driver, sequences |
| `axil_write_agent.sv` | Builds sequencer, driver, monitor | Groups the write-side components | `axil_write_agent_top.sv` |
| `axil_write_agent_top.sv` | Wrapper that builds the write agent from its config | Same pattern as the RAM TB | `axil_tb.sv` |
| `axil_wagent_config.sv` | Virtual interface, active or passive, delay profile | One place for agent knobs | `axil_env_config.sv` |

**slave_Agent_top**

| File | Holds | Why | Connects to |
|---|---|---|---|
| `axil_slave_xtn.sv` | Observed slave-side transaction | What the slave saw and returned | Monitor, scoreboard, coverage |
| `axil_slave_driver.sv` | Response driver: accepts AW, W, AR; drives B and R | Reactive slave behavior (5.6) | Memory, error policy, interface |
| `axil_slave_monitor.sv` | Samples the slave port; publishes slave items | Independent view of what the DUT forwarded | Scoreboard, coverage |
| `axil_slave_seqs.sv` | Response and error-policy sequences | Programmable error injection | Slave sequencer or config |
| `axil_slave_sequencer.sv` | Optional response sequencer | Drop if the policy lives in the config | Slave driver |
| `axil_slave_agent.sv`, `axil_slave_agent_top.sv` | One slave agent; wrapper that builds slaves 0 to 2 | Same pattern as the RAM TB | `axil_tb.sv` |
| `axil_slave_config.sv` | Ready delays, response delays, stuck mode, slave id | Per-slave knobs | Env config |
| `axil_slave_memory.sv` | Sparse memory with `init_value` start contents | Backing store the DUT reads and writes | Slave driver |
| `axil_err_policy.sv` | Error policy modes for read and write | Error injection control (Category A) | Slave driver, tests |

**test and tb**

| File | Holds | Why | Connects to |
|---|---|---|---|
| `axil_test_pkg.sv` | Package that includes all files in dependency order | One compile unit for the TB classes | `top.sv` |
| `axil_vtest_lib.sv` | Base test and all tests in Section 9 | Test library | Env, virtual sequences |
| `top.sv` | Clock, reset, DUT, interface instances, SVA binds, `run_test` | Top-level module | DUT, interfaces, `sva/` |
| `axil_tb.sv` | The environment: builds and connects components | Central wiring | All agents, scoreboard, coverage |
| `tb_defs.sv` | Enums and constants | Shared types | Everything |
| `axil_addr_map.sv` | Address map, `decode()`, `init_value()` | One source for the map (4.2) | Scoreboard, coverage, slave memory, sequences |
| `axil_env_config.sv` | Agent configs and environment knobs | Config passed down from the test | Env, tests |
| `axil_virtual_sequencer.sv`, `axil_virtual_seqs.sv` | Handles to sub-sequencers; coordinated scenarios | Coordinates writes, reads, errors, resets (5.10) | Tests, agents |
| `axil_scoreboard.sv` | Decode model, matching, shadow memory (5.8) | Self-checking | All monitors |
| `axil_coverage.sv` | Covergroups (Section 8) | Measures stimulus reach | All monitors |
| `axil_reset_ctrl.sv` | Initial and mid-flight reset | Category C injection | Virtual sequences, `top.sv` |
| `axil_watchdog.sv` | No-progress detection | Catches hangs | Env |

**sva, scripts, docs, results**

| Folder or file | Holds |
|---|---|
| `sva/axil_protocol_checker.sv` | Protocol assertions A01 to A12, A15, A16 and the cover properties (Section 7) |
| `sva/axil_route_checker.sv` | DUT-specific routing assertions A13 and A14 |
| `sva/axil_bind.sv` | Bind statements attaching the checkers to the interfaces |
| `scripts/` | Regression, log parsing, coverage merge, bug sweep, summary (Section 11) |
| `docs/` | `spec.md`, `decisions.md`, `test_plan.md`, `error_matrix.md`, `coverage_plan.md`, `assertion_plan.md`, `bug_log.md`, `diagrams/` |
| `results/` | Generated output only; never hand-edited |

### 12.2 Conventions

- One class per file, named as in the tree. Use the `axil_` prefix; folder names follow the RAM TB style.
- `axil_test_pkg.sv` pulls in the files in dependency order: `tb_defs` and `axil_addr_map`, transactions, configs, then driver, monitor, sequences and sequencer, then agent and agent top, then env config, scoreboard, coverage and the rest of `tb`, then the test library.
- The write and read agent folders mirror each other. Anything they share (enums, helpers) lives in `tb_defs.sv`, not copied between them.

---

## 13. Milestones

The effort ranges are rough estimates for part-time work; your pace will differ. Each milestone has exit criteria. Commit when each is met.

| M | Focus | Deliverables | Exit criteria | Rough effort |
|---|---|---|---|---|
| M0 | Spec and setup | Frozen decisions, requirements, address map, repo scaffold, DUT chosen, simulator runs a trivial UVM test | `docs/spec.md` complete; hello-UVM passes on your simulator | 1 week |
| M1 | Interface and agents | `axil_if`, write agent, read agent, slave agent top (3 slaves), `top.sv`, DUT hooked up | One write and one read per slave visible in waves and logs | 1 to 2 weeks |
| M2 | Scoreboard and base tests | Scoreboard with shadow memory, `smoke_test`, `addr_sweep_test`, `rand_traffic_test` | Tests pass; deliberately corrupting one DUT signal makes the scoreboard fail | 1 to 2 weeks |
| M3 | Assertions and coverage | Protocol checker, DUT-specific checker, covergroups, first coverage report | All assertions fire correctly on a quick negative check; first hole list written | 1 to 2 weeks |
| M4 | Error injection I | Slave error policies, DECERR tests, backpressure, order, strobe tests | Categories A and B in the matrix have passing tests with coverage hits | 1 to 2 weeks |
| M5 | Error injection II | Reset mid-flight, parallel read and write traffic, violation self-test, watchdog | Categories C and D done; expected-failure mechanism works | 1 to 2 weeks |
| M6 | Regression automation | Scripts from Section 11, merged coverage, summary file | One command produces `results/summary.md` | 1 week |
| M7 | Bug injection study | At least 10 bugs implemented, sweep run, bug log completed | Every bug classified detected or missed with explanation | 1 to 2 weeks |
| M8 | Closure and polish | Hole analysis, final coverage, README, diagrams, resume bullets | Definition of done (Section 15) satisfied | 1 week |
| Stretch | Config B (RAL register slave), Config C (timeout, outstanding, second master) | | | Optional |

---

## 14. Working with Antigravity (agent-assisted development)

An agentic IDE can speed up boilerplate, but hiring teams will ask you to explain every line. Treat the agent as a fast assistant, not the author.

### 14.1 Rules

1. Put this file in the repo root and point the agent at specific sections, one milestone at a time.
2. Ask for a **plan first**, review it, then ask for the implementation in small steps.
3. Good uses for the agent: file scaffolding, interface and package boilerplate, Makefile, Python scripts (log parser, summary generator), README formatting, and reviewing your code against the spec.
4. **You own the core logic:** scoreboard matching rules, coverage model, assertion intent and the error-injection design. Write these yourself, or rewrite agent output until you could derive it unaided.
5. After each agent-generated file, do the **explain-back test**: close the file and explain each part aloud. If you cannot, simplify or rewrite it.
6. The agent must not silently change the spec, requirements or address map. Spec changes are your decision and go into `docs/decisions.md`.
7. Commit per milestone and review every diff.
8. Never copy results into the README that you did not measure.
9. Check any protocol rule the agent states against the AXI spec.
10. Follow the coding style rules in Section 14.3 for every file.

### 14.2 Prompt starters (adapt per milestone)

- **M0:** "Read `AXI_LITE_UVM_PROJECT.md` Sections 3 and 4. Create the repo structure from Section 12 with empty placeholder files and a `docs/spec.md` skeleton. Do not write any testbench logic yet."
- **M1:** "Using Sections 4.3 and 5.1 to 5.3, propose the interface, clocking blocks and class list for the write and read agents. Show me the plan before writing files."
- **M2:** "Review my scoreboard against the pseudocode in Section 5.8. List any mismatch with REQ-02 to REQ-07 and any race between master-side and slave-side completion ordering."
- **M3:** "Review my assertion A06 against the AXI4-Lite spec rule on response channel stability. Is it too strict or too loose, and does it correctly disable on reset?"
- **M6:** "Write a Python script that runs a list of tests and seeds, parses the logs for UVM error and fatal counts, and writes `results/summary.md`. Keep simulator commands in one config block."
- **M7:** "Help me design a switch mechanism so each BUG_ID in Section 10 can be enabled independently in the DUT without changing the default behavior."

### 14.3 Coding style rules (apply to every file, written by you or an agent)

**1. Keep the code simple.**
- Use plain, readable constructs. No clever tricks, no dense one-liners, no unnecessary macros.
- Prefer small tasks and functions that do one thing.
- Avoid deep class hierarchies, extra base classes and factory overrides unless a requirement needs them.
- Do not copy and paste between the write and read agent folders; share through `tb_defs.sv`.

**2. Write code only where necessary.**
- Implement only what a requirement (REQ-xx), a test, a checker or a coverage item in this document needs.
- No speculative features, no unused classes, ports, knobs, fields or helper functions.
- Do not start stretch items (Config B or C) before M8.
- If something is not needed yet, leave it out and add it when a milestone needs it.

**3. Explain the code in comments.**
- Every file starts with a short header comment: what the file holds, why it exists, and what it connects to (the same three things as the table in 12.1).
- Every class and every non-trivial task or function gets a one- or two-line purpose comment.
- Comment the **why**, not the syntax. Explain the AXI rule, the design decision or the requirement behind a block (cite REQ-xx or Dxx). Do not narrate obvious lines.
- Every assertion states the property in plain English and its REQ ID. Every covergroup says what it measures and why. Every constraint says which scenario it targets. Every ignored or illegal bin says why.
- Keep comments accurate. If you change the code, change the comment in the same edit.

**Standing instruction to paste into every agent prompt:**

> Keep the code simple. Write code only where a requirement, test, checker or coverage item in `AXI_LITE_UVM_PROJECT.md` needs it; add no unused classes, fields or features. Start each file with a header comment (what it holds, why it exists, what it connects to). Explain non-obvious logic in comments, focusing on why and citing REQ and decision IDs. Use the file names and folders from Section 12.

---

## 15. Definition of done

- [ ] `docs/spec.md` frozen; every decision in Section 3 has a recorded answer.
- [ ] Every requirement has at least one test, one checker and one coverage item (traceability matrix complete).
- [ ] All tests in Section 9 implemented, or explicitly marked out of scope with a reason.
- [ ] Protocol assertions bound on all interfaces; Category D self-test proves they fire.
- [ ] Functional coverage collected; every uncovered bin classified (excluded with reason or closed by a test).
- [ ] Code coverage collected and explained.
- [ ] Regression produces a single summary with pass and fail counts and merged coverage.
- [ ] At least 10 injected bugs run, with detection results in `docs/bug_log.md` (including any misses).
- [ ] README with architecture diagram, how to run, results table and known limitations.
- [ ] You can explain every file in the repo without looking at it.
- [ ] Every file has a header comment; code is simple, has no unused classes or knobs, and non-obvious logic is explained in comments (Section 14.3).

---

## 16. README and resume guidance

### 16.1 README outline

1. One-paragraph summary and architecture diagram.
2. DUT and its source (open-source or self-written, stated honestly).
3. Environment features (agents, scoreboard, assertions, coverage, error injection categories).
4. How to run one test; how to run the regression.
5. **Results table (measured values only):** tests, seeds, pass count, functional coverage, code coverage, bugs injected, bugs caught.
6. Bug catch table (summary).
7. Known limitations and what you would do next.

### 16.2 Resume bullet templates

Replace the bracketed values with measured numbers. Delete any bullet you cannot back up.

- Built a UVM environment (write and read master agents, [N] reactive slave agents, scoreboard with shadow memory, SVA checkers) to verify an AXI4-Lite 1-to-[N] interconnect against a written spec with [N] traceable requirements.
- Implemented four categories of error injection (response errors, handshake stress, reset disruption, protocol-violation self-tests) and closed [X]% functional coverage with documented hole analysis.
- Injected [N] RTL bugs; testbench detected [M] of [N], with root causes documented; ran a scripted multi-seed regression ([K] seeds) with merged coverage.

---

## 17. Interview preparation

| Question | A good answer covers |
|---|---|
| Name the five AXI-Lite channels and the direction of each signal group. | AW, W, B, AR, R; who drives VALID, READY and payload |
| What is the VALID/READY handshake rule? | Transfer occurs when both high on a clock edge; VALID must not depend on READY; payload stable while stalled |
| Can AW and W arrive in either order? How did your driver and scoreboard handle it? | Independent channels; ordering knob; scoreboard independent of order |
| Which responses does AXI-Lite use? | OKAY, SLVERR, DECERR; no EXOKAY |
| How did your scoreboard predict the response and data? | Decode model, slave-side match, shadow memory updated only on OKAY writes |
| How did you handle injected errors without flagging false failures? | Expected-failure mechanism, assertion ID declarations, separation of DUT checks from checker self-tests |
| What happens on reset mid-transaction? How did you check it? | Driver abort, scoreboard flush and unknown-address marking, reset-phase coverage |
| How did you decide you were done? | Requirement traceability, coverage closure with hole analysis, bug catch results |
| Walk me through a bug your testbench found. | Symptom, first detector, waveform, root cause, fix |
| Tell me about a bug your testbench missed. | Why it was missed, what you changed |
| Why did you use a slave agent instead of RTL slaves? | Programmable error injection; independent reference |
| What is the difference between coverage and assertions? | Coverage measures what stimulus reached; assertions check behavior |
| Why queue-based matching in the scoreboard? | Master and slave completion order is not fixed |
| What would you add with more time? | RAL register slave, timeout, outstanding transactions, second master, formal |

---

## 18. Risks and mitigations

| Risk | Mitigation |
|---|---|
| Scope creep into a full SoC | Freeze Section 3; stretch items only after M8 |
| Reset handling consumes weeks | Do it in M5 after everything else works; start with reset only at idle |
| Expected-failure handling is messy | Design the mechanism at M3, test it on one assertion first |
| DUT bugs are hard to inject cleanly | Use switches from the start; keep the DUT small |
| Simulator or UVM issues late in the project | Verify the toolchain in M0 |
| Agent-generated code you cannot explain | Follow Section 14 rules; rewrite until you can explain it |
| Unmeasured numbers on the resume | Fill results only from `results/summary.md` |

---

## 19. References

- ARM, *AMBA AXI and ACE Protocol Specification* (IHI 0022), AXI4-Lite section: authoritative for all protocol rules. Verify every rule here against it.
- IEEE 1800.2 / Accellera UVM 1.2 reference and user guide.
- Verification Academy UVM Cookbook and coverage and assertion courses.
- Open-source interconnect candidates (check licence and current state): `alexforencich/verilog-axi`, `ZipCPU/wb2axip`.
