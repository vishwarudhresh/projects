//----------------------------------------------------------------------------
// decode_in_driver_bfm
//
// Instantiated in hdl_top on a decode_in_if. Implements
// decode_in_driver_bfm_base and publishes the implementation in
// uvm_config_db under "<IF_NAME>_driver_bfm" so the agent configuration
// can retrieve it by interface name.
//----------------------------------------------------------------------------
module decode_in_driver_bfm #(parameter string IF_NAME = "decode_in_if") (decode_in_if bus);

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import decode_in_pkg::*;

  class driver_bfm_imp extends decode_in_driver_bfm_base;

    // Drive one instruction for one clock, after reset is released.
    virtual task drive(decode_in_transaction txn);
      do @(bus.driver_cb); while (bus.driver_cb.reset !== 1'b0);
      bus.driver_cb.enable_decode_o <= txn.enable_decode;
      bus.driver_cb.npc_in_o        <= txn.npc_in;
      bus.driver_cb.dout_o          <= txn.dout;
      `uvm_info("DECODE_IN_DRV_BFM", $sformatf("Drove: %s", txn.convert2string()), UVM_HIGH)
    endtask

    // Idle the bus for one clock (no instruction to decode).
    virtual task idle();
      @(bus.driver_cb);
      bus.driver_cb.enable_decode_o <= 1'b0;
    endtask

  endclass : driver_bfm_imp

  driver_bfm_imp bfm_imp;

  initial begin
    bus.enable_decode_o = 1'b0;
    bus.npc_in_o        = '0;
    bus.dout_o          = '0;
    bfm_imp = new();
    uvm_config_db#(decode_in_driver_bfm_base)::set(null, "*", {IF_NAME, "_driver_bfm"}, bfm_imp);
  end

endmodule : decode_in_driver_bfm
