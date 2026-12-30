# Out-of-order superscalar simulator

Cycle-level C++ model of a dynamically scheduled pipeline, assuming perfect caches and branch prediction.

`Fetch > Decode > Rename > RegRead > Dispatch > Issue > Execute > Writeback > Retire`

- Register renaming through a rename map table and a reorder buffer
- Oldest-first issue from a unified issue queue, up to `WIDTH` per cycle
- Execution latencies of 1, 2 and 5 cycles by operation type
- In-order retirement, with per-instruction timing for every stage

## Build and run

```
make
./sim <ROB_SIZE> <IQ_SIZE> <WIDTH> <trace>
```

Each trace line is `<hex pc> <op type> <dest reg> <src1 reg> <src2 reg>`, with -1 for an unused register.

## Results

IPC on two 10,000-instruction traces:

| ROB | IQ | Width | gcc | perl |
|---|---|---|---|---|
| 16 | 8 | 1 | 0.97 | 0.96 |
| 32 | 16 | 2 | 1.88 | 1.79 |
| 128 | 32 | 4 | 3.87 | 3.61 |
| 256 | 128 | 8 | 7.63 | 7.05 |
| 512 | 256 | 8 | 7.73 | 7.55 |

The traces belong to the course and are not included.
