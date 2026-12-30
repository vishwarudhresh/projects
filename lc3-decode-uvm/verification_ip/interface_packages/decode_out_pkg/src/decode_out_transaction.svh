//----------------------------------------------------------------------------
// decode_out_transaction
//
// One set of Decode outputs. Used for both the actual values observed by
// decode_out_monitor and the expected values produced by decode_predictor.
// compare() (via do_compare) is what the scoreboard uses.
//----------------------------------------------------------------------------
class decode_out_transaction extends uvm_sequence_item;

  rand bit [5:0]  E_Control;
  rand bit        Mem_Control;
  rand bit [1:0]  W_Control;
  rand bit [15:0] IR;
  rand bit [15:0] npc_out;

  `uvm_object_utils(decode_out_transaction)

  function new(string name = "decode_out_transaction");
    super.new(name);
  endfunction

  virtual function string convert2string();
    return $sformatf("E_Control=6'b%06b Mem_Control=%0b W_Control=2'b%02b IR=0x%04h npc_out=0x%04h",
                     E_Control, Mem_Control, W_Control, IR, npc_out);
  endfunction

  virtual function void do_copy(uvm_object rhs);
    decode_out_transaction rhs_;
    if (!$cast(rhs_, rhs))
      `uvm_fatal("DECODE_OUT_TXN", "do_copy: rhs is not a decode_out_transaction")
    super.do_copy(rhs);
    E_Control   = rhs_.E_Control;
    Mem_Control = rhs_.Mem_Control;
    W_Control   = rhs_.W_Control;
    IR          = rhs_.IR;
    npc_out     = rhs_.npc_out;
  endfunction

  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    decode_out_transaction rhs_;
    if (!$cast(rhs_, rhs))
      return 0;
    return super.do_compare(rhs, comparer)  &&
           (E_Control   == rhs_.E_Control)   &&
           (Mem_Control == rhs_.Mem_Control) &&
           (W_Control   == rhs_.W_Control)   &&
           (IR          == rhs_.IR)          &&
           (npc_out     == rhs_.npc_out);
  endfunction

  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    `uvm_record_field("E_Control",   E_Control)
    `uvm_record_field("Mem_Control", Mem_Control)
    `uvm_record_field("W_Control",   W_Control)
    `uvm_record_field("IR",          IR)
    `uvm_record_field("npc_out",     npc_out)
  endfunction

endclass : decode_out_transaction
