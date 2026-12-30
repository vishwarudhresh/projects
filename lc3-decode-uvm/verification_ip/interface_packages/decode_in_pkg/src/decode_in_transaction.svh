//----------------------------------------------------------------------------
// decode_in_transaction
//
// One instruction presented to the Decode block's decode_in port.
//----------------------------------------------------------------------------
class decode_in_transaction extends uvm_sequence_item;

  rand bit        enable_decode;
  rand bit [15:0] npc_in;
  rand bit [15:0] dout;   // instruction word presented to Decode

  // Only the opcodes implemented by the LC3 design (see decode_in_typedefs).
  constraint valid_opcode_c {
    dout[15:12] inside {OP_BR, OP_ADD, OP_LD,  OP_ST,  OP_AND, OP_LDR,
                        OP_STR, OP_NOT, OP_LDI, OP_STI, OP_JMP, OP_LEA};
  }

  // Legal LC-3 encodings for the fixed fields of each instruction format.
  constraint valid_encoding_c {
    (dout[15:12] inside {OP_ADD, OP_AND} && dout[5] == 1'b0) -> dout[4:3] == 2'b00;
    (dout[15:12] == OP_NOT) -> dout[5:0] == 6'b111111;
    (dout[15:12] == OP_JMP) -> (dout[11:9] == 3'b000 && dout[5:0] == 6'b000000);
  }

  `uvm_object_utils_begin(decode_in_transaction)
    `uvm_field_int(enable_decode, UVM_ALL_ON)
    `uvm_field_int(npc_in,        UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(dout,          UVM_ALL_ON | UVM_HEX)
  `uvm_object_utils_end

  function new(string name = "decode_in_transaction");
    super.new(name);
  endfunction

  virtual function string convert2string();
    return $sformatf("enable_decode=%0b npc_in=0x%04h dout=0x%04h (opcode=4'b%04b)",
                     enable_decode, npc_in, dout, dout[15:12]);
  endfunction

endclass : decode_in_transaction
