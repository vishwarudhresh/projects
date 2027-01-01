# Vishwarudhresh Chandrasekaran

MS Computer Engineering at NC State (May 2027). RTL design, design verification and CPU microarchitecture.

[LinkedIn](https://www.linkedin.com/in/vishwa-rudhresh/) · vishwarudhresh@gmail.com

## Featured: RV32I processor, single-cycle and 5-stage pipelined
*May 2026 – Nov 2026 · Verilog, SystemVerilog · [code](riscv-processor)*

- Two from-scratch cores sharing the same blocks, with forwarding, load-use stalls and branch flushes in the pipeline
- One class-based testbench for both: constrained-random programs, reference model, scoreboard, functional coverage
- Seed 1 regression: 681 programs per core, 0 mismatches, 276/276 coverage bins; all 21 injected bugs caught (logs in the repo; not yet synthesized)

## Verification

**[LC-3 Decode stage, UVM](lc3-decode-uvm)** · *Sep 2026 – Nov 2026*
Block-level UVM environment with active and passive agents, BFMs, predictor, scoreboard and coverage. 50 of 50 random instructions match, and all 12 implemented opcodes are covered. This part is my individual work; the full-processor testbench was a five-person team project and its code is private.

**[I2CMB controller verification](i2cmb-verification)** · *Jan – May 2026*
Layered SystemVerilog testbench bridging Wishbone and I2C, with agents, predictor, scoreboard and coverage. Directed and constrained-random transfers: 179 checked per seed over 3 seeds, 0 mismatches, 100% functional coverage.

## Physical design and HLS

- **[RTL-to-GDS on GF180MCU](physical-design-sort-processor)**: DC and ICC2 flow with a 29-run sweep; 0 routing DRCs and 0 hold violations, A³D reduced 44% (setup timing not met)
- **[FIR filter accelerator](fir-hls-accelerator)**: 16-tap SystemC design through Catapult HLS; 4.81 ns critical path at a 5 ns target

## Computer architecture

| Project | When | Highlights |
|---|---|---|
| Microarchitecture reverse engineering | Aug – Dec 2026 | Cache hierarchy and reorder buffer size measured on real processors |
| Stride value predictor | Jan – May 2026 | Added to an out-of-order simulator; full autograder pass (50/50) |
| [Out-of-order simulator](ooo-simulator) | Aug – Dec 2025 | Width 1–8, issue queue 8–256, ROB 32–512 |
| [Cache simulator](cache-simulator) | Aug – Dec 2025 | L1/L2 with stream buffers; 100+ configurations |
| [Branch predictor](branch-predictor) | Aug – Dec 2025 | gshare 6.37% vs bimodal 11.17% mispredictions |

## RTL and embedded

- **[CNN convolution accelerator](cnn-accelerator)** (Fall 2025): 4×4 convolution, leaky ReLU and 2×2 pooling over a 1024×1024 image; all 6 full-size tests pass at 6.94M cycles per image
- **IoT garment inventory system** (2024 – 2025): ESP32 device deployed in a textile factory, [IEEE DELCON 2024](https://ieeexplore.ieee.org/document/10866340)

## Skills
Verilog, SystemVerilog, UVM, SVA, constrained-random and coverage-driven verification, C, C++, Python, QuestaSim, ModelSim, Design Compiler, Git, Linux

## Experience and education
- Intern, Embien Technologies (Sep – Dec 2023)
- MS Computer Engineering, NC State University (2025 – 2027)
- B.Tech ECE, Vellore Institute of Technology (2021 – 2025)
