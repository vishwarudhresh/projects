# Vishwarudhresh Chandrasekaran

MS Computer Engineering at NC State (May 2027). RTL design, design verification and CPU microarchitecture.

[LinkedIn](https://www.linkedin.com/in/vishwa-rudhresh/) · vishwarudhresh@gmail.com

## Featured: RV32I processor, single-cycle and 5-stage pipelined
*May 2026 – present · Verilog, SystemVerilog · [code](riscv-processor)*

- Two from-scratch cores sharing the same blocks, with forwarding, load-use stalls and branch flushes in the pipeline
- One class-based testbench for both: constrained-random programs, reference model, scoreboard, functional coverage
- Seed 1 regression: 681 programs per core, 0 mismatches, 276/276 coverage bins; all 21 injected bugs caught (logs in the repo; not yet synthesized)

## Verification

**LC-3 processor UVM verification** · *Sep 2026 – present · team course project, code private*
Layered UVM interface package for the Decode block (driver and monitor BFMs, agent, sequencer, configuration). Constrained-random opcode stimulus covering all 15 legal opcodes over 50 transactions.

**I2CMB controller verification** · *Jan – May 2026*
Layered SystemVerilog testbench bridging Wishbone and I2C, with agents, predictor, scoreboard and coverage.

## Computer architecture

| Project | When | Highlights |
|---|---|---|
| Microarchitecture reverse engineering | Aug – Dec 2026 | Cache hierarchy and reorder buffer size measured on real processors |
| Stride value predictor | Jan – May 2026 | Added to an out-of-order simulator; full autograder pass (50/50) |
| [Out-of-order simulator](ooo-simulator) | Aug – Dec 2025 | Width 1–8, issue queue 8–256, ROB 32–512 |
| [Cache simulator](cache-simulator) | Aug – Dec 2025 | L1/L2 with stream buffers; 100+ configurations |
| [Branch predictor](branch-predictor) | Aug – Dec 2025 | gshare 6.37% vs bimodal 11.17% mispredictions |

## RTL and embedded

- **[CNN convolution accelerator](cnn-accelerator)** (Fall 2025): 4×4 kernel over a 1024×1024 input, synthesized at a 40 ns clock
- **IoT garment inventory system** (2024 – 2025): ESP32 device deployed in a textile factory, [IEEE DELCON 2024](https://ieeexplore.ieee.org/document/10866340)

## Skills
Verilog, SystemVerilog, UVM, SVA, constrained-random and coverage-driven verification, C, C++, Python, QuestaSim, ModelSim, Design Compiler, Git, Linux

## Experience and education
- Intern, Embien Technologies (Sep – Dec 2023)
- MS Computer Engineering, NC State University (2025 – 2027)
- B.Tech ECE, Vellore Institute of Technology (2021 – 2025)
