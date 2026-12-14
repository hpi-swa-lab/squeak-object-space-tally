# Process Lanes

![](_navigation.html)

[Gallery index](index.md) · referent **event** · extent **series** · **Look** (records while open)

> Which process has the CPU, which one wants it and does not get it, and what holds
> the whole VM?

A live chart of every Squeak process, one lane each, sampled every 5 ms. Built for
an XR OpenCode terminal whose keystrokes showed up a minute late while the 3D world
kept running: a question about scheduling and blocking, which no other tool in the
suite answers.

Journal: [2026-12-14](../../../journal/2026-12-14-process-lanes-a-live-scheduler-sampler.md).

**Open:** `SWA Process: Process Lanes`, XR `world > apps > Process Lanes`, or
`SWAProcessLanesMorph open`.

![Process Lanes: two terminal pumps at priority 30 waiting for the CPU while the XR world and Morphic share priority 40](../media/gallery-processlanes.png)

<!-- SCREENSHOT gallery-processlanes.png -- off-screen, records 22 s with the call watch on
| m path |
path := 'squeak-object-space-tally/doc/media/gallery-processlanes.png'.
m := SWAProcessLanesMorph new. m extent: 840 @ 520. m msPerColumn: 50.
[m sampler start. m watchCalls: #default. (Delay forSeconds: 22) wait. m step]
	ensure: [m stopWatching. m sampler stop].
(FileDirectory default fileExists: path) ifTrue: [FileDirectory default deleteFileNamed: path].
PNGReadWriter putForm: (m instVarNamed: 'form') onFileNamed: path.
-->

## The lanes

Top to bottom:

| Lane | Shows | Full height |
|---|---|---|
| VM stall | how late the sampler woke, coloured by cause | 100 ms |
| queues | depth of the Sensor event queue, the deferred UI messages, the XR frame actions; colour = deepest | 20 items |
| frame time | mean XR frame time per column (`SRWorld frameCount`); empty without a running world | 50 ms |
| one per process | the states sampled in the column, stacked by share | -- |

Processes sort by priority; ended ones sink to the bottom, the latest ended first. The
ticks along the top are whole 10 s of the wall clock, labelled with the time of day.

### Process states

| State | Read from | Means |
|---|---|---|
| run | `Processor preemptedProcess` | had the CPU at the sample |
| **ready** | in the ready list of its priority | runnable, but something above it has the CPU |
| sleep | `Delay` / `Duration` in the top frames | idles by choice |
| lock | `Mutex`, `Monitor`, `Semaphore>>critical:` | waits for another process |
| socket | `Socket*`, `WebSocket` | waits for the network |
| queue | `SharedQueue` | waits for a message |
| wait | any other semaphore | |
| suspended | no list | |

A label turns red after 1 s in ready or lock: starved, or contended. The idle process
is always ready and never turns red.

### VM stall causes

FFI and file primitives, BitBlt and GC stop every process at once, so the sampler
only sees the gap. Each late tick gets a cause:

| Cause | When |
|---|---|
| GC | the VM's GC milliseconds (params 8 + 10) cover half the lateness |
| FFI / file | a watched call that ended inside the gap covers half |
| idle | the process on the CPU is only resuming from a `Delay`: nothing ran, the OS woke the VM late |
| BitBlt | `Form`, `Canvas`, `BitBlt`, `GrafPort` in its top 3 frames |
| GL | `Rl*`, `SRRaylib*` in its top 3 frames |
| unknown | none of these |

BitBlt and GL are inferred from the stack, not timed. Every stall keeps the top 6
frames of the process on the CPU, shown in the report.

## The call watch

Menu `watch FFI + file calls`: `SWAExternalCallWatch` wraps every primitive-120
method of `SWATermKernel32`, `SWATermLibrary`, `SWATermLibc` and `SqliteLibrary`, and
the `StandardFileStream` / `FileDirectory` primitives -- 89 methods. Each wrapper
counts calls, total and longest time, and puts calls of 1 ms or more into a ring the
stall attribution reads. Open, lookup and directory calls also record their caller.
A second item adds `RlFunctions`, `OXRApi` and `AlFunctions`; they run thousands of
times per frame, so this one costs frame time.

- `SWAExternalCallWrapper` overrides `run:with:in:` without the capturing layer: two
  clock reads and the forward, 0.39 us per call.
- `vterm_screen:getCellAt:into:` is left out: one call per terminal cell, ~200 000 per
  second with two terminals, never long.
- A call's longest time includes time its process was preempted. Only a call matched
  to a stall held the VM.
- Clock: `Time millisecondClockValue`. `Time highResClock` reads different counters
  interpreted and jitted on the ARM64 VM; the microsecond clock steps by 1 to 2 ms.
- Wrappers leave with the window and before a snapshot
  (`SWAExternalCallWatch class>>shutDown:`).

## Filter

Two preferences under SqueakXR, as the GC Stats lane toggles:

| Preference | Default |
|---|---|
| Process Lanes: hidden lanes | `OpenCode sessions` -- comma-separated `match:` patterns |
| Process Lanes: hide ended processes | off -- ended processes sink instead |

Right-click a lane to hide its label. Hidden lanes are still sampled and stay in the
report; the header counts them.

## Report

Menu `report`, or over MCP, where it was mostly read:

```smalltalk
SWAProcessSampler running reportLast: 60
```

Per process the share of each state, the longest ended intervals with the method
they waited in, every process still waiting after 1 s with its stack, stall
milliseconds per cause, the longest stalls with their stacks, the call table and
the file callers. `running` searches `allInstances`: there is no registry, so a
stopped window leaves nothing behind.

## Cost

| | |
|---|---|
| sampler tick, ~15 lanes | 2.5 us, every 5 ms, at priority 79 |
| view step | ~1 ms at 5 Hz; a full repaint 8 to 22 ms |
| call watch | 0.39 us per watched call |

The sampler ring holds 3 min at 5 ms for 48 lanes (1.7 MB); intervals of 20 ms or
more and stalls of 10 ms or more are kept separately and last longer. Lanes of ended
processes are reused after 1 s once all 48 are taken.

## Not on the join

Like [GC Stats](gc-stats.md) and [Memory Stats](memory-stats.md), it has no
`crossRefKey`: lanes are processes, read against the other tools by clock. The
sites in the report are methods and could become keys; nothing projects them yet.

## Relatives

- [Trace](trace.md) -- per-process lanes too, but of wrapped calls, and without the
  states between them.
- [GC Stats](gc-stats.md) -- the heap over the same clock; Process Lanes takes the
  GC milliseconds from the same VM counters to name stalls.
- `SWALoopSwitchProbe` (`SWA-MessageTally`) -- the one-off precursor: how the
  Morphic and XR loops split one second, from the same `preemptedProcess` reading.

Known gaps:

- Socket time is visible as a state, not as calls.
- GL stalls are named from the stack; the graphics watch times them.
- A narrow window shows only the legend entries that fit before the `drop gone`
  button.
