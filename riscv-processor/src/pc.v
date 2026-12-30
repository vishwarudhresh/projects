module pc(input clk,input reset,input [31:0] pc_nxt,output reg[31:0] pc);
always @(posedge clk) begin
  if(reset) pc<=32'b0;
  else begin
    pc<=pc_nxt;
    end
end
endmodule