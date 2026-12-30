class i2cmb_predictor extends ncsu_component#(.T(wb_transaction));
  
  ncsu_component#(i2c_transaction) scoreboard;
  bit [7:0] dpr_data;
  i2c_transaction current_trans;
  bit address_captured;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_scoreboard(ncsu_component#(i2c_transaction) sb);
    this.scoreboard = sb;
  endfunction
  
  virtual function void nb_put(T trans);
    i2c_transaction unused_output;
    
    // 1. Capture Data written to DPR
    if (trans.addr == 2'b01 && trans.write_read == 0) begin
      dpr_data = trans.data;
    end
    
    // 2. Capture Data read from DPR (I2C Read Operations)
    else if (trans.addr == 2'b01 && trans.write_read == 1) begin
      if (current_trans != null && current_trans.operation == 1'b1) begin
        current_trans.data = new[current_trans.data.size() + 1](current_trans.data);
        current_trans.data[current_trans.data.size() - 1] = trans.data;
      end
    end
    
    // 3. Command Register Execution
    else if (trans.addr == 2'b10 && trans.write_read == 0) begin
      case (trans.data)
        8'h04: begin // START
          if (current_trans == null) begin
            current_trans = new("expected_trans");
            current_trans.data = new[0];
            address_captured = 0;
          end
        end
        8'h01: begin // WRITE
          if (current_trans != null) begin
            if (!address_captured) begin
              current_trans.addr = dpr_data[7:1];
              current_trans.operation = dpr_data[0];
              address_captured = 1;
            end else begin
              current_trans.data = new[current_trans.data.size() + 1](current_trans.data);
              current_trans.data[current_trans.data.size() - 1] = dpr_data;
            end
          end
        end
        8'h05: begin // STOP
          // Without a complete address byte there is no transfer to expect.
          if (current_trans != null && address_captured && scoreboard != null)
            scoreboard.nb_transport(current_trans, unused_output);
          current_trans = null;
        end
      endcase
    end
  endfunction
endclass
