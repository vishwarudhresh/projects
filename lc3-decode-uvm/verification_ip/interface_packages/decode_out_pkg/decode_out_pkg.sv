//----------------------------------------------------------------------------
// decode_out_pkg
//
// Class side ("HVL") of the decode_out interface package, organized the
// same way as decode_in_pkg. All class definitions live in src/ as .svh
// files. decode_out_if and decode_out_monitor_bfm (also in src/) are
// compiled as their own design units.
//----------------------------------------------------------------------------
package decode_out_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "src/decode_out_transaction.svh"
  `include "src/decode_out_bfm_base.svh"
  `include "src/decode_out_configuration.svh"
  `include "src/decode_out_monitor.svh"
  `include "src/decode_out_coverage.svh"
  `include "src/decode_out_agent.svh"
endpackage : decode_out_pkg
