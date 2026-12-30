//----------------------------------------------------------------------------
// decode_out_monitor_bfm_base
//
// Abstract API the decode_out monitor uses to reach the pins. decode_out
// carries DUT outputs only, so there is no driver BFM for this interface.
//----------------------------------------------------------------------------
virtual class decode_out_monitor_bfm_base;
  pure virtual task sample(output decode_out_transaction txn);
endclass : decode_out_monitor_bfm_base
