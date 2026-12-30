module data_mem(
    input clk,
    input [31:0] addr,
    input [31:0] write_data,
    input mem_write,
    input mem_read,
    input [2:0]  funct3,
    output reg [31:0] read_data
);

reg [7:0] mem [0:1023];

// Only the low 10 bits select a byte, so any address wraps into the 1 KB array.
// Accesses are assumed aligned, so a = addr[9:0] and a+1..a+3 never wrap past 1023.
wire [9:0] a = addr[9:0];

`ifndef SYNTHESIS
integer i;
initial begin
    for (i = 0; i < 1024; i = i + 1)
        mem[i] = 8'h00;
end
`endif

always @(posedge clk) begin
    if (mem_write) begin
      case(funct3)
        3'b000: mem[a] <= write_data[7:0]; //sb
        3'b001: begin     //sh
           mem[a]   <= write_data[7:0];
           mem[a+1] <= write_data[15:8];
        end
        3'b010: begin     //sw
           mem[a]   <= write_data[7:0];
           mem[a+1] <= write_data[15:8];
           mem[a+2] <= write_data[23:16];
           mem[a+3] <= write_data[31:24];
        end
        default: ;
      endcase
    end
end

always@(*) begin
    read_data = 32'b0;
    if (mem_read) begin
        case(funct3)
            3'b000: read_data = {{24{mem[a][7]}},mem[a]};                   //lb
            3'b001: read_data = {{16{mem[a+1][7]}},mem[a+1],mem[a]};        //lh
            3'b010: read_data = {mem[a+3],mem[a+2],mem[a+1],mem[a]};        //lw
            3'b100: read_data = {24'b0,mem[a]};                             //lbu
            3'b101: read_data = {16'b0,mem[a+1],mem[a]};                    //lhu
            default: read_data = 32'b0;
        endcase
    end
end
endmodule
