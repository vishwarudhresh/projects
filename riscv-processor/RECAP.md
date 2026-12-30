# Build Recap

One entry per completed block. Earlier modules (pc, reg_file, alu, imm_gen, instr_mem, data_mem) are covered in the separate recap document; Step 0 audit changes are summarized first.

---

## Step 0: Audit fixes to existing modules

- **data_mem**: `read_data = 0` at the top of the read block (it used to hold its value when `mem_read=0`, which infers a latch). Address masked to `addr[9:0]`, so it can't index outside the 1 KB array. Zero-init moved inside `` `ifndef SYNTHESIS``.
- **instr_mem**: program file from `+PROGRAM=<file>` (default `program.hex`). Every word is set to NOP (`0x00000013`) before `$readmemh`, so a short program leaves NOPs, not `x`. Index is `pc[9:2]`.
- **alu**: added `4'b1010` PASS_B (result = operand_b), used by LUI.
- **Repo**: `.gitignore` for `sim/` and `work/`. Self-checking testbenches for alu, data_mem, instr_mem, imm_gen.

**Bug hit:** Questa's `vsim -l log` *appends* to an existing log, so PASS lines from an older run showed up again. The Makefile now deletes the log first. Otherwise an old PASS could hide a new FAIL.

---

## Step 1: Control unit (`src/control.v`) and branch unit (`src/branch_unit.v`)

**What it does.** Control turns the instruction's opcode/funct3/funct7[5] into the datapath's select and enable signals. The branch unit compares rs1 and rs2 and tells the PC logic whether a branch is taken.

**Key code.**
```verilog
// main decoder: default everything, then override per opcode
reg_write = 0; ... alu_op = AOP_ADD;
case (opcode)
  OP_I:     begin reg_write = 1; alu_src = 1; alu_op = AOP_FUNCT; end
  OP_AUIPC: begin reg_write = 1; alu_src = 1; alu_a_src = 1; imm_type = IMM_U; end
  ...
// ALU decoder: bit 30 means SUB only for R-type
3'b000: alu_control = (opcode == OP_R && funct7_5) ? ALU_SUB : ALU_ADD;
3'b101: alu_control = funct7_5 ? ALU_SRA : ALU_SRL;
```

**Inputs/outputs.** In: `opcode[6:0], funct3[2:0], funct7_5`. Out: `reg_write, alu_src, alu_a_src, mem_read, mem_write, branch, jump, jalr, mem_to_reg[1:0], imm_type[2:0], alu_control[3:0]`. The branch unit takes `rs1, rs2, funct3` and outputs `taken`.

| Instr | rw | alu_src | alu_a_src | mem_rd | mem_wr | br | jump | jalr | m2r | imm | alu_op |
|---|---|---|---|---|---|---|---|---|---|---|---|
| R | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 00 | – | 10 |
| I-arith | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 00 | I | 10 |
| load | 1 | 1 | 0 | 1 | 0 | 0 | 0 | 0 | 01 | I | 00 |
| store | 0 | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 00 | S | 00 |
| branch | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 00 | B | 01 |
| LUI | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 00 | U | 11 |
| AUIPC | 1 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 00 | U | 00 |
| JAL | 1 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 10 | J | 00 |
| JALR | 1 | 1 | 0 | 0 | 0 | 0 | 1 | 1 | 10 | I | 00 |

**Combinational vs sequential.** Both are purely combinational (`always @(*)`, blocking assignments). In a single-cycle CPU the control signals must be valid in the same cycle the instruction is fetched, so there is no state to keep.

**Concepts.**
- Two-level decoding. The main decoder only knows the instruction *class*. The ALU decoder adds funct3/funct7, which keeps each case statement small.
- Latch avoidance. Every output gets a default at the top of the block, so any path through the `case` assigns everything.
- `funct7_5` (instr[30]) means different things in different formats. In R-type it is funct7. In OP-IMM it is immediate bit 10, except for `srai`, where the spec puts the SRA/SRL select there.
- Branch comparison happens outside the ALU, so the ALU's `zero` flag isn't needed. Signed vs unsigned compares use `$signed()`.

**Bugs hit / design notes.** None in simulation. The trap the testbench guards against is decoding `addi x1, x0, -1` as SUB because its bit 30 is 1. The `addi-` check covers that. FENCE/ECALL/EBREAK drop into `default`, so they are NOPs. R-type funct7 values other than 0000000/0100000 (e.g. the M extension's 0000001) are not rejected. They decode as the base op, since there is no illegal-instruction trap.

**How it was tested.** `test/control_tb.sv` (169 checks) is table-driven. It compares the full output vector per instruction, sweeps all funct3 values for load/store/branch, and checks that every one of the 119 undefined opcodes drives all zeros. `test/branch_unit_tb.sv` (17 checks) covers signed/unsigned boundaries (-1 vs 1, 0x80000000 vs 0x7FFFFFFF, equality for bge/bgeu).

**Interview sentence.** "I split control into a main decoder for the instruction class and an ALU decoder for the operation, and I made sure bit 30 only means SUB for R-type, because in an I-type it's part of the immediate, so a naive decoder turns `addi -1` into a subtract."

---

## Step 2: Top module (`src/riscv_core.v`) and assembler (`scripts/asm.py`)

**What it does.** Connects pc, instr_mem, control, reg_file, imm_gen, alu, branch_unit and data_mem into a single-cycle datapath. Each cycle one instruction goes through fetch, decode, execute, memory and writeback, and the PC register updates at the clock edge. `asm.py` turns `.s` files into `.hex` plus a `.lst` encoding table, because there's no RISC-V toolchain on Grendel.

**Key code.**
```verilog
wire [31:0] alu_a = alu_a_src ? pc_cur  : rs1_data;   // AUIPC uses PC
wire [31:0] alu_b = alu_src   ? ext_imm : rs2_data;
assign rd_data = (mem_to_reg == 2'b01) ? read_data : (mem_to_reg == 2'b10) ? pc_plus4 : alu_result;
assign pc_nxt  = jalr ? (alu_result & ~32'd1) :
                 (jump || (branch && taken)) ? pc_target : pc_plus4;
```

**Inputs/outputs.** In: `clk, reset`. Out: the observation port `dbg_pc, dbg_instr, dbg_reg_write, dbg_rd, dbg_rd_data, dbg_mem_write, dbg_mem_addr, dbg_mem_wdata, dbg_mem_size`. It shows what the current instruction will commit at the next rising edge. The ports are prefixed `dbg_` so they can't be confused with internal nets.

**Combinational vs sequential.** Only three things are clocked: the PC register, the register file write, and the data memory write. Everything between them is combinational, so the clock period has to cover the longest path. For a load that is PC → instr_mem → reg_file read → ALU → data_mem read → writeback mux → reg_file input.

**Concepts.**
- Single-cycle datapath and its critical path (the load path above).
- Two adders for the PC. `pc + imm` for JAL and branches is separate from the ALU, so the ALU can compute `rs1 + imm` for JALR, and branches don't need the ALU at all.
- JALR clears bit 0 of the target, as the spec requires.
- Harvard memory. Instruction and data memories are separate arrays, so a store can never overwrite code. Both are 1 KB and wrap on address bits [9:0].
- Two-pass assembler. Pass 1 collects label addresses, which needs pseudos like `li` expanded first because they change instruction count. Pass 2 encodes, now that every label is known. `li` splits a constant into `lui hi` + `addi lo`, rounding `hi` up when `lo` is negative.

**Bugs hit / fixes.** None in the RTL. The assembler's first listing printed every word as R-type fields, which is useless for checking an I/S/B/J encoding by eye. It now decodes per format and prints the immediate.

**How it was tested.** `asm.py --selftest` checks 18 encodings against known values. `test/core_smoke_tb.sv` runs `tests/unit/smoke.s` (addi with negative imm, add, sw/lw, lui, auipc, taken beq, jal, jalr return) and checks 10 registers plus the final PC.

**Interview sentence.** "The single-cycle core has one clock edge per instruction and only three state elements: PC, register file and data memory. Branch and JAL targets get their own adder, so the ALU stays free for JALR's `rs1 + imm`."

---

## Step 3: Directed assembly tests (`tests/t_*.s`)

**What it does.** Eight hand-written programs. Four cover instruction classes (`t_alu`, `t_ldst`, `t_branch`, `t_jump`) and four are small algorithms (`t_fib`, `t_fact`, `t_sum`, `t_bubble`). Every program ends by writing the signature `0x600D` to `0x3FC` and spinning on `beq x0, x0, 0`. The algorithm and branch tests also check themselves and jump to `fail` (signature `0xBAD`) on a wrong answer.

**Key idea.** Expected results live next to the code that produces them:
```asm
        sra   x12, x4, x20              #@ x12 0xFFFFFFFF  SRA of a negative value
        lw    x14, 4(x2)                #@ x14 0x5678007F
        nop                             #@ mem 0x100 0x8899CCBB
```
`asm.py` collects the `#@` annotations into `tests/<name>.exp`, which `core_tb` checks. The `.lst` file is the encoding table: address, word, decoded fields and immediate.

**What each test targets.**
- `t_alu`: all 10 R ops and 9 I ops. Shift by 0, 31 and 33 (only the low 5 bits count). SRA of negative and positive values. SLT/SLTU with `0xFFFFFFFF` vs 1. `addi` with a negative immediate. Writes to x0 by addi/add/lui.
- `t_ldst`: little-endian byte order. lb/lh sign extension vs lbu/lhu zero extension. sb/sh changing only their own bytes inside a word. Negative offset. Highest data word.
- `t_branch`: each branch taken and not taken going forward (including equal operands for bge/bgeu, and blt vs bltu on the same registers), plus a backward loop per branch type with exact iteration counts.
- `t_jump`: forward, backward and no-link `jal`. `jalr` call and return. `jalr` with an odd target, to check bit 0 gets cleared. `lui`, `auipc`, and `0xDEADBEEF` built from `lui 0xDEADC` + `addi -273`.
- `t_fact`: uses a `mul` subroutine (repeated addition) called with `jal`/`ret`.

**Concepts.** Self-checking tests. Little-endian layout. `lui`/`addi` rounding: `addi` sign-extends its 12-bit immediate, so when bit 11 of the constant is 1 the upper part must be rounded up by one.

**Bugs hit.** In my own annotations, not the RTL. The first version of the annotation parser rejected trailing comments after the value. A `#@` inside a prose comment was also read as an annotation.

---

## Step 4: Directed testbench (`test/core_tb.sv`, `make directed`)

**What it does.** Loads one program (`+PROGRAM=`), releases reset, and runs until the PC hasn't changed for 3 cycles (the final spin) or `+MAX_CYCLES` runs out. Then it checks the signature and every line of `+EXPECT=` by peeking into `dut.u_rf.register[]` and `dut.u_dmem.mem[]`, and prints one `RESULT: PASS/FAIL` line. `make directed` runs all eight and prints a summary.

**Key code.**
```systemverilog
@(negedge clk) reset = 0;                       // never change reset at the active edge
while (cycles < max_cycles && stable < 3) begin
    @(negedge clk); cycles++;
    stable = (dut.dbg_pc == prev_pc) ? stable + 1 : 0;
    prev_pc = dut.dbg_pc;
end
```

**Concepts.**
- Race-free stimulus. Changing a signal in the same time step as the clock edge gives a different result depending on which process runs first. Driving on the negedge avoids that.
- Termination by a stable PC instead of a fixed cycle count, so one testbench works for every program.
- Testbench code may use hierarchical references into the design. Design code never does.

**Bugs hit / fixes.** The first run reported 5/8 failing, but the signature passed in all eight. The `.exp` file writes register numbers in decimal and the testbench read them with `%h`, so `x10` was checked as `x16`. Fix: parse line by line with `$sscanf("reg %d %h")` / `$sscanf("mem %h %h")`, and flag lines that are neither. The lesson: when the signature passes but the value checks fail, suspect the checker first.

**How it was tested.** 8/8 pass. Mutation check: I injected four bugs into a copy of the RTL and confirmed the right test fails for each.

| Injected bug | Caught by |
|---|---|
| bit 30 means SUB for I-type too | all 8 (every `li`/`addi` with negative imm breaks) |
| `lb` zero-extends | t_ldst |
| `bge` implemented as `>` | t_branch |
| JALR target bit 0 not cleared | t_jump |

**Interview sentence.** "Each directed program carries its own expected results as annotations next to the code and signs off with a memory signature, and I checked the tests could find bugs by injecting four into the RTL and confirming the right test failed each time."

---

## Step 5: Layered class-based testbench (`test/env/`, `test/random_tb.sv`)

Plain SystemVerilog classes in one package (`riscv_env_pkg`), connected by mailboxes, with UVM-style build → connect → run → report phases. Each component maps one-to-one to a UVM part (noted per entry), so a later port is mostly renaming.

```
generator --gen2drv--> driver --(backdoor load + reset)--> riscv_core
                         |                                     | dbg_* port
                         +--drv2sb--+              riscv_if <--+
                                    v                  |
            scoreboard (ref_model) <--mon2sb-- monitor --mon2cov--> coverage
```

**Design change made for this step (RTL):** `riscv_core` now gates the data-memory write with `!reset`. While reset is held, the PC sits at 0, so a store there would rewrite memory every reset cycle and corrupt the memory image the driver preloads. `data_mem` itself is unchanged.

### 5.1 `riscv_if.sv`: interface (UVM: virtual interface)
- **What:** bundles clk, reset and the nine `dbg_*` signals. The `mon_cb` clocking block samples with `#1step`, meaning the value just *before* the rising edge, which belongs to the instruction committing at that edge.
- **Comb/seq:** none. It's wiring, plus a sampling definition.
- **Concept:** clocking blocks remove testbench/DUT races. The monitor never sees a value that changed in the same time step as the edge.

### 5.2 `instr_txn.sv`: `instr_txn` and `program_txn` (UVM: sequence item / sequence)
- **What:** one random instruction with `rand kind, opcode, rd, rs1, rs2, funct3, funct7, imm` and an `encode()` function. `program_txn.build_random()` assembles: a prologue (x31 = 0x200, x1..x30 = interesting values via lui+addi), the random body, and a final `beq x0,x0,0`.
- **Key constraints:**
  - `rd != 31`. x31 is the data base pointer, so loads/stores use `rs1 == 31` with aligned offsets in [-512, 508] and always hit the 1 KB data memory. Half of them fall in a 64-byte window, so loads read back earlier stores.
  - Branch/JAL `imm` is in [4, (len-1-idx)*4] and word-aligned: always forward and inside the program, so no loops. Offsets are weighted 75% toward short skips (4–16 bytes).
  - JALR is emitted as `auipc rs1, 0; jalr rd, imm(rs1)`, so its target is known when the program is generated. `imm[0]` is random, to check the `& ~1`.
  - `dist` weights over-sample extremes: I-imm -2048/-1/0/2047, shift 0/31, U-imm 0/0xFFFFF/0x80000.
- **Bug hit:** a 20-program trial timed out. The trace showed a forward `bne` landing on the *jalr* half of a pair. That skipped the `auipc`, so `jalr` used a stale prologue value of rs1 and jumped back into the prologue: an infinite loop. The DUT and the model agreed, so the scoreboard stayed clean and only the driver's timeout noticed. Fix: `fix_pair_targets()` moves any branch/jump target that lands on a pair's jalr back one word, onto its auipc. That target is still strictly forward.
- **Concept:** constraints can be legal one instruction at a time and still produce an illegal *program*. Properties that span instructions need a program-level pass.
- **Stimulus-quality fix:** with uniform offsets, forward branches skipped most of each body: 71% of random retirements were the 61-instruction prologue, about 25 body instructions per program. Weighting offsets toward short skips raised executed body instructions 2.25× (12.3k → 27.7k per 500 programs) and more than doubled loads and stores. Mutation detection rose with it (sh wrong-byte 24 → 42 of 100 programs). Lesson: check *what actually executed*, not just what was generated.

### 5.3 `generator.sv` (UVM: sequencer + sequence)
- **What:** sends the 8 directed `.hex` programs, then `num_random` random programs, into a bounded mailbox (size 1, so it stays one program ahead). It calls `process::self().srandom(seed)` first, so `+SEED=n` reproduces a run exactly.

### 5.4 `driver.sv`: driver and `mem_backdoor` (UVM: driver + register-model backdoor)
- **What:** per program: assert reset, write all 256 instruction words and 1024 data bytes through the backdoor, tell the scoreboard which program is starting, release reset on a negedge, and run until the PC is stable for 3 cycles (or time out at 5000). Then snapshot the DUT's registers and data memory for the end-of-program check.
- **Concept:** a package can't contain hierarchical references to the DUT. The abstract class `mem_backdoor` declares `write_imem/write_dmem/read_dmem/read_reg`, and `random_tb` implements it in a class declared *inside the module*, where `dut.u_imem.mem` is visible. The environment stays reusable and `src/` stays free of testbench code.

### 5.5 `monitor.sv` (UVM: monitor + analysis port)
- **What:** on every `mon_cb` edge with reset low, builds a `retire_txn` and puts the same handle into `mon2sb` and `mon2cov`. It marks the first retirement after reset with `first = 1`, which is how downstream components find program boundaries. Strictly passive.

### 5.6 `ref_model.sv`: golden model (UVM: predictor)
- **What:** its own `x[32]`, `pc`, `imem[256]` and `dmem[1024]`. `step()` fetches, decodes straight from the ISA spec, executes, and returns the expected `retire_txn`. It deliberately shares no structure with the RTL (no control-unit-style decode), so a misreading of the spec can't be copied from one into the other.
- **Platform rules shared with the core (not ISA rules):** 1 KB memories that wrap on [9:0]; FENCE/ECALL/EBREAK are NOPs; no traps. Illegal encodings are counted and reported (0 in every run).
- **Bug hit:** `rd8(addr)[7]`, a bit-select of a function's return value, isn't legal SystemVerilog. Read the bytes into temporaries first.

### 5.7 `scoreboard.sv` (UVM: scoreboard)
- **What:** for every retirement, step the model and compare PC → fetched instruction → reg_write → rd value (skipping x0) → mem_write → store address/size/data (masked to the store size). On the first mismatch in a program it prints the last 4 instructions, the expected one and the actual one, then stops comparing that program, since the two have diverged. At each program boundary it compares the **final** register file and all 1 KB of data memory against the model.
- **Bug hit (verification hole):** mutation testing showed that an `sh` writing the wrong upper byte *passed* 100 random programs. The port showed a correct store request, and the wrong byte only existed inside `data_mem`. Two fixes, neither weakening anything: the end-of-program state check (it then failed 24 of 100 programs with the exact byte), and the 64-byte aliasing window in the stimulus.
- **Bug hit (Verilog gotcha):** `cond ? "CLEAN" : "FAILED"` prints `" CLEAN"`. String literals in `?:` are bit vectors sized to the longer one. Fixed with a `string` variable.
- **Concept:** check behavior at two levels. Per-instruction checks find the *first* divergence with context. End-of-test state checks catch effects the observation point can't see.

### 5.8 `coverage.sv` (UVM: subscriber)
- **What:** 10 covergroups, 264 bins:
  - opcode
  - funct3/funct7 per opcode
  - each ALU op, SLT/SLTU result 0 and 1, SRA with a negative result
  - shift-immediate kind × amount
  - branch type × taken, and taken direction
  - rd/rs1/rs2 (32 each)
  - immediate extremes (I, shift, U)
  - load type × sign bit, store size, load/store size × byte lane
  - x0 written by each class
  - back-to-back RAW pairs (ALU/load → rs1/rs2), recorded now for the future pipeline
- **Concept:** a branch's outcome is only known when the *next* instruction retires, so branches are sampled one instruction late. The final self-spin is excluded, or it would fill "beq taken" by itself.
- **Coverage-model fix:** the first model reached 100% after 28 programs, which meant it was asking too little. I added byte-lane, shift×amount, SLT-result, SRA-sign, x0 and RAW bins. Directed tests alone now reach **89.86%**. The gaps are FENCE/SYSTEM, 12 rs1/14 rs2 registers never used, I-imm extremes, lb/lh with the sign bit set, some byte lanes, and x0 writes by load/auipc/jalr. Random programs close all of them.

### 5.9 `env.sv` and `random_tb.sv` (UVM: env + test + top)
- **What:** `env` creates components (build), wires mailboxes/vif/backdoor (connect), forks generator/monitor/scoreboard/coverage and runs the driver, waits for the mailboxes to drain (run), and prints both reports (report). `random_tb` instantiates the core and interface, defines `tb_backdoor`, and reads `+SEED`, `+NUM_RANDOM`, `+NO_DIRECTED`, `+TRACE`.

**How Step 5 was tested.**

| Run | Programs | Instructions | Mismatches | Coverage |
|---|---|---|---|---|
| directed only | 8 | 1,168 | 0 | 89.86% |
| SEED=1 / 2 / 12345 | 508 each | ~60,000 each | 0 | 100% |
| SEED=777 soak | 5,008 | 590,055 | 0 | 100% |

Mutation testing with random programs only (no directed, 100 programs): addi→SUB fails 100/100; bgeu-signed fails 15/100 with the diverging branch shown in context; the sh wrong-byte bug fails 42/100. It was 0/100 before the final-state check, and 24/100 before the short-offset fix.

**Interview sentence.** "I built a UVM-style class testbench with a spec-level reference model as the predictor, and I tested the testbench itself with injected bugs. That's how I found the scoreboard could miss a wrong byte inside memory, because it only checked the store request on the port, so I added an end-of-program state compare."

---

## Step 6: Closing the testbench gaps (`test/pc_tb.sv`, `test/env/instr_txn.sv`, `tests/t_hazard.s`)

**What it does.** Fixes the two gaps the README listed, and prepares the stimulus for a pipeline. `pc_tb` now checks itself, random programs contain loops, and random instructions often read a register that was just written.

**Self-checking `pc_tb`.** It drives on the falling edge and checks just after the rising edge: load, synchronous reset (no change until the edge), reset beating `pc_nxt`, hold, no change between edges, 100 random values, and reset mid-run. 111 checks. The old version only drove stimulus for viewing in a waveform.

**Bounded random loops.** `push_loop()` emits:
```
     addi c, x0, N          N = 1..4
top: <2-8 words of random body>
     addi c, c, -1
     <close>                bne / blt / bltu / bge back to top, or beq out + jal back
```
Three rules make every loop end:
- The body can't write the counter (`rd != lock_reg`, and the same for a JALR pair's base register).
- Jumps in the body go forward, at most to the decrement.
- No jump from outside may land in the middle of the loop. That would skip `addi c, x0, N`, so the counter would hold a random 32-bit value and the loop could run billions of times. `fix_region_entries()` moves such targets back to the counter init, which is still a forward jump.

**Hazard-biased sources.** With uniform register numbers a source matches a given earlier rd only about 1 time in 32. `c_hazard` picks the last destination 30% of the time and the one before it 15%.

**Concepts.**
- A property that spans instructions (termination) needs a program-level fix-up. Per-instruction constraints can't express it. This is the same lesson as `fix_pair_targets()` in Step 5.
- Random stimulus has to be shaped toward where the bugs are. For a pipeline that means dependencies a few instructions apart.

**Coverage change.** `cg_branch` gained a branch type × taken direction cross. The model grew from 264 to 276 bins, all hit.

**How it was tested.** Seed 1 on both cores: 681 programs each (9 directed, 500 random, 172 mid-run reset runs, see Step 8), 0 mismatches, 0 driver timeouts. Zero timeouts is the evidence that the loops always end.

**Interview sentence.** "I added random loops, and the hard part was guaranteeing they end: a branch from outside could jump past the counter's initialization, so I retarget any such branch back to the init instruction."

---

## Step 7: Five-stage pipeline (`src/riscv_core_pipe.v`, `forward_unit.v`, `hazard_unit.v`)

**What it does.** Splits the datapath into IF, ID, EX, MEM and WB, so up to five instructions are in flight. It reuses every leaf module from the single-cycle core unchanged. The new parts are the four pipeline registers, the forwarding unit and the hazard unit.

**Key code.**
```verilog
// forward_unit: EX/MEM first, because it holds the younger result
if      (reg_write_m && rd_m != 0 && rd_m == rs1_e) fwd_a = 2'b10;
else if (reg_write_w && rd_w != 0 && rd_w == rs1_e) fwd_a = 2'b01;
// hazard_unit
load_use = mem_read_e && rd_e != 0 && ((uses_rs1_d && rs1_d == rd_e) || (uses_rs2_d && rs2_d == rd_e));
flush_d  = redirect_e;
flush_e  = redirect_e | load_use;
```

**Inputs/outputs.** Same ports as `riscv_core`. `dbg_valid` was added to both cores: always 1 out of reset in the single-cycle core, 0 for a bubble in the pipeline. The port now describes the instruction in WB.

**Combinational vs sequential.** The pipeline registers are clocked. Forwarding and hazard detection are combinational, because they must act in the same cycle they see the conflict.

**Concepts.**
- **Forwarding.** A result one instruction back comes from EX/MEM, two back from WB. Three back needs the WB->ID bypass, because `reg_file` writes at the edge and a read in the same cycle still sees the old value.
- **Load-use stall.** Load data doesn't exist until the end of MEM, so forwarding alone can't help. Hold PC and IF/ID, put a bubble in ID/EX, then forward from WB.
- **Control hazards.** Predict not taken. A taken branch or jump resolves in EX, so the two younger instructions are squashed.
- **Stall and flush never coincide.** EX holds either a load or a branch/jump.
- **Link value.** PC+4 is selected in EX, so MEM and WB carry one result.
- **Valid bits.** Bubbles have all write enables off. The testbench skips them, so the scoreboard needed no pipeline knowledge.

**Bugs hit / fixes.** None in the RTL: the pipeline matched the reference model on its first run, which is why the assertions and mutation run below matter. Three in the build scripts:
- `bind` written at file scope was never elaborated, so the assertions weren't attached. Questa only gave a warning. Fix: put the `bind` inside the testbench modules.
- Parallel make also parallelized the nested unit-test make, and two `vlog` runs fought over one library lock. Fix: a separate `OUT` directory per regression part, and `-j1` for the nested unit make.
- `xargs -n1` together with `-I{}` ignores `-n1`, so all test names arrived as one argument. Fix: one name per line, and only `-I`.

**How it was tested.**

| Check | Result |
|---|---|
| `forward_unit_tb`, `hazard_unit_tb` | 1,025 and 1,408 checks pass |
| Directed programs | 9 of 9, CPI 1.09 (`t_alu`) to 1.83 (`t_jump`) |
| Reference model, seed 1 | 681 programs, 91,203 instructions, 0 mismatches |
| Long runs, seeds 2027 and 31337 | 5,362 programs, 732,978 instructions, 0 mismatches (run just before the last `t_hazard` additions) |
| Cycles | 111,611, CPI 1.22 (1,699 load-use stalls, 8,579 redirects at 2 cycles each) |
| Assertions (`test/pipe_checks.sv`) | 12, none fired |
| Coverage | 276 of 276 ISA bins, 44 of 44 pipeline bins |

Mutation test (`make mutate`: one bug per copy of the RTL, 9 directed programs, then 100 random programs plus 36 reset runs). All 21 are caught, and the unmodified control run is clean:

| Injected bug | Directed fail | Random fail | Assertion fired |
|---|---|---|---|
| `no_fwd_mem`: no EX/MEM forwarding to rs1 | 9/9 | 136/136 | yes |
| `no_fwd_wb`: no WB forwarding to rs2 | 4/9 | 90/136 | no |
| `fwd_priority`: older result (WB) wins over newer (EX/MEM) | 1/9 | 33/136 | no |
| `fwd_x0`: forwards writes to x0 | 1/9 | 13/136 | yes |
| `no_id_bypass`: no WB->ID bypass on rs2 | 3/9 | 32/136 | no |
| `no_load_stall`: no load-use stall | 3/9 | 82/136 | yes |
| `stall_rs1_only`: load-use check ignores rs2 | 2/9 | 27/136 | yes |
| `stall_ifid`: stall holds the PC but not IF/ID | 3/9 | 96/136 | yes |
| `no_flush_d`: taken branch leaves IF/ID alive | 9/9 | 123/136 | yes |
| `no_flush_e`: taken branch leaves ID/EX alive | 9/9 | 123/136 | yes |
| `store_raw`: store data not forwarded | 9/9 | 100/136 | yes |
| `branch_raw`: branch compares the unforwarded rs1 | 5/9 | 84/136 | no |
| `link_value`: link value from the fetch PC | 3/9 | 105/136 | no |
| `false_stall`: LUI/AUIPC stall on stray rs1 bits (slow, not wrong) | 0/9 | 0/136 | yes |
| `store_base`: no stall when a store's base was just loaded | 1/9 | 28/136 | yes |
| `reset_store`: a store in MEM still writes during reset | 0/9 | 1/136 | no |
| `reset_exmem`: reset does not clear EX/MEM reg_write | 0/9 | 1/136 | yes |
| `stall_2bit`: load-use compares 2 of 5 bits (slow, not wrong) | 0/9 | 0/136 | yes |
| `stall_itype`: I-type stalls on stray rs2 bits (slow, not wrong) | 0/9 | 0/136 | yes |
| `dbg_rd`: observation port reports the wrong rd | 0/9 | 136/136 | no |
| `hang`: core stops retiring late in the run | 0/9 | 0/94 | no |

- `false_stall`, `stall_2bit` and `stall_itype` only waste cycles. Every result is right, so the scoreboard can't see them. Only the assertion `a_stall_exact` does.
- `hang` fails no single program. The core stops retiring partway through the run, so the rest never finish, and the end-of-run count catches that.
- The two reset bugs are each caught by just 1 of 136 random runs, so that detection is thin at 100 programs.

The runner retries once if a simulation did not run, and never counts such a run as a catch. That matters here: Questa's `Read failure in vlm process` and a hang on the network drive were both seen. `SIM_TIMEOUT` ends a hung simulator, and `MUT_OUT` moves the builds to a local disk.

**Interview sentence.** "I pipelined the core and reused the same testbench: the scoreboard compares instructions as they retire, so it doesn't care how many cycles they took. Then I injected 21 bugs. Three of them were needless stalls, which the scoreboard can't see because every result is still right, and only an assertion caught them."

---

## Step 8: Independent review of the testbench

**What it does.** A separate review tried to break the verification rather than the core. Its own differential test found no RTL bug: 412,594 retirements and 4,000 random resets, 0 mismatches. But it found bugs that could be put into the RTL without any test noticing.

| What got past every test | Fix |
|---|---|
| The core hangs near the end of the run, and the scoreboard still says CLEAN because it only judged programs that retired something | The verdict needs every program that was sent to finish. The report prints a `MISSING` line otherwise |
| No stall when a load feeds a store's *base* register | New `t_hazard` cases, random address sequences (`push_addr_seq()`), and a checker that decodes the sources from the instruction itself instead of trusting the core's `uses_rs1_d` |
| Reset with instructions in flight was never tried | `abort_program()` in `driver.sv` resets about a third of the random programs mid-run, checks that memory doesn't change and registers clear, then restarts the program |
| Needless stalls | `a_stall_exact` requires a stall exactly when one is needed. `hazard_unit_tb` now also checks all 5 register bits |
| Lint passed when `vlog` did not run at all | `set -o pipefail`, so `tee` can't hide the failure |
| The smoke test and single-unit targets only looked for FAIL, so an empty log passed | They must find PASS |
| `dbg_rd` was never compared | The scoreboard compares the register number |

**Concepts.**
- **Absence of failure is not a pass.** Three of these are the same mistake: a run that did nothing looked clean. Check that the work happened, then check for errors.
- **A checker must not trust the signal it checks.** If the assertion uses the core's own decode, a wrong decode makes both agree.

**Two lessons from the mutation suite itself.**
- **Equivalent mutant.** The first `store_base` mutant removed the store term from the rs1 decode and nothing failed. It wasn't a testbench hole: a store also sets `alu_src`, so another term still covered it and the logic hadn't changed. A surviving mutant must be checked for equivalence before the tests are blamed.
- **Luck is not a test.** `false_stall` needs immediate bits that happen to match the loaded register, and random stimulus missed it. `t_hazard` now has that exact case.

**How it was tested.** `make regress` passes on both cores, and all 21 mutants are caught, including the seven added from this review.

**Still open.** Coverage doesn't gate the regression. The reference model was written alongside the RTL, so both could share a misreading of the spec. The official RISC-V architecture tests and synthesis haven't been run.

**Interview sentence.** "After everything passed, I had the testbench itself reviewed, and it found that a core that hung near the end would still be reported clean, because the scoreboard only judged programs that had retired something, so now every program has to be accounted for."
