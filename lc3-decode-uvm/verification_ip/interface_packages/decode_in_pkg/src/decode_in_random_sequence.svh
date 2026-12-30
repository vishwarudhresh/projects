//----------------------------------------------------------------------------
// decode_in_random_sequence
//
// Generates 50 random instructions, all with enable_decode asserted. The
// first 12 are forced to one of each implemented opcode so opcode
// coverage is guaranteed to close; the remaining 38 are fully random
// within the transaction's constraints.
//----------------------------------------------------------------------------
class decode_in_random_sequence extends decode_in_sequence_base;

  `uvm_object_utils(decode_in_random_sequence)

  int unsigned num_items = 50;

  function new(string name = "decode_in_random_sequence");
    super.new(name);
  endfunction

  virtual task body();
    decode_in_op_t op = op.first();

    for (int i = 0; i < num_items; i++) begin
      req = decode_in_transaction::type_id::create($sformatf("req_%0d", i));
      start_item(req);
      if (i < op.num()) begin
        if (!req.randomize() with { enable_decode == 1; dout[15:12] == op; })
          `uvm_fatal("DECODE_IN_SEQ", "randomize failed")
        op = op.next();
      end else begin
        if (!req.randomize() with { enable_decode == 1; })
          `uvm_fatal("DECODE_IN_SEQ", "randomize failed")
      end
      finish_item(req);
    end
  endtask

endclass : decode_in_random_sequence
