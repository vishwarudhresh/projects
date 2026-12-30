# RTL-to-GDS Physical Design: Sorting Processor on GF180MCU

Synthesis and place-and-route of `sort_proc`, a multi-module sorting processor (8,579 leaf cells, 1,131 scan flip-flops), from Verilog RTL to a routed layout on the GF180MCU open PDK using Synopsys Design Compiler and IC Compiler II.

The goal was to minimize **Area³ × Delay (A³D)**, where delay is the achieved critical path, with no routing DRCs and no hold violations.

## Final result

| Check | Result |
|---|---|
| Routing DRC violations | 0 |
| Hold violations | 0 |
| Cell area | 219,981 µm² |
| Critical path (slow corner) | 10.43 ns |
| Setup timing at the 1.3 ns constraint | **Not met** (worst slack -11.33 ns) |
| Max transition / capacitance violations | 3 / 1 nets |

The 1.3 ns constraint is far below what the design achieves, so these results are an area and A³D study, not a timing-closed signoff.

## Flow

```
RTL ──► Design Compiler ──► init_design ──► place_opt ──► clock_opt (CTS) ──► clock_opt (opto) ──► route_auto ──► route_opt
        (synthesis, DFT)    (floorplan)                   (clock tree)       (post-CTS opt)                    (signoff reports)
```

A single `make` runs synthesis and every ICC2 stage, then `parse_reports.py` scrapes the route_opt QoR, timing, power and per-layer wirelength reports and appends one row to `results/results.csv`. `set_constraints.py` injects the sweep knobs into the SDC and ICC2 setup before each run:

| Knob | Makefile variable | Where it lands |
|------|------------------|----------------|
| Clock period | `CLK_PER` | SDC constraints |
| Core utilization | `UTIL` | floorplan |
| Top routing layer | `MAXLYR` | ICC2 common setup |
| Max transition | `MAXTRANS` | place_opt / CTS |
| Hold clock uncertainty | `CLKUNCERT` | clock_opt |

## Design space exploration

`results/results.csv` logs 29 runs (a few rows are incomplete), sweeping the clock constraint (1.0 to 5.5 ns), utilization (0.5 to 0.98), top metal (Metal3 to Metal5) and transition / uncertainty targets.

| | First run | Final design |
|---|---|---|
| Clock constraint | 5.5 ns | 1.3 ns |
| Critical path | 10.31 ns | 10.43 ns |
| Core utilization (set / achieved) | 0.50 / 61.8% | 0.98 / 97.1% |
| Routing layers | Metal1 to Metal5 | Metal1 to Metal4 |
| Cell area | 268,328 µm² | **219,981 µm²** (18% smaller) |
| Total wirelength | 368,212 µm | 325,403 µm |
| Worst hold slack | +0.13 ns | +0.03 ns, 0 hold violations |
| Routing DRC violations | 0 | **0** |
| A³D metric | 1.99e17 | **1.11e17** (44% lower) |

The lowest A³D logged is 1.08e17 (hold uncertainty 0.07); the table shows the last run.

Observations from the sweep:
- Pushing utilization from 0.5 to 0.98 gave the biggest area win; the design still routed cleanly on four layers.
- Metal3 as the top layer was less reliable: some high-utilization runs had DRCs or negative hold slack, so the final design uses Metal4.
- Area is cubed in the metric, so a dense floorplan mattered more than the clock constraint.

## Clock tree

Built with ICC2 CTS: 1,131 sinks, 4 levels, 42 clock repeaters. No clock-network transition or capacitance DRCs at the fast corners; 3 transition DRCs at the slow corner (`results/route_opt.report_clock_qor.summary`).

| Final routed layout | Clock tree |
|---|---|
| ![layout](images/final_layout.png) | ![clock tree](images/clock_tree.png) |

## Repository layout

```
flow/          Makefile, set_constraints.py, parse_reports.py
constraints/   SDC template and DFT signal definitions
results/       results.csv (every iteration), final QoR and clock QoR reports
images/        final layout and clock tree screenshots
```

The flow is built on the Synopsys DC and ICC2 reference methodology scripts adapted for GF180MCU; the RTL of the sorting processor is third-party and not included here.

## Tools

Synopsys Design Compiler X-2025.06-SP1 · IC Compiler II W-2024.09-SP2 · SkyWater GF180MCU PDK · Python · Make
