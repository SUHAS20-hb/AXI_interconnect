# Verification Project Guide and README Template

Reusable for any single design under test (DUT). Fill in the project-specific parts once, then follow the four phases in order. Diagrams use Mermaid, so view this file in a Markdown viewer that renders it (GitHub, or VS Code with a Mermaid preview extension).

> Caution: the Antigravity setting names, folder names and limits in Part B (`.agents/rules`, Allow list, sandboxing) were taken from earlier notes and are unverified. Check them against the current Antigravity docs before relying on exact names. The structure is the idea; the names may have changed.

**Verified Antigravity details (against current Antigravity docs):**
- **Rules & limits:** Project/directory rules use `GEMINI.md` and `AGENTS.md` (walking up to the repo root), `.agents/rules/*.md` / `.agents/rules.json`, or `rules/AGENTS.md` inside a plugin; global customizations live under `~/.gemini/config/`. Rule files are capped at `24 KB` (`24,000` bytes) each, with a `20,000`-token aggregate budget for always-on/global rules.
- **Workflows -> Skills:** Legacy `.agents/workflows/*.md` workflows are deprecated. Reusable workflows and `/<name>` slash commands now live as **Skills** in `.agents/skills/<name>/SKILL.md` (workspace) or `~/.gemini/config/skills/<name>/SKILL.md` / `~/.gemini/config/plugins/<plugin>/skills/<name>/SKILL.md` (global).
- **Security & sandbox settings:** Global settings use **Tool Execution Policy** (`always-proceed`, `request-review`, `strict`, `proceed-in-sandbox`), **Terminal Sandbox**, **Non-Workspace File Access** (`allow`, `ask`, `deny`), **Internet Access Policy** (`allow`, `ask`, `deny`), and **Command Allowlist / Denylist**; per-project overrides use **Auto-Execution Policy**, **Sandbox Mode**, **File Access Policy**, **Internet Access Policy**, and **Permission Grants**.

---

# Part A: The Documentation Flow (mandatory order)

Every project follows these four phases. Do not start a phase until the previous one is reviewed by you.

1. **V-plan**: features, signals, waveforms, coverpoints, assertions, block diagram.
2. **Test architecture**: how many agents, and how everything connects.
3. **Implementation**: build the testbench component by component.
4. **Sign-off**: functional coverage 100% and assertions passing.

```mermaid
flowchart TD
    P0["Phase 0: Project decisions (spec.md)"] --> P1["Phase 1: V-plan"]
    P1 --> G1{"Gate 1: V-plan reviewed by human?"}
    G1 -- No --> P1
    G1 -- Yes --> P2["Phase 2: Test architecture"]
    P2 --> G2{"Gate 2: Agents and connections reviewed?"}
    G2 -- No --> P2
    G2 -- Yes --> P3["Phase 3: Implementation"]
    P3 --> G3{"Gate 3: Smoke test green and every component reviewed?"}
    G3 -- No --> P3
    G3 -- Yes --> P4["Phase 4: Sign-off"]
    P4 --> G4{"Gate 4: Sign-off criteria met?"}
    G4 -- No --> P3
    G4 -- Yes --> DONE["Update README and release"]
```

## How the phases map to the repo

| Phase | Output file | Workflow that checks it |
|---|---|---|
| 0. Decisions | `docs/spec.md` | `/spec-check` |
| 1. V-plan | `docs/vplan.md`, `docs/waves/` | `/spec-check` |
| 2. Test architecture | `docs/architecture.md` | `/spec-check` |
| 3. Implementation | `tb/`, `tests/`, `sim/` | `/new-component`, `/run-test`, `/triage-fail` |
| 4. Sign-off | `docs/signoff.md`, README results | `/coverage-review`, `/update-readme` |

---

## Phase 0: Project decisions

Write these into `docs/spec.md` before anything else.

| Decision | What to record |
|---|---|
| Design under test | Source (written by you, open-source, provided), version or commit. |
| Scope | Minimum version (must finish) and stretch version (optional). |
| Fault or error model | Which faults the DUT generates itself, which the testbench injects, and where injection lives. |
| Checkers | Scoreboard and reference model, plus protocol assertions. |
| Coverage goals | Coverage groups and crosses you will write, and what you deliberately will not chase. |
| Reset behavior | Whether reset in the middle of an operation is in scope. |
| Hand-written vs agent-assisted | Which components you write yourself. |

---

## Phase 1: V-plan

File: `docs/vplan.md`. It has six parts, matching the notebook.

### 1.1 Features

| ID | Feature | Spec reference | Priority |
|---|---|---|---|
| F-01 | | spec.md section | must / stretch |

### 1.2 Signals

One table per interface.

| Signal | Direction (DUT view) | Width | Meaning | Reset value |
|---|---|---|---|---|

### 1.3 Waveforms

One expected-timing description per scenario. Draw it by hand or in a waveform tool and save the image in `docs/waves/`.

| ID | Scenario | What the waveform must show | Image file | Spec reference |
|---|---|---|---|---|
| W-01 | | | `docs/waves/W-01.png` | |

### 1.4 Coverpoints

| ID | Feature | Coverpoint or cross | Bins | Illegal or ignore bins (with reason) |
|---|---|---|---|---|
| C-01 | F-01 | | | |

### 1.5 Assertions

| ID | Feature | Property in plain words | Type (assert or cover) | Where bound |
|---|---|---|---|---|
| A-01 | F-01 | | assert + cover | interface |

Every assertion gets a paired `cover` so you can prove it was actually exercised.

### 1.6 Block diagram

Draw the DUT and its sub-blocks (see Part C for how to break it down), plus the testbench around it (see Phase 2).

### 1.7 Traceability table (ties it together)

| Feature | Waveform | Coverpoint | Assertion | Checker | Test | Status |
|---|---|---|---|---|---|---|
| F-01 | W-01 | C-01 | A-01 | scoreboard | test_name | not done |

Pass rule for Phase 1: every feature has at least one coverpoint, one checker (scoreboard or assertion), and one test.

---

## Phase 2: Test architecture

File: `docs/architecture.md`. The first question is how many agents.

**Rule of thumb:** one agent per interface on the DUT. One scoreboard fed by the monitors. Tests choose the sequences.

### 2.1 Agent decision table

| DUT interface | Agent needed? | Active or passive | Why |
|---|---|---|---|
| Interface A | yes | active (drives) | |
| Interface B | yes | active or passive | |
| Clock and reset | no agent | | handled in top |

- **Active agent:** driver, sequencer and monitor.
- **Passive agent:** monitor only.

### 2.2 Generic testbench diagram

```mermaid
flowchart LR
    TEST["Test (selects sequences)"] --> SQA
    TEST --> SQB
    subgraph ENV["Environment"]
        subgraph AGA["Agent A"]
            SQA["Sequencer"] --> DRA["Driver"]
            MNA["Monitor"]
        end
        subgraph AGB["Agent B"]
            SQB["Sequencer"] --> DRB["Driver or responder"]
            MNB["Monitor"]
        end
        SB["Scoreboard + reference model"]
        COV["Coverage collector"]
    end
    DUT["DUT"]
    DRA -- drives --> DUT
    DUT -- observed --> MNA
    DRB -- drives --> DUT
    DUT -- observed --> MNB
    MNA --> SB
    MNB --> SB
    MNA --> COV
    MNB --> COV
```

### 2.3 What each component does

| Component | Job | Must not |
|---|---|---|
| Interface | Bundles the signals, hosts the assertions | Contain test logic |
| Transaction | One unit of activity, with randomizable fields and constraints | |
| Sequence | Produces a stream of transactions for one scenario | Touch pins |
| Sequencer | Passes transactions to the driver | |
| Driver | Turns a transaction into pin activity with correct timing | Check results |
| Monitor | Watches pins, rebuilds transactions, broadcasts them | Drive pins |
| Scoreboard | Compares expected against observed | Drive pins |
| Reference model | Predicts expected output from input | Share code with the DUT |
| Coverage collector | Samples transactions into coverage groups | |
| Environment | Builds and connects everything | |
| Test | Picks the environment config and sequences | |

---

## Phase 3: Implementation

### 3.1 Build order (one component at a time, commit after every green step)

```mermaid
flowchart TD
    S1["1. Interface, transaction, sequences"] --> S2["2. Driver, monitor, sequencer, agent"]
    S2 --> S3["3. Assertions bound to the interface"]
    S3 --> S4["4. Scoreboard and reference model"]
    S4 --> S5["5. Environment and base test"]
    S5 --> S6["6. Smoke test: simplest pass with a working checker"]
    S6 --> S7["7. Directed tests, then error and fault tests"]
    S7 --> S8["8. Functional coverage, then random tests"]
    S8 --> S9["9. Reset and corner cases if in scope"]
```

### 3.2 Pseudocode skeletons (plain-language, not code)

**Driver**
```
forever:
    get next transaction from sequencer
    wait until reset is released
    drive pins for this transaction following the protocol timing in spec.md
    wait for the response or completion condition
    tell sequencer this transaction is done
```

**Monitor**
```
forever:
    wait for a complete transfer on the pins
    sample the signals into a new transaction
    send the transaction out of the analysis port
```

**Scoreboard**
```
on transaction from input-side monitor:
    expected = reference_model(transaction)
    push expected into queue
on transaction from output-side monitor:
    pop expected from queue (error if queue is empty)
    compare observed against expected, report any mismatch with both values
at end of test:
    queue must be empty, otherwise report missing output
```

### 3.3 One transaction through the whole testbench

Shown for a generic input side and output side. See Part C for the concrete example.

```mermaid
sequenceDiagram
    participant T as Test and sequence
    participant AD as Input driver
    participant D as DUT
    participant AM as Input monitor
    participant BM as Output monitor
    participant BD as Output driver or responder
    participant SB as Scoreboard
    T->>AD: transaction
    AD->>D: pin activity
    AM->>SB: observed input, becomes expected output
    BD->>D: responder pin activity if needed
    D->>BM: output activity
    BM->>SB: observed output
    SB->>SB: compare expected against observed
```

### 3.4 Failing-test triage

```mermaid
flowchart TD
    F["Test fails"] --> L["Read first error and its log line"]
    L --> W["Check the waveform at that time"]
    W --> Q{"Does DUT behavior match spec.md?"}
    Q -- Yes --> TB["Testbench bug: fix the testbench"]
    Q -- No --> SP{"Is the spec ambiguous?"}
    SP -- Yes --> H["Ask the human to clarify the spec"]
    SP -- No --> DB["Suspected DUT bug: REPORT ONLY"]
    DB --> HD["Human decides, unlocks rtl, fixes, logs in changelog"]
    TB --> R["Rerun and record result in status.md"]
    HD --> R
    H --> R
```

---

## Phase 4: Sign-off

File: `docs/signoff.md`. Sign-off means all of this is true, with evidence.

| Criterion | Meaning | Evidence |
|---|---|---|
| Functional coverage 100% | Every bin of the coverage model you defined in Phase 1 is hit | Coverage report path |
| Assertions pass | Zero assertion failures in the full regression, and every assertion's cover was hit (so none passed vacuously) | Regression log path |
| All planned tests pass | Every row of the traceability table is green | `status.md` |
| Code coverage reviewed | Line, branch, toggle gaps explained | Coverage report |
| Mutation check | Bugs you planted in a copy of the DUT were caught | Mutation log |
| README updated | Results section matches the logs | README |

Honesty rules for sign-off:

- 100% means 100% of the model you wrote in Phase 1. Never shrink the model to reach it.
- A bin that is truly unreachable gets a written waiver with a reason, reviewed by you. Waivers are listed in the README.
- If a criterion is not met, sign-off is "not done". Say so.

```mermaid
flowchart TD
    S["Full regression complete"] --> T{"All tests pass?"}
    T -- No --> TR["Triage failure"] --> S
    T -- Yes --> A{"Zero assertion failures and every cover hit?"}
    A -- No --> AR["Fix testbench or report suspected DUT bug"] --> S
    A -- Yes --> FCQ{"Functional coverage 100 percent?"}
    FCQ -- No --> CR["Run the coverage-review workflow: add tests or document a waiver"] --> S
    FCQ -- Yes --> CC["Review code coverage and run mutation check"]
    CC --> RM["Update README with evidence"]
    RM --> SO["SIGN-OFF"]
```

---

# Part B: Agent setup

## B1. Security policy
- Use the IDE surface (editor, terminal and agent panel together) in a review-driven mode.
- Security settings are per project, so repeat them for each new folder.
- Terminal command execution set to request review. Allow-list only compile, simulate and `ls`. Never allow `rm`, `git push` or anything with `sudo`.
- Turn on terminal sandboxing. Leave network access off unless needed.
- Keep the agent inside the workspace and respect `.gitignore`.

## B2. Skeleton (create it yourself before the agent starts)
```
project/
  rtl/        DUT (read-only for the agent)
  tb/         interface, agents, scoreboard, env
  tests/      tests and sequences
  docs/       spec.md, vplan.md, architecture.md, signoff.md, status.md,
              changelog.md, references.md, waves/
  sim/        scripts, logs, waves, coverage output
  .agents/    rules and workflows
  README.md
```
Run `git init` first. Add a `.gitignore` for simulator output.

## B3. Protect the design
The agent must never change the DUT. Enforce it mechanically:
- Make `rtl/` read-only while the agent works.
- Tag the DUT baseline commit.
- Before every commit, check that `git diff --stat -- rtl/` is empty.
- Only you edit the DUT, deliberately, and you log the reason in `docs/changelog.md`.

## B4. Rule files (start with these)

| File | Key rules |
|---|---|
| `project-context.md` | Read `docs/spec.md` first and never contradict it. Follow the four phases and stop at each gate. |
| `phase-gates.md` | Do not start a phase until the human approves the previous one. Never skip the V-plan. |
| `design-protection.md` | The DUT is read-only. Never edit, rename, delete or regenerate files under `rtl/`. If a test fails and you suspect a DUT bug, stop, report it with the log line and waveform evidence, and wait. Never change reset values, parameters or ports to make a test pass. |
| `verification-discipline.md` | Never loosen a checker, assertion or coverage bin to hide a failure. Every test maps to a traceability row. Report failures honestly with the log line. Never claim a test passed without running it. |
| `coding-style.md` | Keep code simple, write code only where necessary, explain it in comments. One class or module per file. |
| `learning-mode.md` | Explain each step before building it. Build one component at a time and stop for review. |
| `readme-discipline.md` | Every README claim carries a reference. Report only results from tests actually run. Write "Not done" for anything not done. Never invent citations. |

If the project uses UVM, add a methodology file: use the factory and config database the standard way, use reporting macros instead of `$display`, keep driver, monitor and sequencer separate, and keep checks in the scoreboard, not the driver.

## B5. Workflows (slash commands)

| Workflow | Steps | Must never |
|---|---|---|
| `/new-component` | Plan the component, explain it, build it, compile it, stop for review. | Build more than one component per run, or touch `rtl/`. |
| `/run-test` | Run one test, summarize pass or fail, quote the first error with its log line. | Rerun with changed checkers to get a pass. |
| `/triage-fail` | Read log and waves, give root cause, classify as testbench bug or DUT bug, show evidence. | Fix anything, or modify the DUT. |
| `/coverage-review` | List uncovered bins, propose which tests to add. | Remove or relax bins to raise the number. |
| `/spec-check` | Compare vplan, architecture and testbench against `spec.md`, flag gaps. | Edit `spec.md` to match the testbench. |
| `/update-readme` | Read spec, vplan, repo tree, git log and logs. Build a facts list with sources. Update README sections with references. List unverified items under open items. Stop for review. | Run new tests to change results, edit the DUT, or write anything it cannot source. |

Run `/update-readme` after each milestone, not only at the end.

---

# Part C: Worked example (from the notebook sketch): APB-controlled SPI master core

This is an example of filling the template, not part of the template itself. Replace it for a new project. Internal connections below are illustrative; correct them against your actual design.

## C1. Agents
| DUT interface | Agent | Role |
|---|---|---|
| APB bus (register access) | APB agent: driver, sequencer, monitor | Active. Writes configuration and data, reads status. |
| SPI pins (MOSI, MISO, SS, SCLK) | SPI agent: driver, monitor, sequencer | Since the DUT is the SPI master, the driver acts as the slave side and supplies MISO. The monitor watches MOSI, SS and SCLK. |
| Clock and reset | none | Handled in the top. |

Total: two agents, one scoreboard fed by both monitors.

```mermaid
flowchart LR
    subgraph APBA["APB agent"]
        ASQ["Sequencer"] --> ADR["Driver"]
        AMN["Monitor"]
    end
    subgraph SPIA["SPI agent"]
        SSQ["Sequencer"] --> SDR["Driver (slave side)"]
        SMN["Monitor"]
    end
    CORE["SPI core (DUT)"]
    SB["Scoreboard"]
    ADR -- "PSEL PENABLE PWRITE PADDR PWDATA" --> CORE
    CORE -- "PRDATA PREADY PSLVERR" --> AMN
    CORE -- "MOSI SS SCLK" --> SMN
    SDR -- "MISO" --> CORE
    AMN --> SB
    SMN --> SB
```

## C2. DUT sub-blocks

The core is broken into four blocks (APB slave, baud generator, slave-select control, shift register).

```mermaid
flowchart LR
    BUS["APB bus"] --> SL["APB slave: register interface"]
    SL -- "clock divider setting" --> BG["Baud generator"]
    SL -- "start, slave select" --> SC["SS control"]
    SL -- "transmit data" --> SH["Shift register"]
    BG -- "SCLK ticks" --> SH
    SC -- "shift enable" --> SH
    SC -- "SS" --> PINS["SPI pins"]
    SH -- "MOSI, SCLK" --> PINS
    PINS -- "MISO" --> SH
    SH -- "received data, done" --> SL
```

| Sub-block | Job | What the V-plan must cover |
|---|---|---|
| APB slave | Decode address, hold registers, handle read and write handshake | Register access, PREADY behavior, error response |
| Baud generator | Divide the clock to make SCLK timing | Divider values, boundaries, back-to-back changes |
| SS control | Assert and release slave select around a transfer | SS timing relative to SCLK, multiple slaves if supported |
| Shift register | Serialize transmit data, capture received data | Bit order, word length, data integrity both directions |

## C3. One transfer through the testbench

```mermaid
sequenceDiagram
    participant T as Test and sequence
    participant AD as APB driver
    participant D as SPI core (DUT)
    participant AM as APB monitor
    participant SD as SPI slave driver
    participant SM as SPI monitor
    participant SB as Scoreboard
    T->>AD: APB items (configure, write data, start)
    AD->>D: APB write transfers
    AM->>SB: observed APB write, becomes expected SPI frame
    D->>SM: SS low, SCLK, MOSI bits
    SD->>D: MISO bits
    SM->>SB: observed SPI frame
    SB->>SB: compare expected against observed
    T->>AD: APB read of received data
    AM->>SB: read value, compare against bits driven on MISO
```

## C4. Example traceability rows

| Feature | Waveform | Coverpoint | Assertion | Checker | Test |
|---|---|---|---|---|---|
| APB write then read of a register | W-01 | C-01 address x write/read | A-01 PREADY eventually asserted | scoreboard | reg_access_test |
| Single SPI transmit | W-02 | C-02 data pattern | A-02 SS low during whole frame | scoreboard | single_tx_test |

---

# Part D: README template (the agent fills this in with references)

| Section | Contents | Reference required |
|---|---|---|
| 1. Overview | What the DUT is and what this project verifies | `spec.md` section |
| 2. Scope | Minimum vs stretch, with done or not done | `status.md` |
| 3. Documentation flow | The four-phase flowchart and where each phase's file lives | This guide |
| 4. Design description | DUT block diagram and sub-block explanations | `spec.md`, DUT commit hash |
| 5. Test architecture | Agent table, testbench diagram, component table with file paths | `architecture.md`, `tb/` paths |
| 6. Verification plan summary | Condensed traceability table with a status column | `vplan.md` IDs |
| 7. Design details | Key decisions, signal tables, pseudocode for important flows | Component file paths |
| 8. How to run | Prerequisites, simulator version, one run command, where logs and waves land | `sim/` scripts |
| 9. Results | Regression table, assertion results, coverage summary, waveform notes | Log and report paths |
| 10. Sign-off status | Each criterion from Phase 4 with evidence, plus waivers | `signoff.md` |
| 11. Mutation testing | Planted bugs, which test caught each, any that slipped through | Mutation log |
| 12. Known issues | Failures, gaps, uncovered bins, "Not done" list | vplan IDs, logs |
| 13. Contribution log | Per component: hand-written, agent-assisted, or agent-generated and reviewed. Bugs the agent introduced and how you caught them | Commit hashes |
| 14. Repository layout | Folder tree with one line per folder | Repo tree |
| 15. References | Numbered standards, books, docs | `references.md` |
| 16. Revision history | Date, milestone, commit hash | Git log |

Reference style: internal as `[tb/scoreboard.sv]`, `[vplan F-01]`, `[sim/logs/run.log]`, `[commit a1b2c3d]`. External as numbered `[1]`, `[2]` matching `docs/references.md`.

Checks before publishing the README:
- Every number in Results matches a log you can open.
- Every ID in the README exists in the vplan.
- Every file path in the README exists.
- "Not done" items are in the README.
- You can explain every section without the agent.

---

# Part E: Habits that make it credible
- Keep a README with architecture, how to run, results and a coverage summary.
- Include result artifacts: regression table, coverage report, one waveform of a fault case.
- Mutation testing: you, not the agent, plant bugs in a copy of the DUT and show the testbench catches them.
- Log every bug the agent introduced and how you caught it.
- Be able to explain every line in the repo.
- Finish the minimum version first. Treat the stretch version as optional.

# Part F: Quick checklist per project
- [ ] Phase 0 decisions written in `spec.md`
- [ ] Simulator proven on a trivial test
- [ ] `rtl/` locked and baseline tagged
- [ ] V-plan has all six parts and a complete traceability table (Gate 1)
- [ ] Agent count and connections reviewed (Gate 2)
- [ ] Smoke test green, every component reviewed (Gate 3)
- [ ] Functional coverage 100% of the model, assertions passing with covers hit (Gate 4)
- [ ] README updated with references and evidence
