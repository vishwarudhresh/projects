//----------------------------------------------------------------------------
// decode_test_pkg
//
// Test package for the Decode bench. Imports the environment package and
// the interface packages it uses, and includes the tests from src/.
//----------------------------------------------------------------------------
package decode_test_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import decode_in_pkg::*;
  import decode_out_pkg::*;
  import decode_env_pkg::*;

  `include "src/test_top.svh"
endpackage : decode_test_pkg
