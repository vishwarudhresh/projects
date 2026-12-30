`include "../../ncsu_pkg/ncsu_macros.svh"

package i2c_pkg;
  import ncsu_pkg::*;

  `include "src/i2c_configuration.svh"
  `include "src/i2c_transaction.sv"
  `include "src/i2c_driver.svh"
  `include "src/i2c_monitor.svh"
  `include "src/i2c_agent.sv"
endpackage
