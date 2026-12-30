//----------------------------------------------------------------------------
// decode_predictor
//
// Subscribes to the decode_in agent. For every instruction presented to
// Decode it calls lc3_prediction_pkg::decode_model() to compute the
// expected Decode outputs, packs them in a decode_out_transaction and
// broadcasts it through analysis_port.
//----------------------------------------------------------------------------
class decode_predictor extends uvm_subscriber#(decode_in_transaction);

  uvm_analysis_port#(decode_out_transaction) analysis_port;

  `uvm_component_utils(decode_predictor)

  function new(string name = "decode_predictor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    analysis_port = new("analysis_port", this);
  endfunction

  virtual function void write(decode_in_transaction t);
    decode_out_transaction predicted;

    predicted = decode_out_transaction::type_id::create("predicted");
    if (decode_model(t.dout, t.npc_in,
                     predicted.IR, predicted.npc_out,
                     predicted.E_Control, predicted.W_Control, predicted.Mem_Control))
      `uvm_error("DECODE_PRED", $sformatf("decode_model() failed for %s", t.convert2string()))

    `uvm_info("DECODE_PRED", $sformatf("%s -> predicted %s", t.convert2string(), predicted.convert2string()), UVM_HIGH)
    analysis_port.write(predicted);
  endfunction

endclass : decode_predictor
