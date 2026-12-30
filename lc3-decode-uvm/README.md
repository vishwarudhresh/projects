# LC-3 Decode stage: UVM environment

UVM environment for the Decode stage of a pipelined LC-3 processor.

```
random sequence --> decode_in agent (active) --> Decode --> decode_out agent (passive)
                          |                                        |
                      predictor ------expected--> scoreboard <--actual
```

- **decode_in agent:** driver, monitor, sequencer, coverage. Classes reach the pins through driver and monitor BFMs.
- **decode_out agent:** passive monitor and coverage.
- **Predictor and scoreboard:** the predictor calls a reference decode model, and the scoreboard compares in order.
- **Configuration:** an environment configuration builds both agent configurations and passes BFM handles through `uvm_config_db`.

## Results

Questa 2026.1: 50 random instructions, 50 matches, 0 mismatches, 0 UVM errors. All 12 implemented opcodes are covered (BR, ADD, LD, ST, AND, LDR, STR, NOT, LDI, STI, JMP, LEA). Control-output coverage is 95.83%.

## Running

Two course-supplied pieces are not included, and the bench needs them to build: the Decode RTL (`project_benches/decoder/rtl`) and the LC-3 reference model (`verification_ip/environment_packages/decode_env_pkg/lc3_prediction_pkg`).

```
cd project_benches/decoder/sim
make p2_batch     # headless
make p2_debug     # GUI
```

This block-level environment is my individual work. The full-processor testbench that followed was a five-person team project, and its code is private.
