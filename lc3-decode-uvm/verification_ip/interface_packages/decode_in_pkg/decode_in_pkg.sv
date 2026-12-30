//----------------------------------------------------------------------------
// decode_in_pkg
//
// Class side ("HVL") of the decode_in interface package. All class
// definitions live in src/ as .svh files and are `included here in
// dependency order. The signal-level pieces (decode_in_if, and the
// decode_in_driver_bfm / decode_in_monitor_bfm modules) are also in src/
// but are compiled as their own design units, since interfaces and modules
// cannot live inside a package.
//----------------------------------------------------------------------------
package decode_in_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "src/decode_in_typedefs.svh"
  `include "src/decode_in_transaction.svh"
  `include "src/decode_in_bfm_base.svh"
  `include "src/decode_in_sequencer.svh"
  `include "src/decode_in_configuration.svh"
  `include "src/decode_in_driver.svh"
  `include "src/decode_in_monitor.svh"
  `include "src/decode_in_coverage.svh"
  `include "src/decode_in_agent.svh"
  `include "src/decode_in_sequence_base.svh"
  `include "src/decode_in_random_sequence.svh"
endpackage : decode_in_pkg
