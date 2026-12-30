//----------------------------------------------------------------------------
// decode_scoreboard
//
// Two analysis exports created with `uvm_analysis_imp_decl:
//   expected_export : predicted decode_out transactions (from the predictor)
//   actual_export   : observed  decode_out transactions (from decode_out agent)
// Expected transactions are queued. Each actual transaction is compared
// against the oldest expected one with decode_out_transaction::compare().
// Counts are reported in report_phase.
//----------------------------------------------------------------------------
`uvm_analysis_imp_decl(_expected)
`uvm_analysis_imp_decl(_actual)

class decode_scoreboard extends uvm_component;

  uvm_analysis_imp_expected#(decode_out_transaction, decode_scoreboard) expected_export;
  uvm_analysis_imp_actual  #(decode_out_transaction, decode_scoreboard) actual_export;

  decode_out_transaction expected_q[$];

  int unsigned num_expected   = 0;
  int unsigned num_actual     = 0;
  int unsigned num_compared   = 0;
  int unsigned num_matches    = 0;
  int unsigned num_mismatches = 0;

  `uvm_component_utils(decode_scoreboard)

  function new(string name = "decode_scoreboard", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    expected_export = new("expected_export", this);
    actual_export   = new("actual_export",   this);
  endfunction

  virtual function void write_expected(decode_out_transaction t);
    expected_q.push_back(t);
    num_expected++;
  endfunction

  virtual function void write_actual(decode_out_transaction t);
    decode_out_transaction expected;

    num_actual++;
    if (expected_q.size() == 0) begin
      `uvm_error("DECODE_SB", $sformatf("Actual transaction with no expected transaction queued: %s",
                                        t.convert2string()))
      return;
    end

    expected = expected_q.pop_front();
    num_compared++;

    if (expected.compare(t)) begin
      num_matches++;
      `uvm_info("DECODE_SB", $sformatf("MATCH #%0d: %s", num_compared, t.convert2string()), UVM_MEDIUM)
    end else begin
      num_mismatches++;
      `uvm_error("DECODE_SB", $sformatf("MISMATCH #%0d:\n  expected: %s\n  actual  : %s",
                                        num_compared, expected.convert2string(), t.convert2string()))
    end
  endfunction

  virtual function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (expected_q.size() != 0)
      `uvm_error("DECODE_SB", $sformatf("%0d expected transaction(s) never received an actual transaction",
                                        expected_q.size()))
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("DECODE_SB",
              $sformatf("Expected received=%0d  Actual received=%0d  Compared=%0d  Matches=%0d  Mismatches=%0d",
                        num_expected, num_actual, num_compared, num_matches, num_mismatches),
              UVM_LOW)
    if (num_compared > 0 && num_mismatches == 0 && expected_q.size() == 0)
      `uvm_info("DECODE_SB", "TEST PASSED: all predicted transactions matched", UVM_LOW)
    else
      `uvm_error("DECODE_SB", "TEST FAILED")
  endfunction

endclass : decode_scoreboard
