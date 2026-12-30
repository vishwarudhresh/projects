class i2c_transaction extends ncsu_transaction;
  `ncsu_register_object(i2c_transaction)
  
  bit [6:0] addr;
  bit [7:0] data[];
  bit operation;
  
  function new(string name="");
    super.new(name);
  endfunction
  
  virtual function string convert2string();
    return $sformatf("I2C %s addr=0x%h data=%p", 
                     operation ? "RD" : "WR", addr, data);
  endfunction
  
endclass
