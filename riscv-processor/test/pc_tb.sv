// PC register: synchronous reset, loads pc_nxt on every rising edge, holds in between.
module pc_tb;
logic clk = 0, reset = 0;
logic [31:0] pc_nxt = 32'hAAAA_AAA8;
logic [31:0] pc;
int checks = 0, errors = 0;

pc dut(.clk(clk), .reset(reset), .pc_nxt(pc_nxt), .pc(pc));
always #5 clk = ~clk;

task check(input string what, input [31:0] exp);
    checks++;
    if (pc !== exp) begin
        $display("PC_TB FAIL %s: got %h expected %h", what, pc, exp);
        errors++;
    end
endtask

// Drive on the falling edge, check just after the next rising edge.
task step(input string what, input logic r, input [31:0] nxt, input [31:0] exp);
    @(negedge clk) reset = r; pc_nxt = nxt;
    @(posedge clk) #1 check(what, exp);
endtask

initial begin
    logic [31:0] v;
    step("load before reset",    0, 32'h0000_0040, 32'h0000_0040);
    @(negedge clk) reset = 1;
    #1 check("reset is synchronous: no change before the edge", 32'h0000_0040);
    @(posedge clk) #1 check("reset clears at the edge", 32'h0);
    step("reset beats pc_nxt",   1, 32'hFFFF_FFFC, 32'h0);
    step("release",              0, 32'h0000_0004, 32'h0000_0004);
    step("sequential",           0, 32'h0000_0008, 32'h0000_0008);
    step("jump",                 0, 32'h0000_1000, 32'h0000_1000);
    step("hold (pc_nxt == pc)",  0, 32'h0000_1000, 32'h0000_1000);
    step("all ones",             0, 32'hFFFF_FFFF, 32'hFFFF_FFFF);
    @(negedge clk) pc_nxt = 32'h0000_0123;
    #1 check("no change between edges", 32'hFFFF_FFFF);
    repeat (100) begin
        v = $urandom;
        step("random", 0, v, v);
    end
    step("reset mid-run",        1, 32'h1234_5678, 32'h0);
    if (errors == 0) $display("PC_TB PASS (%0d checks)", checks);
    else             $display("PC_TB FAIL (%0d of %0d)", errors, checks);
    $finish;
end
endmodule
