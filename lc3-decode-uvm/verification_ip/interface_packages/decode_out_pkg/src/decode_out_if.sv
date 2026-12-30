//----------------------------------------------------------------------------
// decode_out_if
//
// Signal bundle for the Decode block's outputs. All signals are ports of
// the interface so hdl_top connects the same nets to the DUT and to this
// interface.
//
// Decode registers its outputs on a clock where enable_decode is high and
// holds them otherwise. enable_execute is the downstream stage's enable
// (in the full LC3 it comes from the Controller); it is high on cycles
// where the decode outputs carry a newly decoded instruction, so the
// monitor uses it to qualify samples.
//----------------------------------------------------------------------------
interface decode_out_if (
  input  wire        clock,
  input  wire        reset,
  inout  wire        enable_execute,
  inout  wire [5:0]  E_Control,
  inout  wire        Mem_Control,
  inout  wire [1:0]  W_Control,
  inout  wire [15:0] IR,
  inout  wire [15:0] npc_out
);

  clocking monitor_cb @(posedge clock);
    input reset, enable_execute, E_Control, Mem_Control, W_Control, IR, npc_out;
  endclocking

  modport MONITOR (clocking monitor_cb, input clock, reset);

endinterface : decode_out_if
