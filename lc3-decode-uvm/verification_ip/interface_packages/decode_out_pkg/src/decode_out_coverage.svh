//----------------------------------------------------------------------------
// decode_out_coverage
//
// Transaction coverage for the decode_out agent. Subscribes to the agent's
// analysis port and covers the control outputs produced by Decode.
//----------------------------------------------------------------------------
class decode_out_coverage extends uvm_subscriber#(decode_out_transaction);

  `uvm_component_utils(decode_out_coverage)

  covergroup control_cg with function sample(decode_out_transaction t);
    option.per_instance = 1;
    cp_e_control : coverpoint t.E_Control {
      bins add_imm = {6'b000000};
      bins add_reg = {6'b000001};
      bins and_imm = {6'b010000};
      bins and_reg = {6'b010001};
      bins not_op  = {6'b100000};
      bins pc_off9 = {6'b000110};   // BR, LD, LDI, LEA, ST, STI
      bins jmp     = {6'b001100};
      bins base_off6 = {6'b001000}; // LDR, STR
    }
    cp_w_control   : coverpoint t.W_Control { bins alu = {0}; bins mem = {1}; bins pc = {2}; }
    cp_mem_control : coverpoint t.Mem_Control;
  endgroup

  function new(string name = "decode_out_coverage", uvm_component parent = null);
    super.new(name, parent);
    control_cg = new();
  endfunction

  virtual function void write(decode_out_transaction t);
    control_cg.sample(t);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    `uvm_info("DECODE_OUT_COV", $sformatf("Control coverage = %0.2f%%", control_cg.get_inst_coverage()), UVM_LOW)
  endfunction

endclass : decode_out_coverage
