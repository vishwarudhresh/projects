module data_mem_tb;
logic        clk = 0, mem_write = 0, mem_read = 0;
logic [31:0] addr, write_data, read_data;
logic [2:0]  funct3;
int errors = 0;

data_mem dut(.clk(clk), .addr(addr), .write_data(write_data), .mem_write(mem_write),
             .mem_read(mem_read), .funct3(funct3), .read_data(read_data));

always #5 clk = ~clk;

task store(input [2:0] f3, input [31:0] ad, input [31:0] d);
    @(negedge clk); funct3 = f3; addr = ad; write_data = d; mem_write = 1;
    @(negedge clk); mem_write = 0;
endtask

task load(input [2:0] f3, input [31:0] ad, input [31:0] exp);
    funct3 = f3; addr = ad; mem_read = 1; #1;
    if (read_data !== exp) begin
        $error("load f3=%b addr=%h: got %h expected %h", f3, ad, read_data, exp);
        errors++;
    end
    mem_read = 0;
endtask

initial begin
    load(3'b010, 32'h100, 32'h0);                // zero-initialized
    store(3'b010, 32'h100, 32'h8899AABB);        // sw
    load(3'b000, 32'h100, 32'hFFFFFFBB);         // lb: little-endian low byte, sign-ext
    load(3'b100, 32'h103, 32'h00000088);         // lbu: top byte, zero-ext
    load(3'b001, 32'h102, 32'hFFFF8899);         // lh sign-ext
    load(3'b101, 32'h102, 32'h00008899);         // lhu zero-ext
    store(3'b000, 32'h101, 32'h12345677);        // sb writes only one byte
    load(3'b010, 32'h100, 32'h889977BB);
    store(3'b001, 32'h102, 32'hFFFF1234);        // sh writes two bytes
    load(3'b010, 32'h100, 32'h123477BB);
    load(3'b010, 32'h500, 32'h123477BB);         // 0x500 & 0x3FF = 0x100 (address mask)
    store(3'b010, 32'h00000404, 32'hCAFEF00D);   // address wraps to 0x004
    load(3'b010, 32'h004, 32'hCAFEF00D);
    load(3'b011, 32'h004, 32'h0);                // undefined funct3 -> 0
    funct3 = 3'b010; addr = 32'h004; mem_read = 0; #1;
    if (read_data !== 32'h0) begin $error("read_data not 0 when mem_read=0"); errors++; end
    if (errors == 0) $display("DATA_MEM_TB PASS");
    else             $display("DATA_MEM_TB FAIL (%0d errors)", errors);
    $finish;
end
endmodule
