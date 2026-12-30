//----------------------------------------------------------------------------
// decode_in_if
//
// Signal bundle for the Decode block's decode_in port. All signals are
// ports of the interface (clock/reset inputs, bus signals inout) so hdl_top
// connects the same nets to both the DUT and this interface.
//
// The driver-side variables (*_o) are only driven when an active driver
// BFM is attached; they start at 'z so a passive use of this interface
// never contends with whatever else drives the bus.
//----------------------------------------------------------------------------
interface decode_in_if (
  input  wire        clock,
  input  wire        reset,
  inout  wire        enable_decode,
  inout  wire [15:0] npc_in,
  inout  wire [15:0] dout
);

  logic        enable_decode_o = 'z;
  logic [15:0] npc_in_o        = 'z;
  logic [15:0] dout_o          = 'z;

  assign enable_decode = enable_decode_o;
  assign npc_in        = npc_in_o;
  assign dout          = dout_o;

  clocking driver_cb @(posedge clock);
    output enable_decode_o, npc_in_o, dout_o;
    input  reset;
  endclocking

  clocking monitor_cb @(posedge clock);
    input reset, enable_decode, npc_in, dout;
  endclocking

  modport DRIVER  (clocking driver_cb,  input clock, reset);
  modport MONITOR (clocking monitor_cb, input clock, reset);

endinterface : decode_in_if
