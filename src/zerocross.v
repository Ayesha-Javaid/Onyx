module zerocross

(input clk, rst,
 input d0,
 output flag,
 output reg [11:0] sum);
 
    wire d1, signidx;
    reg [14:0] idx;
 
    dff_1_syn0 dff_1_syn0(clk, rst, d0, d1);
    assign signidx = d0 ^ d1;
    
    always @(posedge clk)
       begin
         if (rst)
            begin
               sum <= 12'b0;
               idx <= 8'b0;
            end
         else
            begin
              sum <= sum + signidx;
              idx <= idx + 1'b1;               
            end
       end
       
    assign flag = & idx;

endmodule


