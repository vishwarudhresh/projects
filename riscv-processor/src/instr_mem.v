module instr_mem(input [31:0]pc,output [31:0] instr);
reg [31:0]mem[0:255];

`ifndef SYNTHESIS
// Fill every slot with NOP (addi x0,x0,0) first, so words past the end of the
// program read as NOP instead of x. Then load the program, which may be shorter.
reg [8*256-1:0] file;
integer i;
initial begin
    for (i = 0; i < 256; i = i + 1)
        mem[i] = 32'h00000013;
    if (!$value$plusargs("PROGRAM=%s", file))
        file = "program.hex";
    $readmemh(file, mem);
end
`endif

assign instr = mem[pc[9:2]];   // word index; 256 words = 1 KB
endmodule
