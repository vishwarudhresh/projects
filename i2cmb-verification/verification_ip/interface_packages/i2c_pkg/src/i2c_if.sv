`timescale 1ns / 10ps

// I2C bus interface: a slave model (used by i2c_driver) and a passive
// monitor (used by i2c_monitor). START and STOP are detected separately from
// the bit receivers, so a transfer cut short leaves both ready for the next.
interface i2c_if #(
  parameter int       I2C_ADDR_WIDTH = 7,
  parameter int       I2C_DATA_WIDTH = 8,
  parameter bit [6:0] SLAVE_ADDR     = 7'h22   // the only address that is ACKed
)(
  input bit clk,
  input bit rst
);

  typedef enum bit { WRITE = 1'b0, READ = 1'b1 } i2c_op_t;

  // Open-drain bus with weak pull-ups; the slave only ever pulls SDA low.
  tri1  scl;
  tri1  sda;
  logic sda_out = 1'b1;
  assign sda = (sda_out == 1'b0) ? 1'b0 : 1'bz;

  // START: SDA falls while SCL is high.  STOP: SDA rises while SCL is high.
  event start_ev, stop_ev;
  always @(negedge sda) if (scl === 1'b1) -> start_ev;
  always @(posedge sda) if (scl === 1'b1) -> stop_ev;

  // ---------------------------------------------------------------- helpers

  // Sample 8 bits, MSB first. Returns after SCL falls, so the caller can
  // change SDA without creating a false START or STOP.
  task automatic receive_byte(output bit [7:0] data);
    for (int i = 7; i >= 0; i--) begin
      @(posedge scl);
      #100;
      data[i] = sda;
    end
    @(negedge scl);
  endtask

  // Hold one bit on SDA for one SCL pulse, then release.
  task automatic send_bit(input bit data_bit);
    sda_out = data_bit;
    @(posedge scl);
    @(negedge scl);
    sda_out = 1'b1;
  endtask

  task automatic receive_ack(output bit ack);
    @(posedge scl);
    #100;
    ack = ~sda;
    @(negedge scl);
  endtask

  // Wait for START plus a complete address byte. A START that is followed by
  // another START or a STOP before the byte completes is dropped.
  task automatic get_address(output bit [7:0] address_byte);
    bit       done      = 0;
    bit       restarted = 0;
    bit [7:0] b;
    while (!done) begin
      if (!restarted) @(start_ev);
      restarted = 0;
      fork
        begin receive_byte(b); done = 1; end
        begin @(start_ev); restarted = 1; end
        @(stop_ev);
      join_any
      disable fork;
    end
    address_byte = b;
  endtask

  // ------------------------------------------------------------ slave model

  // Receive one transfer. For a write, returns at STOP with the data; for a
  // read, returns right after the address so provide_read_data can follow.
  task automatic wait_for_i2c_transfer(
    output i2c_op_t                 op,
    output bit [I2C_DATA_WIDTH-1:0] write_data[]
  );
    bit [7:0] address_byte, data_byte;
    bit [7:0] bytes[$];

    get_address(address_byte);
    while (address_byte[7:1] != SLAVE_ADDR) get_address(address_byte);
    op = i2c_op_t'(address_byte[0]);
    send_bit(1'b0);

    if (op == WRITE) begin
      fork
        forever begin
          receive_byte(data_byte);
          bytes.push_back(data_byte);
          send_bit(1'b0);
        end
        @(stop_ev);
      join_any
      disable fork;
    end
    write_data = bytes;
  endtask

  task automatic provide_read_data(
    input  bit [I2C_DATA_WIDTH-1:0] read_data[],
    output bit                      transfer_complete
  );
    bit ack;
    transfer_complete = 0;
    foreach (read_data[i]) begin
      for (int b = 7; b >= 0; b--) send_bit(read_data[i][b]);
      receive_ack(ack);
      if (!ack) break;
    end
    @(stop_ev);
    transfer_complete = 1;
  endtask

  // ---------------------------------------------------------------- monitor

  // Observe one transfer, START to STOP. Never drives the bus.
  task automatic monitor(
    output bit [I2C_ADDR_WIDTH-1:0] addr,
    output i2c_op_t                 op,
    output bit [I2C_DATA_WIDTH-1:0] data[]
  );
    bit [7:0] address_byte, data_byte;
    bit [7:0] bytes[$];
    bit       ack;

    get_address(address_byte);
    addr = address_byte[7:1];
    op   = i2c_op_t'(address_byte[0]);

    fork
      begin
        receive_ack(ack);
        forever begin
          receive_byte(data_byte);
          bytes.push_back(data_byte);
          receive_ack(ack);
        end
      end
      @(stop_ev);
    join_any
    disable fork;
    data = bytes;
  endtask

endinterface : i2c_if
