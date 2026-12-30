`timescale 1ns / 10ps

import ncsu_pkg::*;
import i2c_pkg::*;
import wb_pkg::*;
import i2cmb_env_pkg::*;

module top();

  // Parameters
  parameter int WB_ADDR_WIDTH = 2;
  parameter int WB_DATA_WIDTH = 8;
  parameter int NUM_I2C_BUSSES = 1;

  // Global Signals
  bit  clk;
  bit  rst = 1'b1;

  // Wishbone Wires
  wire cyc, stb, we;
  tri1 ack;
  wire [WB_ADDR_WIDTH-1:0] adr;
  wire [WB_DATA_WIDTH-1:0] dat_wr_o, dat_rd_i;
  wire irq;

  // I2C Wires (Tri-state)
  tri1 [NUM_I2C_BUSSES-1:0] scl, sda;

  // DUT Output Wires (Internal logic levels)
  wire [NUM_I2C_BUSSES-1:0] scl_o_net;
  wire [NUM_I2C_BUSSES-1:0] sda_o_net;

  // Open-Drain Emulation
  assign scl[0] = (scl_o_net[0] == 1'b0) ? 1'b0 : 1'bz;
  assign sda[0] = (sda_o_net[0] == 1'b0) ? 1'b0 : 1'bz;

  // Clock & Reset
  initial begin : clk_gen
    clk = 0;
    forever #5 clk = ~clk;
  end

  initial begin : rst_gen
    rst = 1;
    #113 rst = 0;
  end

  // Interface Instantiations
  wb_if #(.ADDR_WIDTH(WB_ADDR_WIDTH), .DATA_WIDTH(WB_DATA_WIDTH)) wb_bus (
    .clk_i(clk), .rst_i(rst), .cyc_o(cyc), .stb_o(stb), .ack_i(ack),
    .adr_o(adr), .we_o(we), .dat_o(dat_wr_o), .dat_i(dat_rd_i), .irq_i(irq)
  );

  i2c_if i2c_bus (.clk(clk), .rst(rst));
  tran (scl[0], i2c_bus.scl);
  tran (sda[0], i2c_bus.sda);

  // DUT Instantiation
  iicmb_m_wb #(.g_bus_num(NUM_I2C_BUSSES)) DUT (
    .clk_i(clk), .rst_i(rst),
    .cyc_i(cyc), .stb_i(stb), .ack_o(ack),
    .adr_i(adr), .we_i(we), .dat_i(dat_wr_o), .dat_o(dat_rd_i),
    .irq(irq),
    .scl_i(scl), .sda_i(sda),
    .scl_o(scl_o_net), .sda_o(sda_o_net)
  );

  // Testbench Execution
  i2cmb_test test_inst;

  initial begin
    // Exact Config DB Paths
    ncsu_config_db#(virtual wb_if#(.ADDR_WIDTH(WB_ADDR_WIDTH), .DATA_WIDTH(WB_DATA_WIDTH)))::set("test_top.environment.wb_agent.driver", wb_bus);
    ncsu_config_db#(virtual wb_if#(.ADDR_WIDTH(WB_ADDR_WIDTH), .DATA_WIDTH(WB_DATA_WIDTH)))::set("test_top.environment.wb_agent.monitor", wb_bus);
    
    ncsu_config_db#(virtual i2c_if)::set("test_top.environment.i2c_agent.driver", i2c_bus);
    ncsu_config_db#(virtual i2c_if)::set("test_top.environment.i2c_agent.monitor", i2c_bus);
    
    test_inst = new("test_top", null);
    test_inst.build();
    
    wait(!rst);
    test_inst.run();
    #100;
    $finish;
  end

endmodule
