//----------------------------------------------------------------------------
// decode_out_monitor
//
// Gets observed decode_out transactions from the monitor BFM, records them
// for transaction viewing, and broadcasts them on monitored_ap. The agent
// connects monitored_ap to its own analysis port.
//----------------------------------------------------------------------------
class decode_out_monitor extends uvm_monitor;

  decode_out_configuration cfg;
  uvm_analysis_port#(decode_out_transaction) monitored_ap;

  `uvm_component_utils(decode_out_monitor)

  function new(string name = "decode_out_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    monitored_ap = new("monitored_ap", this);
  endfunction

  virtual task run_phase(uvm_phase phase);
    decode_out_transaction txn;
    forever begin
      cfg.monitor_bfm.sample(txn);
      void'(begin_tr(txn, "decode_out_txn"));
      end_tr(txn);
      `uvm_info("DECODE_OUT_MON", $sformatf("Observed: %s", txn.convert2string()), UVM_HIGH)
      monitored_ap.write(txn);
    end
  endtask

endclass : decode_out_monitor
