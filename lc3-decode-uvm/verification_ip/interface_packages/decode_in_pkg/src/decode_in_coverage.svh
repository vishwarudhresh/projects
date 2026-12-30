//----------------------------------------------------------------------------
// decode_in_coverage
//
// Transaction coverage for the decode_in agent. Subscribes to the agent's
// analysis port. Covers the ISA opcode field (dout[15:12]); every opcode
// implemented by the LC3 design must be hit and no other opcode may appear.
//----------------------------------------------------------------------------
class decode_in_coverage extends uvm_subscriber#(decode_in_transaction);

  `uvm_component_utils(decode_in_coverage)

  covergroup opcode_cg with function sample(bit [3:0] opcode);
    option.per_instance = 1;
    cp_opcode : coverpoint opcode {
      bins br     = {OP_BR};
      bins add    = {OP_ADD};
      bins ld     = {OP_LD};
      bins st     = {OP_ST};
      bins and_op = {OP_AND};
      bins ldr    = {OP_LDR};
      bins str    = {OP_STR};
      bins not_op = {OP_NOT};
      bins ldi    = {OP_LDI};
      bins sti    = {OP_STI};
      bins jmp    = {OP_JMP};
      bins lea    = {OP_LEA};
      illegal_bins not_implemented = {4'b0100, 4'b1000, 4'b1101, 4'b1111}; // JSR, RTI, reserved, TRAP
    }
  endgroup

  function new(string name = "decode_in_coverage", uvm_component parent = null);
    super.new(name, parent);
    opcode_cg = new();
  endfunction

  virtual function void write(decode_in_transaction t);
    opcode_cg.sample(t.dout[15:12]);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    `uvm_info("DECODE_IN_COV", $sformatf("Opcode coverage = %0.2f%%", opcode_cg.get_inst_coverage()), UVM_LOW)
  endfunction

endclass : decode_in_coverage
