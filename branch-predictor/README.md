# Branch predictor simulator

Trace-driven C++ simulator for three branch predictors built from 2-bit saturating counters.

| Mode | How it predicts |
|---|---|
| `bimodal` | Table indexed by PC bits |
| `gshare` | Table indexed by PC bits XORed with global branch history |
| `hybrid` | A chooser table picks gshare or bimodal for each branch |

## Build and run

```
make
./sim bimodal <M2> <trace>
./sim gshare  <M1> <N> <trace>
./sim hybrid  <K> <M1> <N> <M2> <trace>
```

`M1`, `M2` and `K` are the index bits of the gshare, bimodal and chooser tables. `N` is the history length.
Each trace line is a hex branch address and an outcome: `00a3b5fc t` or `00a3b604 n`.
The simulator prints the misprediction rate and the final table contents.

## Verification

All 10 course reference outputs match, final table contents included: 4 bimodal, 4 gshare and 2 hybrid configurations on gcc, jpeg and perl traces. The traces belong to the course and are not included.
