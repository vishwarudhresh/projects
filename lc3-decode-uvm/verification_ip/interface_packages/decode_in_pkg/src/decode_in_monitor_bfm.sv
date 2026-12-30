//----------------------------------------------------------------------------
// decode_in_monitor_bfm
//
// Instantiated in hdl_top on a decode_in_if. Returns one transaction for
// every clock on which an instruction is presented to Decode (reset low
// and enable_decode high). Published in uvm_config_db under
// "<IF_NAME>_monitor_bfm".
//----------------------------------------------------------------------------
module decode_in_monitor_bfm #(parameter string IF_NAME = "decode_in_if") (decode_in_if bus);

  import uvm_pkg::*;
  import decode_in_pkg::*;

  class monitor_bfm_imp extends decode_in_monitor_bfm_base;
    virtual task sample(output decode_in_transaction txn);
      do @(bus.monitor_cb);
      while (bus.monitor_cb.reset !== 1'b0 || bus.monitor_cb.enable_decode !== 1'b1);
      txn = decode_in_transaction::type_id::create("decode_in_txn");
      txn.enable_decode = bus.monitor_cb.enable_decode;
      txn.npc_in        = bus.monitor_cb.npc_in;
      txn.dout          = bus.monitor_cb.dout;
    endtask
  endclass : monitor_bfm_imp

  monitor_bfm_imp bfm_imp;

  initial begin
    bfm_imp = new();
    uvm_config_db#(decode_in_monitor_bfm_base)::set(null, "*", {IF_NAME, "_monitor_bfm"}, bfm_imp);
  end

endmodule : decode_in_monitor_bfm
