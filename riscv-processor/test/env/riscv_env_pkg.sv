// All environment classes in one package (compile with +incdir+test/env).
// riscv_if.sv is an interface and is compiled separately, outside the package.
package riscv_env_pkg;
    `include "retire_txn.sv"
    `include "instr_txn.sv"
    `include "generator.sv"
    `include "driver.sv"
    `include "monitor.sv"
    `include "ref_model.sv"
    `include "scoreboard.sv"
    `include "coverage.sv"
    `include "env.sv"
endpackage
