# RV32I Processor: Single-Cycle and 5-Stage Pipelined Cores, with a Verification Environment

Two from-scratch RISC-V RV32I cores in Verilog that share the same building blocks: a single-cycle core (`riscv_core`) and a five-stage pipeline (`riscv_core_pipe`) with forwarding, load-use stalls and branch flushes. One layered, class-based SystemVerilog testbench verifies both: a constrained-random program generator, a spec-level reference model, a scoreboard, and functional coverage.

**Status:** all 37 RV32I integer instructions work, and FENCE/ECALL/EBREAK run as no-ops. `make regress` (seed 1) passes on both cores:

| | Single-cycle | Pipelined |
|---|---|---|
| Directed programs | 9 of 9 | 9 of 9 |
| Programs checked against the reference model | 681 | 681 |
| Instructions compared, mismatches | 94,008, 0 | 91,203, 0 |
| Cycles, CPI | 94,008, 1.00 | 111,611, 1.22 |
| Functional coverage | 276 of 276 bins | 276 of 276, plus 44 of 44 pipeline bins |

The 681 programs are 9 directed, 500 random, and 172 runs that are reset partway through and then restarted. The two cores retire different instruction counts because a reset after N cycles cuts each one off at a different instruction.

The 10 unit testbenches, lint and the smoke test also pass. On the pipelined core, two longer runs (seeds 2027 and 31337, 2,000 random programs each) compared another 732,978 instructions with 0 mismatches. `make mutate` injects 21 bugs, and all 21 are caught. Logs: [regression and long runs](docs/regression_seed1.txt), [mutation test](docs/mutation_results.txt).

[RECAP.md](RECAP.md) is the block-by-block build log.

## Single-cycle core

```
          +------+    pc     +-----------+  instr
   +----->|  PC  |---------->| instr_mem |------------+---------------------------+
   |      +------+     |     +-----------+            |                           |
   |                   |                     opcode/funct3/funct7[5]       rs1,rs2,rd
   |                   |                              v                           v
   |                   |                        +-----------+  reg_write   +------------+
   |                   |                        |  control  |------------->|  reg_file  |
   |                   |                        +-----------+              +------------+
   |                   |     imm_type    alu_src, alu_a_src, alu_control      |rs1   |rs2
   |                   |   +---------+         |                              |      |
   |                   |   | imm_gen |--imm----+-------+                      |      |
   |                   |   +---------+         |       v                      v      v
   |                   |                       |  +---------+  A = pc|rs1  +-------------+
   |                   +-----------------------|->|   ALU   |<-------------| branch_unit |--taken
   |                   |                       |  +---------+  B = imm|rs2 +-------------+
   |                   |                       |       | alu_result
   |                   |                       |       v
   |                   |                       |  +----------+ read_data
   |                   |                       |  | data_mem |----------+
   |                   |                       |  +----------+          v
   |                   |                       |              +--------------------+
   |                   +--> pc+4 --------------|------------->| writeback mux      |--> rd_data
   |                   |                       |              | ALU / mem / pc+4   |
   |                   +--> pc+imm (JAL, taken branch)        +--------------------+
   |                                 |
   +---- next-PC mux: pc+4 | pc+imm | (rs1+imm) & ~1 (JALR)
```

- **Fetch:** `pc` holds the PC register, and `instr_mem` (256 words) reads `instr = mem[pc[9:2]]` combinationally.
- **Decode:** `control` is a two-level decoder. The main decoder maps the opcode to a class plus `alu_op`, and the ALU decoder maps funct3/funct7[5] to the ALU code. `reg_file` reads combinationally and writes on the posedge. `imm_gen` builds the I/S/B/U/J immediates.
- **Execute:** the ALU takes A = rs1 or PC (AUIPC) and B = rs2 or the immediate. It supports ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU and PASS_B (LUI). `branch_unit` compares rs1/rs2 for the six branch conditions, separate from the ALU.
- **Memory:** `data_mem` is 1 KB, byte-addressed and little-endian, with sb/sh/sw and lb/lh/lw/lbu/lhu.
- **Writeback:** ALU result, load data, or PC+4 (JAL/JALR).
- **Next PC:** PC+4. Or PC+imm for JAL and taken branches, from its own adder. Or `(rs1+imm) & ~1` for JALR, using the ALU result.

The only clocked state is the PC, the register file and data memory. Everything else is combinational, so the critical path is the load: PC → instr_mem → reg_file → ALU → data_mem → writeback mux → register file input.

## Pipelined core

```
      IF            |IF/ID|          ID           |ID/EX|          EX            |EX/MEM|    MEM     |MEM/WB|  WB
                    |     |                       |     |                        |      |            |      |
 +----+  +--------+ |     | +---------+           |     | +--------+   +-------+ |      | +--------+ |      | +-----+
 | PC |->| instr  |-|---->| | control |---------->|---->| |forward |-->|  ALU  |-|----->| |  data  |-|----->| | mux |
 +----+  |  mem   | |     | | reg_file|           |     | | muxes  |   +-------+ |      | |  mem   | |      | +-----+
   ^     +--------+ |     | | imm_gen |           |     | +--------+-->|branch | |      | +--------+ |      |    |
   |                |     | +---------+           |     |   ^    ^     | unit  | |      |            |      |    |
   |                |     |      ^                |     |   |    |     +-------+ |      |            |      |    |
   |                |     |      |                |     |   |    |         |     |   |  |            |      |    |
   |                |     |      |                |     |   |    +---------|-----|---+  | EX/MEM -> EX      |    |
   |                |     |      |                |     |   +--------------|-----|------|-- WB -> EX -------|----+
   |                |     |      +----------------|-----|------------------|-----|------|-- WB -> ID bypass, |----+
   |                |     |                       |     |                  |     |      |    register write  |
   +--- redirect: taken branch or jump, target from EX --------------------+     |      |                   |
```

| Hazard | What the core does | Cost |
|---|---|---|
| Result needed by the next instruction or the one after | `forward_unit` selects EX/MEM or WB in EX. EX/MEM wins if both match | 0 |
| Result needed three instructions later | WB->ID bypass, because `reg_file` writes at the clock edge | 0 |
| Load result needed by the next instruction | `hazard_unit` holds the PC and IF/ID and puts a bubble in ID/EX | 1 cycle |
| Taken branch, JAL, JALR | Predict not taken, resolve in EX, squash the two younger instructions | 2 cycles |
| Branch not taken | Nothing to undo | 0 |

Every stage carries a valid bit. A bubble is `valid = 0` with all write enables off. The pipelined core reuses the single-cycle core's `pc`, `instr_mem`, `control`, `reg_file`, `imm_gen`, `alu`, `branch_unit` and `data_mem` unchanged.

A pipeline trades CPI for clock speed. In the directed programs CPI ranges from 1.09 (`t_alu`) to 1.83 (`t_jump`, almost all jumps). Neither core has been synthesized, so there is no measured Fmax or speedup.

## Observation port

Both cores have the same ports: `dbg_valid, dbg_pc, dbg_instr, dbg_reg_write, dbg_rd, dbg_rd_data, dbg_mem_write, dbg_mem_addr, dbg_mem_wdata, dbg_mem_size`. They describe the instruction that retires at the next rising edge. In the single-cycle core that is the current instruction. In the pipeline it is the one in WB, and `dbg_valid = 0` marks a bubble. The testbench monitor uses only this port, which is why one environment can check both designs.

All RTL in `src/` is written to be synthesizable, and simulation-only initialization is wrapped in `` `ifndef SYNTHESIS``.

## Repository layout

```
src/            shared RTL: pc, reg_file, alu, imm_gen, instr_mem, data_mem, control, branch_unit
                riscv_core (single-cycle top)
                riscv_core_pipe (pipelined top), forward_unit, hazard_unit
test/           module testbenches (*_tb.sv), core_smoke_tb, core_tb (directed), random_tb (class-based top)
                pipe_checks.sv: assertions and coverage bound into the pipelined core
test/env/       class-based environment: riscv_if, retire_txn, instr_txn (+program_txn), generator,
                driver (+mem_backdoor), monitor, ref_model, scoreboard, coverage, env, riscv_env_pkg
tests/          directed programs: t_*.s source, .hex image, .lst encoding table, .exp expected values
tests/unit/     smoke program and instr_mem test image
scripts/        asm.py: two-pass RV32I assembler (no RISC-V toolchain needed)
                mutate.py: injects bugs into a copy of the pipelined RTL and checks they are caught
docs/           study guide, regression, coverage and mutation snapshots
RECAP.md        per-block build log: design, bugs hit, how each block was tested
```

## How to run

On NC State Grendel (Questa 2026.1). The `module` command needs a login shell; in scripts, use `bash -lc 'module load questa; make ...'`.

```sh
module load questa
make regress                                   # everything, both cores, parts in parallel
make units                                     # all module testbenches
make control                                   # one module testbench
make directed CORE=riscv_core_pipe             # 9 directed programs, one PASS/FAIL line each with CPI
make random CORE=riscv_core_pipe SEED=7 NUM_RANDOM=2000
make mutate                                    # inject 21 bugs into the pipelined core
make help
```

- `CORE=riscv_core` (default) or `CORE=riscv_core_pipe` selects the design for `directed` and `random`.
- `OUT=<dir>` is the build directory, `sim/$(CORE)` by default. Runs with different `OUT` values can go at the same time; two runs sharing one would fight over the library.
- `JOBS=<n>` sets how many regression parts run at once (default 6).
- `SIM_TIMEOUT=<seconds>` kills a simulation that hangs (default 1800). It then counts as a failure.
- `MUT_OUT=<dir>` (environment variable) moves the mutation builds off the network drive.

Plusargs for `random_tb`: `+SEED=`, `+NUM_RANDOM=`, `+NO_DIRECTED`, `+TRACE` (prints every retired instruction). Pass extras with `PLUSARGS="+TRACE"`. `make random` also writes a bin-by-bin report to `$(OUT)/coverage_bins.txt`.

Assembling programs needs only Python 3: `python3 scripts/asm.py tests/t_alu.s` writes `t_alu.hex`, `t_alu.lst` (address, word, decoded fields) and `t_alu.exp` (from `#@ x5 0x1234` / `#@ mem 0x100 0x1234` comments).

**Icarus Verilog fallback:** `make icarus_alu` (or any unit) and `make icarus_directed` use `iverilog -g2012` for the plain-module testbenches. They aren't tested here because Icarus isn't installed on Grendel. The class-based environment (`make random`) needs Questa.

## Instruction support

| Class | Instructions | Notes |
|---|---|---|
| R-type | add sub sll slt sltu xor srl sra or and | |
| I-type ALU | addi slti sltiu xori ori andi slli srli srai | instr[30] selects SRA only for shifts; in other I-type ops it is immediate bit 10 |
| Loads | lb lh lw lbu lhu | sign/zero extension per spec |
| Stores | sb sh sw | |
| Branches | beq bne blt bge bltu bgeu | condition from `branch_unit`, target pc+imm |
| Upper imm | lui auipc | LUI uses ALU PASS_B; AUIPC uses ALU A = PC |
| Jumps | jal jalr | rd = pc+4; JALR target bit 0 cleared |
| System | fence ecall ebreak | decoded as no-ops (no side effects) |
| Not supported | CSRs, M/A/F/C extensions, interrupts, exceptions | unknown opcodes drive all control signals to 0 |

## Assumptions and memory map

- **Harvard memories.** Instruction memory is 256 words (1 KB) and data memory is 1 KB, as separate arrays both starting at address 0. Addresses wrap on bits [9:0].
- **Aligned accesses only.** Halfword addresses are even and word addresses are multiples of 4. The PC is always word-aligned. Misaligned accesses aren't detected and give undefined results.
- **No exceptions or traps.** Illegal encodings aren't flagged (for example, an R-type funct7 other than 0x00/0x20 decodes as the base op).
- **Reset** is synchronous for the PC and asynchronous for the register file, which clears x1–x31. Data memory isn't cleared by reset (it's zeroed at simulation start) and isn't written while reset is held.
- **Test convention.** Programs end with `beq x0, x0, 0` and write `0x600D` to `0x3FC` on success (`0xBAD` on a self-detected failure).

## Verification methodology

Five layers, each catching what the one before can't:

1. **Module testbenches** (`test/*_tb.sv`). `control_tb` checks the full output vector for every instruction class and all 119 undefined opcodes. `forward_unit_tb` and `hazard_unit_tb` are exhaustive over register numbers 0-3 and every control input, and also check that all 5 register bits are compared. `pc_tb` checks synchronous reset, loading and holding.
2. **Directed programs** (`tests/t_*.s`, `test/core_tb.sv`). Nine programs: ALU edge cases, loads/stores and byte order, branches, jumps, Fibonacci, factorial, array sum, bubble sort, and `t_hazard`, which walks through every forwarding, stall and flush case. Expected values are annotated next to the code.
3. **Constrained-random, reference-model checking** (`test/env/`, `test/random_tb.sv`). A UVM-style layered environment in plain SystemVerilog classes:
   - The **generator** builds legal random programs that always end. Loads and stores use a reserved base register. JALR is emitted as an `auipc`+`jalr` pair so its target is known. Loops have a counter that only the loop itself writes. Sources are biased toward the last two destination registers to provoke hazards. Short address sequences feed a just-computed or just-loaded base into a load, store or JALR.
   - The **driver** loads each program through an abstract backdoor class that the top module implements, which keeps `src/` free of testbench code. About a third of the random programs are first reset mid-run, and the driver checks that nothing in flight writes memory or survives in a register.
   - The **monitor** samples the observation port through a clocking block and skips bubbles.
   - The **scoreboard** steps an independent, spec-level **reference model** for every retirement and compares PC, instruction, register write (including the register number) and store. At the end of each program it compares the full register file and data memory. The verdict is CLEAN only if every program that was sent also finished.
   - The **coverage** collector has 10 covergroups, 276 bins.
4. **Pipeline assertions and coverage** (`test/pipe_checks.sv`). The scoreboard sees only results. The 12 assertions check the mechanism: the core stalls exactly when it must, flushes squash, bubbles are inert. The 44 bins show that every forwarding path, stall cause, redirect kind and reset-in-flight case really happened.
5. **Testing the tests** (`make mutate`). Each of 21 mutants breaks one thing in a copy of the pipelined RTL, and all 21 are caught. An unmodified control run stays clean. Three mutants only waste cycles and compute correct results, so only an assertion can see them. A simulation that did not run is retried once and never counts as a catch. See [docs/mutation_results.txt](docs/mutation_results.txt).

An independent review of the testbench then looked for bugs that all of this would miss. It found none in the RTL and several gaps in the tests. RECAP Step 8 lists them with the fixes.

Bin-level coverage reports: [single-cycle](docs/coverage_report_seed1.txt), [pipelined](docs/coverage_report_pipe_seed1.txt).

## Known limitations

- Coverage does not gate the regression. It is reported, but a drop below 100% would not fail `make regress`.
- The reference model was written alongside the RTL, so a shared misreading of the spec could hide in both. The official RISC-V architecture tests have not been run yet.
- No synthesis run has been done on either core, so there are no area or Fmax numbers. The memories read combinationally; an FPGA block RAM or SRAM macro would need a registered read and a changed pipeline.
- The branch policy is a fixed predict-not-taken with a two-cycle penalty. There is no branch predictor.
- No misaligned-access or illegal-instruction detection, and no CSRs, interrupts or privilege modes. The pipeline therefore has no precise-exception logic.
- Random loops are not nested, run at most a few passes, and use bne, blt, bltu, bge or `jal` to close. Backward beq and bgeu are covered by the directed programs.
- A large share of retired random instructions is the register-initialization prologue (`lui`+`addi` for x1..x30), so opcode counts favor LUI/ADDI.
- The reference model shares the platform's memory size and address wrapping with the DUT (not ISA rules), and only aligned accesses are generated.
- `reg_file_tb` has only three checks; the register file is mostly checked through the core-level tests.
- The Icarus targets have not been tested, because Icarus isn't installed on Grendel.
