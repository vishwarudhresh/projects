// Runs tests/unit/smoke.hex on the core and checks final register values.
module core_smoke_tb;
logic clk = 0, reset = 1;
int errors = 0;

riscv_core dut(.clk(clk), .reset(reset),
               .dbg_valid(), .dbg_pc(), .dbg_instr(), .dbg_reg_write(), .dbg_rd(), .dbg_rd_data(),
               .dbg_mem_write(), .dbg_mem_addr(), .dbg_mem_wdata(), .dbg_mem_size());

always #5 clk = ~clk;

task check(input int r, input [31:0] exp);
    if (dut.u_rf.register[r] !== exp) begin
        $error("x%0d = %h, expected %h", r, dut.u_rf.register[r], exp);
        errors++;
    end
endtask

initial begin
    repeat (2) @(posedge clk);
    @(negedge clk) reset = 0;     // release away from the active edge
    repeat (30) @(posedge clk);
    if (dut.pc_cur !== 32'h2C) begin $error("PC = %h, expected 0x2C (done loop)", dut.pc_cur); errors++; end
    check(1, 32'd5);        check(2, 32'hFFFFFFFD); check(3, 32'd2);  check(4, 32'd2);
    check(5, 32'h12345000); check(6, 32'h18);       check(7, 32'd0);  check(8, 32'h28);
    check(9, 32'd1);        check(10, 32'd42);
    if (errors == 0) $display("CORE_SMOKE_TB PASS");
    else             $display("CORE_SMOKE_TB FAIL (%0d errors)", errors);
    $finish;
end
endmodule
