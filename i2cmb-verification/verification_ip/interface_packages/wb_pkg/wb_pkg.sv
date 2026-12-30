`include "../../ncsu_pkg/ncsu_macros.svh"

package wb_pkg;
  import ncsu_pkg::*;

  `include "src/wb_configuration.svh"
  `include "src/wb_transaction.sv"
  `include "src/wb_driver.sv"
  `include "src/wb_monitor.svh"
  `include "src/wb_agent.svh"
endpackage
