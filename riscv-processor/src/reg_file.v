module reg_file(input clk,input reset,input [4:0] read_addr1,read_addr2,write_addr,input [31:0] write_data, input reg_write,output [31:0] read_data1,read_data2);
reg [31:0] register [0:31];
integer i;
assign read_data1 = (read_addr1 == 5'b00000) ? 32'h0 : register[read_addr1];
assign read_data2 = (read_addr2 == 5'b00000) ? 32'h0 : register[read_addr2];
always @(posedge clk or posedge reset) begin
  if(reset) begin
    for(i=0;i<32;i=i+1) register[i]<=0;
  end
  else if(reg_write && write_addr!=5'b00000)begin
    register[write_addr]<=write_data;
  end
end
endmodule