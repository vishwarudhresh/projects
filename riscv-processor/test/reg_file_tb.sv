module reg_file_tb;
logic clk;
logic reset;
logic [4:0] read_addr1;
logic [4:0] read_addr2;
logic [4:0] write_addr;
logic [31:0] write_data;
logic reg_write;
logic [31:0] read_data1;
logic [31:0] read_data2;

reg_file dut(
    .clk(clk),
    .reset(reset),
    .read_addr1(read_addr1),
    .read_addr2(read_addr2),
    .write_addr(write_addr),
    .write_data(write_data),
    .reg_write(reg_write),
    .read_data1(read_data1),
    .read_data2(read_data2)
);

initial begin 
    clk = 0;
    forever #5 clk = ~clk;
end

initial begin
    $monitor("T=%0t | WR[%0d]=%h en=%b | RD[%0d]=%h [%0d]=%h",$time, write_addr, write_data, reg_write,read_addr1, read_data1, read_addr2, read_data2);
end

initial begin
    read_addr1 = 5'd0;
    read_addr2 = 5'd0;
    write_addr = 5'd0;
    write_data = 32'd0;
    reg_write = 0;

    $display("\n Reset ");
    reset = 1;
    @(posedge clk);
    @(posedge clk);
    reset = 0;

    $display("\n Write to x1 ");
    @(posedge clk);
    write_addr = 5'd1;
    write_data = 32'hDEADBEEF;
    reg_write = 1;
    @(posedge clk);
    reg_write = 0;

    $display("\n Read x1");
    read_addr1 = 5'd1;
    @(posedge clk);
    
    assert(read_data1 == 32'hDEADBEEF)
        $display("PASS");
    else
        $error("FAIL: got %h", read_data1);

    $display("\n Write to x5");
    write_addr = 5'd5;
    write_data = 32'hCAFEBABE;
    reg_write = 1;
    @(posedge clk);
    reg_write = 0;

    $display("\n Read x1 and x5 ");
    read_addr1 = 5'd1;
    read_addr2 = 5'd5;
    @(posedge clk);
    assert(read_data1 == 32'hDEADBEEF && read_data2 == 32'hCAFEBABE)
        $display("PASS");
    else
        $error("FAIL");

    $display("\n Try to write x0 ");
    write_addr = 5'd0;
    write_data = 32'hFFFFFFFF;
    reg_write = 1;
    @(posedge clk);
    reg_write = 0;

    $display("\n Verify x0 protection");
    read_addr1 = 5'd0;
    @(posedge clk);
    assert(read_data1 == 32'h0)
        $display("PASS");
    else
        $error(" FAIL: x0 = %h ", read_data1);
    $display("\nALL TESTS COMPLETE \n");
    $finish;
end

endmodule