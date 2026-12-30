class wb_configuration extends ncsu_configuration;
  `ncsu_register_object(wb_configuration)
  
  int addr_width = 2;
  int data_width = 8;
  
  function new(string name="");
    super.new(name);
  endfunction
  
endclass
