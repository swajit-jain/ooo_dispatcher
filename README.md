# Out-of-Order Hardware Task Dispatcher

A hardware dispatcher, written in SystemVerilog, that sends tasks from a queue to two processing elements, **PE1** and **PE2**. When the oldest task is blocked (its dependency hasn't finished, or its engine is busy), the dispatcher can send the second-oldest task first instead of stalling. This is out-of-order issue applied at task level.

Taken from RTL through synthesis to a transistor-level simulation:

- **RTL simulation:** Cadence Xcelium
- **Synthesis:** Cadence Genus, 45 nm (gsclib045 standard cells)
- **Gate-level schematic:** generated in Cadence Virtuoso from the synthesized netlist with a custom Python-to-SKILL converter
- **Transistor-level simulation:** Spectre (ADE L), gpdk045

> This repository describes the design and its results, and includes the testbench and the Genus reports. The RTL source, netlists and scripts are kept private.

## Why out-of-order?

An in-order dispatcher releases tasks strictly in arrival order. If the task at the head of the queue is waiting on a dependency or on a busy engine, every task behind it waits too, even if an idle engine could run one of them. This is **head-of-line blocking**. Superscalar CPUs solved the same problem for instructions (Thornton's scoreboard, Tomasulo's algorithm). This design applies the idea to tasks, using a small two-entry lookahead window.

## Architecture

![Block diagram](images/architecture.svg)

| Module | Role |
|---|---|
| `dispatcher` | Top level. Looks at the two oldest queue entries each cycle and dispatches at most one ready task to its free engine. Registered outputs. |
| `task_queue` | 8-entry shifting queue. Can remove entry 0 or entry 1, and accept a new task in the same cycle. |
| `dep_checker` | Combinational. A task is ready if it has no dependency, or if its dependency is marked done **and** the recorded generation matches. |
| `engine_tracker` | PE1/PE2 busy flags, a done flag per task ID, and the generation of the last completion on each ID. |

Each module is described in more detail in [MODULES.md](MODULES.md).

### Task descriptor (16 bits)

| Bits | Field | Meaning |
|---|---|---|
| [15:12] | `own_gen` | Generation number of this task |
| [11:8] | `dep_gen` | Generation of the task it depends on |
| [7:5] | `task_id` | Task ID (8 IDs) |
| [4] | `engine` | 0 = PE1, 1 = PE2 |
| [3:1] | `dep_id` | ID of the task it depends on |
| [0] | `has_dep` | 1 = task has a dependency |

**Why generations?** With only 8 IDs, IDs get reused. A plain done flag can't tell "the task I depend on finished" apart from "a later, unrelated task with the same ID finished". Recording the generation of each completion and requiring it to match `dep_gen` removes that ambiguity.

### Dispatch rule

Each cycle, in priority order:

1. Entry 0 to PE1, if it's ready, targets PE1, and PE1 is free
2. Entry 0 to PE2, under the same conditions
3. Entry 1 to PE1, if entry 0 isn't already taking PE1
4. Entry 1 to PE2, if entry 0 isn't already taking PE2

At most one task is dispatched per cycle. If nothing can go and the queue isn't empty, `stall` is raised. Rules 3 and 4 are the out-of-order paths.

## Results

### Synthesis (Cadence Genus, gsclib045, 0.4 ns clock)

0.4 ns is the tightest clock at which the design meets timing.

| Metric | Value |
|---|---|
| Clock | 400 ps (2.5 GHz), timing met (0 ps worst slack) |
| Critical path | 378 ps data path + 22 ps setup, 13 logic levels |
| Cell area | 2,883.7 µm² |
| Cells | 1,205 (210 flip-flops, 995 combinational) |

Full reports: [area](synthesis/reports/dispatcher_area.rpt), [timing](synthesis/reports/dispatcher_timing.rpt), [power](synthesis/reports/dispatcher_power.rpt), [QoR](synthesis/reports/dispatcher_qor.rpt).

### Transistor-level simulation (Spectre, 1 ns clock)

The gate-level schematic was built in Virtuoso from the netlist synthesized at a 2.6 ns clock (1,122 cells), since the 0.4 ns netlist was impractical to simulate at transistor level. It was then simulated in Spectre at a 1 ns clock with a directed test of 6 tasks.

| Metric | Value |
|---|---|
| Average power | 68.1 µW |
| Energy per cycle | 68.1 fJ |
| Time for 6 tasks | 44 ns (7.33 ns per task) |

The time per task describes this directed test, whose engine-completion pulses are fixed every 6 cycles. It is not the dispatcher's peak rate.

## Known limitation

The dispatch outputs, the queue dequeue and the engine busy update are all registered. For one cycle after a dispatch decision, the queue and busy flags still show the old state, so the same task can be dispatched twice. The fix is to make the dequeue and busy update combinational, or to hold dispatch for one cycle after each decision.

## Repository layout

```
README.md               This page
MODULES.md              Description of each module
images/                 Block diagram
tb/                     Testbench (tb_dispatcher.sv) and behavioural PE1/PE2 models
synthesis/reports/      Genus area, timing, power and QoR reports (0.4 ns run)
```

---

© Swajit Jain. All rights reserved.
