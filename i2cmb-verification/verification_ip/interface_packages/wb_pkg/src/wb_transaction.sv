class wb_transaction extends ncsu_transaction;
  `ncsu_register_object(wb_transaction)
  
  bit [1:0] addr;
  bit [7:0] data;
  bit       write_read;
  
  function new(string name="");
    super.new(name);
  endfunction
  
  virtual function string convert2string();
    string reg_name;
    case(addr)
      2'b00: reg_name = "CSR";
      2'b01: reg_name = "DPR";
      2'b10: reg_name = "CMDR";
      2'b11: reg_name = "FSMR";
    endcase
    return $sformatf("WB %s %s=0x%h data=0x%h", 
                     write_read ? "RD" : "WR", reg_name, addr, data);
  endfunction
  
endclass
