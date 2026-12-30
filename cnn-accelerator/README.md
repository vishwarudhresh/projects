# CNN convolution accelerator

SystemVerilog accelerator for one CNN layer: 4x4 convolution, leaky ReLU and 2x2 average pooling. It reads a 1024x1024 signed 8-bit image and a 4x4 kernel from DRAM, and writes a 511x511 result back.

```
input DRAM --> 5-row line buffer --> 16 multipliers + adder --> leaky ReLU --> 2x2 average --> output DRAM
                                      (one window per cycle)      (slope 1/4)     (saturate)
```

- **Line buffer:** 5 rows, reused circularly. A 4x4 window needs 4 rows, and 2x2 pooling needs the window at two row positions, hence 5.
- **Control:** a 13-state FSM handles kernel and row loading, DRAM read and write timing, and compute. A row is loaded only when the next window needs it.
- **DRAM:** bursts of 8 bytes on separate read and write channels.

## Results

All 6 full-size course tests pass in Questa 2026.1, at 6,942,140 cycles per image.

The image size is fixed at 1024x1024. The course testbench and memory models are not included.
