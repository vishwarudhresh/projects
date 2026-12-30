// Include order: configuration, coverage, generator, predictor, scoreboard, environment, test.
`include "../../ncsu_pkg/ncsu_macros.svh"

package i2cmb_env_pkg;
  import ncsu_pkg::*;
  import wb_pkg::*;
  import i2c_pkg::*;

  `include "src/i2cmb_env_configuration.svh"
  `include "src/i2cmb_coverage.sv"
  `include "src/i2cmb_generator.sv"
  `include "src/i2cmb_predictor.sv"
  `include "src/i2cmb_scoreboard.sv"
  `include "src/i2cmb_environment.sv"
  `include "src/i2cmb_test.sv"
endpackage
