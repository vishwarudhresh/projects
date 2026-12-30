class i2c_configuration extends ncsu_configuration;
  `ncsu_register_object(i2c_configuration)
  
  bit [6:0] slave_address = 7'h22;
  int data_width = 8;
  
  function new(string name="");
    super.new(name);
  endfunction
  
endclass
