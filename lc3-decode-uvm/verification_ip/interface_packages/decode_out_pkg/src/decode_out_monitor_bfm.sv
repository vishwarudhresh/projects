//----------------------------------------------------------------------------
// decode_out_monitor_bfm
//
// Instantiated in hdl_top on a decode_out_if. Returns one transaction for
// every clock on which the Decode outputs carry a newly decoded
// instruction (reset low and enable_execute high). Published in
// uvm_config_db under "<IF_NAME>_monitor_bfm".
//----------------------------------------------------------------------------
module decode_out_monitor_bfm #(parameter string IF_NAME = "decode_out_if") (decode_out_if bus);

  import uvm_pkg::*;
  import decode_out_pkg::*;

  class monitor_bfm_imp extends decode_out_monitor_bfm_base;
    virtual task sample(output decode_out_transaction txn);
      do @(bus.monitor_cb);
      while (bus.monitor_cb.reset !== 1'b0 || bus.monitor_cb.enable_execute !== 1'b1);
      txn = decode_out_transaction::type_id::create("decode_out_txn");
      txn.E_Control   = bus.monitor_cb.E_Control;
      txn.Mem_Control = bus.monitor_cb.Mem_Control;
      txn.W_Control   = bus.monitor_cb.W_Control;
      txn.IR          = bus.monitor_cb.IR;
      txn.npc_out     = bus.monitor_cb.npc_out;
    endtask
  endclass : monitor_bfm_imp

  monitor_bfm_imp bfm_imp;

  initial begin
    bfm_imp = new();
    uvm_config_db#(decode_out_monitor_bfm_base)::set(null, "*", {IF_NAME, "_monitor_bfm"}, bfm_imp);
  end

endmodule : decode_out_monitor_bfm
