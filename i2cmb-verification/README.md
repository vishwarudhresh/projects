# I2CMB controller verification

Layered, class-based SystemVerilog testbench for the IICMB core, an I2C bus controller with a Wishbone register interface.

```
generator --> wb_agent  --> Wishbone --> DUT (iicmb_m_wb) --> I2C bus <--> i2c_agent (slave model)
                 |                                                             |
              monitor --> coverage --> predictor --expected--> scoreboard <--actual-- monitor
```

- **Wishbone agent** drives register writes and reads, and waits for the interrupt after each command.
- **I2C agent** models a slave at address 0x22 and separately monitors the bus.
- **Predictor** rebuilds the expected I2C transfer from the register traffic. The **scoreboard** compares address, direction, length and data, and fails if an expected transfer never appears.
- **Coverage** has 7 covergroups: registers, commands, FSM, status, slave address, enable x command, and the I2C transfers themselves (direction x length, direction x data, ordering). A test plan (`i2cmb_test_plan.xml`) links to it.

## Results

Questa 2026.1, three seeds in `sim/testlist`:

| | |
|---|---|
| Transfers compared | 179 per seed, 0 mismatches |
| Functional coverage | 100%, 68 of 68 bins |
| Code coverage of the IICMB core, seeds merged | 86% statement, 87% branch |

As a check on the scoreboard, corrupting one address bit in the predictor makes all 179 comparisons fail.

Stimulus:
- **Directed:** a 32-byte write, a 32-byte read, 64 alternating write/read pairs, data corner values, repeated START, an address nobody ACKs, WAIT, a bus that does not exist, illegal commands, and a disabled core.
- **Random:** 40 transfers per seed with random address, direction, length (1 to 8 bytes) and data.

Known limits:
- There is no second bus master, so arbitration loss is not tested.
- The back-to-back START step triggers the core's own "Second Start command!" assertion once per run, which Questa counts as one error.

## Layout and running

| Path | Contents |
|---|---|
| `project_benches/i2cmb/rtl` | IICMB core (VHDL), by Sergey Shuvalkin, BSD license in each file |
| `project_benches/i2cmb/testbench` | Top module |
| `project_benches/i2cmb/sim` | Makefile, test list, regression script, test plan |
| `verification_ip/interface_packages` | Wishbone and I2C agents |
| `verification_ip/environment_packages` | Environment, generator, predictor, scoreboard, coverage |

Two course-supplied pieces are not included, and the bench needs them to build: the `ncsu_pkg` base-class library (`verification_ip/ncsu_pkg`) and `wb_if.sv` (`verification_ip/interface_packages/wb_pkg/src`).

```
cd project_benches/i2cmb/sim
make run_test TNAME=test_directed TSEED=123456 TUCDB=test_directed.ucdb
./regress.sh      # all tests, merged coverage
```
