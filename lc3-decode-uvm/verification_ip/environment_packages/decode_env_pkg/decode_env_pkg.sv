//----------------------------------------------------------------------------
// decode_env_pkg
//
// Environment package for the Decode block. Imports uvm_pkg, both
// interface packages and lc3_prediction_pkg (provides decode_model()),
// and includes the environment classes from src/.
//----------------------------------------------------------------------------
package decode_env_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import decode_in_pkg::*;
  import decode_out_pkg::*;
  import lc3_prediction_pkg::*;

  `include "src/decode_env_configuration.svh"
  `include "src/decode_predictor.svh"
  `include "src/decode_scoreboard.svh"
  `include "src/decode_environment.svh"
endpackage : decode_env_pkg
