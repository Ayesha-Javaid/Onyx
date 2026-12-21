PI — Event-Driven Programmable I/O Processor
Architecture Notebook and Project README
Document version: 0.1
Status: Initial concept / architecture exploration
Last updated: 18 December 2026
Target: Jane Street Protocol Emulator ASIC Challenge, Tiny Tapeout IHP CMOS5L, 8 × 4 tiles
1. Project vision
Design a compact, open-source, general-purpose protocol-emulation ASIC.

The chip will execute programs loaded after fabrication. Those programs will define how the chip observes digital inputs, controls outputs, measures timing, manipulates data, and responds to external events.

The protocol must live in the program—not in dedicated UART, SPI, I2C, or other fixed protocol controllers.

The architecture should be capable of implementing:
- UART
- SPI
- I2C
- A custom protocol that was not anticipated when the hardware was designed
- Potentially more demanding protocols, subject to available I/O bandwidth and area
Working name: EPI — Event-Driven Programmable I/O Processor.

The name is provisional.
2. Core architectural idea
The current direction is a hybrid architecture combining three capabilities in one programmable system:
1. Programmable instruction execution: A sequencer fetches and executes instructions from writable program memory.
2. Event and timing subsystem: General-purpose hardware detects configured input events, tracks time, and makes events available to the execution engine.
3. Programmable datapath: Shared hardware resources perform data operations such as shifting, masking, comparison, arithmetic, and bit counting under program control.
These are not three separate protocol processors. They are cooperating parts of one general-purpose protocol execution engine.
Conceptual block diagram
                  External digital pins
                           |
                           v
                 +-------------------+
                 | GPIO / Pin control|
                 +---------+---------+
                           |
                +----------+-----------+
                |                      |
                v                      v
       +------------------+    +------------------+
       | Input sampling & |    | Output registers |
       | event detection  |    | and pin driving  |
       +---------+--------+    +---------^--------+
                 |                       |
                 v                       |
       +-------------------+             |
       | Event / timer     |             |
       | subsystem         |             |
       +---------+---------+             |
                 |                       |
                 v                       |
       +-----------------------------------------+
       |             Execution engine            |
       |                                         |
       | Program counter | Instruction decoder  |
       | Control/status registers                |
       | Branch and event-handling control       |
       +-------------------+---------------------+
                           |
                           v
       +-----------------------------------------+
       |           Programmable datapath         |
       |                                         |
       | General registers | ALU                 |
       | Shifter           | Bit/field logic     |
       | Counters          | Data movement       |
       +-------------------+---------------------+
                           |
                  +--------+--------+
                  |                 |
                  v                 v
          +---------------+  +---------------+
          | Program memory|  | RX/TX buffers |
          | (writable)    |  | / FIFOs       |
          +---------------+  +---------------+

             External programming interface
                 loads program and config
This is a conceptual diagram, not a finalized microarchitecture. The exact boundaries, buses, memory ports, and control signals remain open design questions.
3. How the programmable datapath will work
The datapath is not a fixed UART/SPI/I2C circuit. It is a collection of reusable hardware resources.

A program selects and sequences those resources by executing instructions.

For example, the same shifter could:
- Assemble incoming serial bits into a word.
- Serialize a word onto an output pin.
- Shift a command field into position.
- Extract fields from a captured bit sequence.
The same ALU and comparison logic could:
- Compare a received value against a command.
- Mask selected bits.
- Increment a counter.
- Check a simple checksum.
- Make a conditional branch decision.
The same timer and pin-control hardware could generate or measure timing for different protocols.
Instruction-to-datapath relationship
A simplified example:
LOAD   R0, RX_BUFFER
SHIFT  R0, LEFT, 1
AND    R0, R0, MASK
CMP    R0, EXPECTED
BRANCH NE, ERROR_HANDLER
The instruction decoder translates each instruction into control signals that select datapath operations, register sources and destinations, and execution flow.

The actual instruction syntax and encoding have not yet been designed.
Important distinction: programmable datapath versus microcode
We should not assume that every datapath operation needs its own microcode memory.

The initial concept is:
- A program is stored in writable instruction memory.
- The processor fetches and decodes program instructions.
- The decoder controls shared datapath resources.
- Complex operations may later be expressed as short instruction sequences or, if justified, as internal micro-operations.
Whether a separate microcode layer is worthwhile is an open question. It should only be added if it provides a measurable benefit in area, flexibility, or execution efficiency.
4. Event handling model
The architecture is intended to support both deferred and immediate event handling.
Deferred handling
1. Input/event hardware detects an event.
2. The event is recorded in a pending-event register or queue.
3. Normal program execution continues.
4. The program checks for or waits on the event and handles it when appropriate.
Immediate handling
1. Event hardware detects an event configured for immediate handling.
2. The event is marked for service.
3. The execution engine transfers control at a defined safe boundary.
4. The processor saves the necessary execution context.
5. An event routine executes.
6. The previous context is restored.
Immediate handling must not silently corrupt timing-critical output sequences. We will investigate non-interruptible regions, event priorities, bounded response latency, and event overflow behavior.

The implementation details are not yet finalized.
5. Design principles
The following principles will guide architecture decisions:
1. Protocol independence: No protocol-specific fixed controllers in the core.
2. Post-fabrication programmability: New behavior must be loadable after manufacturing.
3. Deterministic timing: The architecture must support predictable, cycle-based pin operations.
4. Event responsiveness: External transitions and timer events must be observable by programs.
5. Reusable datapath: Data operations should be shared across protocols.
6. Area awareness: Features must be justified against the 32-tile allocation.
7. Verifiability: Instruction behavior, timing, event handling, and pin behavior must be testable.
8. Honest evaluation: Distinguish simulation results, physical-design estimates, and measured silicon results.
6. Challenge constraints
Based on the challenge description supplied for this project:
Item	Constraint / information
Process	IHP 130nm CMOS5L
Tiny Tapeout allocation	8 × 4 tiles
Total allocation	32 tiles
Approximate nominal tile area	1.0 mm²
Digital pins	8 inputs, 8 outputs, 8 bidirectional
Clock	RP2350-generated; 60 MHz is acceptable
Reset	Active-low rst_n
I/O	Digital pins; 3.3 V on demo board
Program state	Must be reloaded after deselection/power-down
Submission deadline	18 January 2027
Required deliverables	Public RTL, tests, passing GDS and precheck, architecture/ISA documentation, assembler or toolchain, example programs, verification write-up
The challenge notes that the estimated pad round-trip delay and output frequency are estimates, not measured CMOS5L silicon results.

We must verify all final implementation details against the official challenge and Tiny Tapeout documentation before submission.
7. Initial development plan
Phase 1 — Architecture exploration
- Define the execution model.
- Define event semantics.
- Decide which operations belong in the datapath.
- Identify programming and data-transfer interfaces.
- Compare alternative architectures.
Phase 2 — ISA design
- Define instruction classes.
- Choose instruction width and encoding.
- Define registers and flags.
- Define branches, waits, timers, and event instructions.
- Write small example programs on paper.
Phase 3 — Microarchitecture
- Define program-memory organization.
- Design the fetch/decode/execute path.
- Design the datapath and register file.
- Design GPIO, timers, events, and FIFOs.
- Define reset and program-loading behavior.
Phase 4 — RTL and verification
- Implement modules incrementally.
- Write unit-level testbenches.
- Add integration tests.
- Use constrained-random and formal methods where appropriate.
- Run gate-level simulation.
Phase 5 — Physical implementation
- Synthesize early.
- Inspect mapped cell area and memory usage.
- Floorplan and run the Tiny Tapeout flow.
- Check timing, routing, and precheck.
- Optimize based on reports.
Phase 6 — Demonstration and research
- Implement UART, SPI, and I2C as programs.
- Implement at least one custom protocol program.
- Measure flexibility, timing, area, and resource usage.
- Document limitations and results.
- Prepare a research manuscript based on demonstrated contributions.
8. Open architectural questions
These are deliberately unresolved. We should answer them with reasoning and small experiments rather than prematurely locking in a design.
ID	Question	Why it matters
Q-01	Is the execution engine single-issue and sequential, with event-assisted control flow?	Defines the processor's fundamental execution model.
Q-02	Which events are supported in hardware?	Determines event detector complexity and generality.
Q-03	How are immediate events serviced safely?	Affects context saving and timing determinism.
Q-04	What datapath operations are primitive instructions?	Shapes the ISA and hardware cost.
Q-05	Is a separate microcode layer useful?	May add flexibility but also memory/control overhead.
Q-06	What is the program-loading interface?	Required for post-fabrication programmability.
Q-07	How much program memory and data buffering are needed?	Major area and protocol-capability tradeoff.
Q-08	How many execution contexts or engines are justified?	Affects concurrency, complexity, and area.
Q-09	What timing guarantees can instructions provide?	Central to cycle-accurate protocol emulation.
Q-10	How will pin direction and bidirectional turnaround be controlled?	Important for shared-bus protocols such as I2C.
9. Research notebook
For every significant decision, record:
- The problem being addressed.
- Candidate approaches.
- Advantages and disadvantages.
- The selected approach and rationale.
- Evidence: calculations, simulations, synthesis, or physical-design reports.
- Consequences and remaining limitations.
Do not describe an idea as a research contribution until implementation and evaluation provide evidence for it.
10. Version history
v0.1 — 18 December 2026
- Established EPI as the working project name.
- Recorded the hybrid direction: programmable execution, event/timing subsystem, and reusable datapath.
- Defined protocol independence as a core principle.
- Recorded deferred and immediate event handling as desired capabilities.
- Added challenge constraints, development phases, and open architecture questions.
- No ISA, instruction width, memory size, or final microarchitecture has been selected.