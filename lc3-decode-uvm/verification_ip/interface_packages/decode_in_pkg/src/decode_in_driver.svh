//----------------------------------------------------------------------------
// decode_in_driver
//
// Pulls items from the sequencer and hands them to the driver BFM. When no
// item is pending the BFM idles the bus (enable_decode=0) for a cycle, so
// the DUT never re-decodes a stale instruction after the sequence ends.
//----------------------------------------------------------------------------
class decode_in_driver extends uvm_driver#(decode_in_transaction);

  decode_in_configuration cfg;

  `uvm_component_utils(decode_in_driver)

  function new(string name = "decode_in_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    forever begin
      seq_item_port.try_next_item(req);
      if (req == null) begin
        cfg.driver_bfm.idle();
      end else begin
        cfg.driver_bfm.drive(req);
        seq_item_port.item_done();
      end
    end
  endtask

endclass : decode_in_driver
