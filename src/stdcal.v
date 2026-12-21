module stdcal
  
# ( parameter WIDTH = 10,
    parameter WINDOW = 8,
    parameter ZERO = 1,
    parameter GAIN = 4,
    parameter M1 = 16,
    parameter M2 = 8)

(input clk, en, rst,
 input [WIDTH-1:0] data,
 output update,
 output flag,
 output [WIDTH-3:0] std);
 
    wire rststop;
    wire [WIDTH+GAIN-3:0] y;
    stdtrack #(.WIDTH(WIDTH), .WINDOW(WINDOW), .ZERO(ZERO), .GAIN(GAIN)) stdtrack(clk, rst, en, data, update, std, y);
    dff_1_syn_en1 dffrststop(clk,rst,update,1'b0,rststop);
    stdcalstop #(.WIDTH(WIDTH), .WINDOW(WINDOW), .M1(M1), .M2(M2)) stdcalstop(clk,rststop | flag,  en, update, std, flag);
endmodule

module dff_1_syn_en1(input clk, rst, en,
              input d,
              output reg q);
    always @(posedge clk)
        if (rst) q <= 1'b1;
        else
            begin
             if(en) q <= d;
            end
endmodule

