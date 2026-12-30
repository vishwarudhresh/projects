# Cache hierarchy simulator

Trace-driven C++ simulator for an L1 cache with an optional L2 and stream-buffer prefetching.

- Configurable size, associativity and block size
- LRU replacement, write-back and write-allocate
- `PREF_N` stream buffers of `PREF_M` blocks each, attached to the last cache level
- Reports final cache contents, miss rates, writebacks, prefetches and memory traffic

## Build and run

```
make
./sim <BLOCKSIZE> <L1_SIZE> <L1_ASSOC> <L2_SIZE> <L2_ASSOC> <PREF_N> <PREF_M> <trace>
./sim 32 8192 4 262144 8 3 10 trace.txt     # L1 + L2, 3 stream buffers of 10 blocks
./sim 32 1024 2 0 0 0 0 trace.txt           # L1 only, no prefetching
```

Each trace line is an operation and a hex address: `r ffe04540` or `w ffe04544`.

## Verification

Read, write, miss and writeback counts match a separately written LRU model in all 7 configurations tried (L1 only and L1 + L2, 100,000 accesses each). That check does not cover prefetching.
