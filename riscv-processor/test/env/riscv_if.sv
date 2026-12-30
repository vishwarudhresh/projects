// Observation interface: the core's dbg_* retirement port plus clk/reset.
// The driver owns reset; the monitor samples everything through mon_cb.
interface riscv_if(input logic clk);
    logic        reset = 1'b1;
    logic        valid;            // 0 = bubble: nothing retires this cycle
    logic [31:0] pc;
    logic [31:0] instr;
    logic        reg_write;
    logic [4:0]  rd;
    logic [31:0] rd_data;
    logic        mem_write;
    logic [31:0] mem_addr;
    logic [31:0] mem_wdata;
    logic [1:0]  mem_size;

    // Sample just before each rising edge (#1step): these are the values of the
    // instruction that commits at that edge.
    clocking mon_cb @(posedge clk);
        default input #1step;
        input reset, valid, pc, instr, reg_write, rd, rd_data, mem_write, mem_addr, mem_wdata, mem_size;
    endclocking
endinterface
