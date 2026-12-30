class i2cmb_scoreboard extends ncsu_component#(.T(i2c_transaction));
  
  i2c_transaction expected_queue[$];
  int pass_count = 0;
  int fail_count = 0;
  T   cov_trans;

  // Coverage of the transfers actually seen on the I2C bus.
  covergroup cg_transfer;
    option.per_instance = 1;
    cp_direction: coverpoint cov_trans.operation { bins write = {0}; bins read = {1}; }
    cp_address:   coverpoint cov_trans.addr {
      bins slave    = {7'h22};
      bins no_slave = {[7'h00:7'h21], [7'h23:7'h7F]};
    }
    cp_length:    coverpoint cov_trans.data.size() {
      bins address_only = {0};
      bins single       = {1};
      bins burst        = {[2:8]};
      bins long_burst   = {[9:$]};
    }
    cp_first_byte: coverpoint cov_trans.data[0] iff (cov_trans.data.size() > 0) {
      bins zero = {8'h00};
      bins low  = {[8'h01:8'h7F]};
      bins high = {[8'h80:8'hFE]};
      bins ones = {8'hFF};
    }
    cr_direction_length: cross cp_direction, cp_length;
    cr_direction_byte:   cross cp_direction, cp_first_byte;
    cp_order: coverpoint cov_trans.operation {
      bins write_then_read  = (0 => 1);
      bins read_then_write  = (1 => 0);
      bins write_then_write = (0 => 0);
      bins read_then_read   = (1 => 1);
    }
  endgroup
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
    cg_transfer = new();
  endfunction
  
  virtual function void nb_transport(input T input_trans, output T output_trans);
    //$display("[SCOREBOARD] Received expected transaction");
    expected_queue.push_back(input_trans);
    output_trans = null;
  endfunction
  
  virtual function void nb_put(T trans);
    i2c_transaction expected;
    
    cov_trans = trans;
    cg_transfer.sample();

    if (expected_queue.size() == 0) begin
      $display("FAIL: Unexpected transaction");
      fail_count++;
      return;
    end
    
    expected = expected_queue.pop_front();
    
    if (trans.addr != expected.addr || trans.operation != expected.operation) begin
      $display("FAIL: Address or direction mismatch: expected %s, actual %s",
               expected.convert2string(), trans.convert2string());
      fail_count++;
      return;
    end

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
    if (expected_queue.size() != 0) begin
      $display("FAIL: %0d expected transfers never seen on the bus", expected_queue.size());
      fail_count += expected_queue.size();
    end
    $display("========================================");
    $display("SCOREBOARD REPORT");
    $display("PASS: %0d", pass_count);
    $display("FAIL: %0d", fail_count);
    $display("========================================");
  endfunction
  
endclass
