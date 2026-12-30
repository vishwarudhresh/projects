//----------------------------------------------------------------------------
// decode_in_driver_bfm_base / decode_in_monitor_bfm_base
//
// Abstract API the HVL-side driver/monitor use to reach the pins. The
// implementations live inside the decode_in_driver_bfm / decode_in_monitor_bfm
// modules in hdl_top and are handed over through uvm_config_db, so no class
// in this package ever touches a signal directly.
//----------------------------------------------------------------------------
virtual class decode_in_driver_bfm_base;
  pure virtual task drive(decode_in_transaction txn);
  pure virtual task idle();
endclass : decode_in_driver_bfm_base

virtual class decode_in_monitor_bfm_base;
  pure virtual task sample(output decode_in_transaction txn);
endclass : decode_in_monitor_bfm_base
