module dff_std

# ( parameter WIDTH = 10)

(input clk, rst, en,
 input [WIDTH-3:0] d, 
 output reg [WIDTH-3:0] q);

   always@(posedge clk)
       begin
           if(rst) q <= {(WIDTH-3){1'b0}};
           else 
              begin
                 if(en) q<=d;
              end
       end
endmodule

module dff_2(input clk, rst, en,
             input [1:0] d,
             output reg [1:0] q);
    always@(posedge clk)
       begin
           if(rst) q <= 2'b01;
           else
             begin 
                if(en) q <= d;
             end
       end
endmodule

module comp2
  
# ( parameter WIDTH = 10)

(input [WIDTH-3:0] a,b,
 output [1:0] c);//c=00 when a==b;c=01 when a>b;c=11 when a<b;
 
 wire [1:0] cc[0:WIDTH-3];
 assign cc[0] = (a[0] ^ b[0]) ? {~a[0] & b[0],1'b1}  : 2'b00;
 
 genvar i;
 generate
   for (i=1; i<WIDTH-2; i=i+1)
   begin: m
     assign cc[i] = (a[i] ^ b[i]) ? {~a[i] & b[i],1'b1}  : cc[i-1]; 
   end
 endgenerate
 
 assign c = cc[WIDTH-3];

endmodule

module counter_4(input clk, rst, en,
                 output reg [3:0] q);
    always @(posedge clk)
       begin
           if(rst) q <= 4'b0000;
           else 
              begin
              if(en) q <= q + 4'b0001;
              end
       end
endmodule

module stdcalstop
  
# ( parameter WIDTH = 10,
    parameter WINDOW =  8,
    parameter M1 = 16,
    parameter M2 = 8)  

(input clk, rst, en, update,
 input [WIDTH-3:0] x,
 output flag);
 
 
    wire rstcnt;
    wire [1:0] sign;
    wire [3:0] q; 
    reg [$clog2(M1):0] idx;
    reg [16-WINDOW:0] timeout;
    wire [WIDTH-3:0] x1;
                   
    dff_std #(.WIDTH(WIDTH)) dff_std(clk, rst, en & update, x, x1);
    comp2 #(.WIDTH(WIDTH)) comp2(x,x1,sign);
    
    wire [1:0] signbuf[0:M1-1];
    assign signbuf[0]=sign;
    genvar i;
    generate
      for (i=1; i<M1; i=i+1)
       begin: sum
          dff_2 dff_2_buf(clk, rst, en & update, signbuf[i-1], signbuf[i]);
      end
    endgenerate
    
    always @(posedge clk)
        begin
            if(rst) begin idx <= {1'b0,{$clog2(M1){1'b1}}}; timeout <= 9'b0; end
            else
               begin 
                 if(en & update)
                  begin 
                   idx <= idx +  {{$clog2(M1){sign[1]}},sign[0]} + {{$clog2(M1){~signbuf[M1-1][1] & signbuf[M1-1][0]}},signbuf[M1-1][0]};
                   timeout <= timeout + 9'b1;
                  end
              end     
        end
    assign rstcnt = (| idx ) & (| idx[$clog2(M1):1] | ~idx[0]) & (| (~idx));
    counter_4 stop(clk,rst | rstcnt, en & update, q);
    assign flagtimeout = (timeout>(9'd390*(2**(8-WINDOW)))) ? 1'b1 : 1'b0;  
    assign flag = q[$clog2(M2)] & (~q[$clog2(M2)-1:0]) & flagtimeout;
    
endmodule
