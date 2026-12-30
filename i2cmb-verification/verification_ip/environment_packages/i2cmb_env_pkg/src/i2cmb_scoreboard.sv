class i2cmb_scoreboard extends ncsu_component#(.T(i2c_transaction));
  
  i2c_transaction expected_queue[$];
  int pass_count = 0;
  int fail_count = 0;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  virtual function void nb_transport(input T input_trans, output T output_trans);
    //$display("[SCOREBOARD] Received expected transaction");
    expected_queue.push_back(input_trans);
    output_trans = null;
  endfunction
  
  virtual function void nb_put(T trans);
    i2c_transaction expected;
    
    //$display("[SCOREBOARD] Received actual transaction");
    
    if (expected_queue.size() == 0) begin
      $display("FAIL: Unexpected transaction");
      fail_count++;
      return;
    end
    
    expected = expected_queue.pop_front();
    
    if (trans.data.size() != expected.data.size()) begin
      $display("FAIL: Size mismatch");
      fail_count++;
      return;
    end
    
    foreach(trans.data[i]) begin
      if (trans.data[i] != expected.data[i]) begin
        $display("FAIL: Data mismatch");
        fail_count++;
        return;
      end
    end
    
$display("PASS: %s", trans.convert2string());
    pass_count++;
  endfunction
  
  function void report();
    $display("========================================");
    $display("SCOREBOARD REPORT");
    $display("PASS: %0d", pass_count);
    $display("FAIL: %0d", fail_count);
    $display("========================================");
  endfunction
  
endclass
