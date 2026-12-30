// Exhaustive over register numbers 0..3 and all control inputs, then 5-bit register
// numbers that match or differ from rd_e in exactly one bit.
module hazard_unit_tb;
logic [4:0] rs1_d, rs2_d, rd_e;
logic       uses_rs1_d, uses_rs2_d, mem_read_e, redirect_e;
logic       stall_f, stall_d, flush_d, flush_e;
int checks = 0, errors = 0;

hazard_unit dut(.*);

task automatic check();
    logic wait1 = 0;
    #1 checks++;
    if (mem_read_e && rd_e > 0) begin
        if (uses_rs1_d && rs1_d == rd_e) wait1 = 1;
        if (uses_rs2_d && rs2_d == rd_e) wait1 = 1;
    end
    if ({stall_f, stall_d, flush_d, flush_e} !== {wait1, wait1, redirect_e, wait1 || redirect_e}) begin
        errors++;
        $display("FAIL rs1=%0d/%b rs2=%0d/%b rd_e=%0d load=%b redirect=%b: stall=%b%b flush=%b%b", rs1_d, uses_rs1_d,
                 rs2_d, uses_rs2_d, rd_e, mem_read_e, redirect_e, stall_f, stall_d, flush_d, flush_e);
    end
endtask

initial begin
    for (int v = 0; v < 1024; v++) begin
        {rs1_d, rs2_d, rd_e} = {3'b0, v[1:0], 3'b0, v[3:2], 3'b0, v[5:4]};
        {uses_rs1_d, uses_rs2_d, mem_read_e, redirect_e} = v[9:6];
        check();
    end
    {uses_rs1_d, uses_rs2_d, mem_read_e, redirect_e} = 4'b1110;
    for (int r = 0; r < 32; r++)
        for (int b = 0; b < 6; b++) begin          // b == 5: equal
            rd_e  = r;
            rs1_d = r ^ (1 << b);  rs2_d = ~r;             check();
            rs1_d = ~r;            rs2_d = r ^ (1 << b);   check();
        end
    if (errors == 0) $display("HAZARD_UNIT_TB PASS (%0d checks)", checks);
    else             $display("HAZARD_UNIT_TB FAIL (%0d)", errors);
    $finish;
end
endmodule
