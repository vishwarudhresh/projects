//----------------------------------------------------------------------------
// hdl_top
//
// Signal-level top: clock/reset, the Decode DUT, the decode_in and
// decode_out interfaces, and the BFMs bound to them. The DUT and the
// interfaces share the same nets; the interfaces take them as ports.
//----------------------------------------------------------------------------
module hdl_top;

  logic clock;
  logic reset;

  initial clock = 0;
  always #5 clock = ~clock;

  initial begin
    reset = 1;
    #20 reset = 0;
  end

  // decode_in nets
  wire        enable_decode;
  wire [15:0] npc_in;
  wire [15:0] dout;

  // decode_out nets
  wire [5:0]  E_Control;
  wire        Mem_Control;
  wire [1:0]  W_Control;
  wire [15:0] IR;
  wire [15:0] npc_out;

  // Enable of the stage that consumes Decode's outputs (the Controller's
  // enable_execute in the full LC3): asserted the cycle after Decode
  // registers a new instruction.
  logic enable_execute_r;
  always @(posedge clock)
    enable_execute_r <= reset ? 1'b0 : enable_decode;
  wire enable_execute = enable_execute_r;

  Decode dut (
    .clock         (clock),
    .reset         (reset),
    .enable_decode (enable_decode),
    .dout          (dout),
    .npc_in        (npc_in),
    .E_Control     (E_Control),
    .Mem_Control   (Mem_Control),
    .W_Control     (W_Control),
    .IR            (IR),
    .npc_out       (npc_out)
  );

  decode_in_if decode_in_bus (
    .clock         (clock),
    .reset         (reset),
    .enable_decode (enable_decode),
    .npc_in        (npc_in),
    .dout          (dout)
  );

  decode_out_if decode_out_bus (
    .clock          (clock),
    .reset          (reset),
    .enable_execute (enable_execute),
    .E_Control      (E_Control),
    .Mem_Control    (Mem_Control),
    .W_Control      (W_Control),
    .IR             (IR),
    .npc_out        (npc_out)
  );

  decode_in_driver_bfm   #(.IF_NAME("decode_in_if"))  decode_in_drv_bfm  (decode_in_bus);
  decode_in_monitor_bfm  #(.IF_NAME("decode_in_if"))  decode_in_mon_bfm  (decode_in_bus);
  decode_out_monitor_bfm #(.IF_NAME("decode_out_if")) decode_out_mon_bfm (decode_out_bus);

endmodule : hdl_top
