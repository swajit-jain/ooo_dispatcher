# Module descriptions

The design has four modules. `dispatcher` is the top level and contains the other three. Everything runs on one clock with an active-high asynchronous reset.

## dispatcher (top level)

**Interface**

| Signal | Direction | Width | Meaning |
|---|---|---|---|
| `clk`, `rst` | in | 1 | Clock and reset |
| `task_in` | in | 16 | New task descriptor |
| `enqueue` | in | 1 | Push `task_in` into the queue this cycle |
| `pe1_done`, `pe2_done` | in | 1 | The engine has finished its current task |
| `pe1_task`, `pe2_task` | out | 16 | Task being sent to each engine |
| `pe1_start`, `pe2_start` | out | 1 | One-cycle pulse: a task is being sent to this engine |
| `stall` | out | 1 | The queue has tasks but none could be dispatched this cycle |
| `full` | out | 1 | The queue is full; new tasks are refused |

**What it does**

Each cycle the dispatcher looks at the two oldest tasks in the queue (entries 0 and 1). For each one it asks `dep_checker` whether the task is ready and `engine_tracker` whether the engine that task needs is free. It then picks at most one task using the fixed priority in the README's dispatch rule: entry 0 first, entry 1 only if entry 0 can't go to that engine.

When a task is picked, the dispatcher on the next clock edge:

- sends the full descriptor to the chosen engine and pulses that engine's start signal
- tells `engine_tracker` the task's ID and generation, so they can be recorded when the engine finishes
- tells `task_queue` which entry to remove

If the queue isn't empty and nothing could be picked, it raises `stall` for that cycle instead.

## task_queue

**Interface:** a 16-bit task input with an enqueue strobe; the two oldest entries as outputs; two dequeue strobes (one for entry 0, one for entry 1); `full`, `empty` and a 4-bit occupancy count.

**What it does**

An 8-entry queue that keeps tasks in arrival order, with the oldest at entry 0. Unlike a plain FIFO, it can remove either of its two oldest entries:

- Removing entry 0 shifts every entry forward by one.
- Removing entry 1 leaves entry 0 in place and shifts the rest forward, so the blocked head keeps its position.

A new task can be added in the same cycle as a removal; it goes into the slot freed at the back. A push to a full queue is ignored, and the outputs read as zero when the corresponding entry is empty.

## dep_checker

**Interface:** the two oldest task descriptors in; the per-ID done flags and per-ID completion generations from `engine_tracker` in; one ready signal per task out.

**What it does**

Purely combinational. For each of the two tasks it decides whether the task may run:

- A task with no dependency is always ready.
- A task with a dependency is ready only if the task it depends on is marked done **and** the generation recorded for that completion equals the task's `dep_gen` field.

The generation check is what makes ID reuse safe: if a later task with the same ID has since completed, its generation won't match and the waiting task stays blocked.

## engine_tracker

**Interface:** the start pulses from the dispatcher, the done pulses from the engines, and the ID and generation of the task on each engine in; the two busy flags, 8 done flags and 8 completion generations out.

**What it does**

Keeps the state the dispatcher needs to make its decisions:

- **Busy flags.** Each engine has a two-state flag: it becomes busy on a start pulse and free again on its done pulse.
- **Done flags.** One bit per task ID. It is cleared when a task with that ID starts, so a reused ID never looks finished early, and set when that task's engine reports done.
- **Completion generations.** One 4-bit value per task ID, recording the generation of the most recent task with that ID to finish. `dep_checker` compares this against each waiting task's `dep_gen`.

## Testbench

The testbench is in [tb/](tb/). The design was simulated in Xcelium with behavioural models of PE1 and PE2 ([pe1.sv](tb/pe1.sv), [pe2.sv](tb/pe2.sv)), which take a random 2 to 10 cycles per task and then pulse done. The directed test sends 6 tasks: independent tasks on each engine, and tasks that depend on an earlier task, so the dependency check and the out-of-order path are both exercised.
