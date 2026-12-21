module dff_1_syn0(input clk, rst,
              input d,
              output reg q);
    always @(posedge clk)
        if (rst) q <= 1'b0;
        else q <= d;
endmodule

module dff_WIDTH_GAIN
# ( parameter WIDTH = 10,
    parameter GAIN = 4)

(input clk, rst,update,
 input [WIDTH+GAIN-3:0] d,
 output reg [WIDTH+GAIN-3:0] q);
    
    always @(posedge clk)
        if (rst) q <= {(WIDTH+GAIN-2){1'b0}};
        else if (update) q <= d;
          
endmodule

module comp
# ( parameter WIDTH = 10)

(input [WIDTH-1:0] a,b,
 output c); //c==1, when a>b
 
 wire [WIDTH-1:0] cc;
 assign cc[0] = (a[0] & ~b[0]);
 
 genvar i;
 
 generate
   for (i=1; i<WIDTH-1; i=i+1)
   begin: m
     assign cc[i] = (a[i] ^ b[i]) ? (a[i] & ~b[i]) : cc[i-1]; 
   end
 endgenerate
 
 assign cc[WIDTH-1] = (a[WIDTH-1] ^ b[WIDTH-1]) ? (~a[WIDTH-1] & b[WIDTH-1]) : cc[WIDTH-2];
 assign c = cc[WIDTH-1];
    
endmodule


module counter_WINDOW
# ( parameter WINDOW = 8)

( input clk, 
  input rst, 
  input en, 
  
output flag, 
  
output reg [WINDOW-1:0] y );
  always @(posedge clk)
  begin
    if (rst) 
	 begin
	   y <= {(WINDOW){1'b0}};
	 end else
	 begin
	   if (en)
		begin
		  if (y == {(WINDOW){1'b1}})
		  begin
		    y <= {(WINDOW){1'b0}};
		  end else
		  begin
		    y <= y + {{(WINDOW-1){1'b0}},1'b1};
		  end
		end
	 end
  end
  assign flag = & y;
endmodule

module substractor

# ( parameter WIDTH = 10)

(input clk, rst, update,
 input [WIDTH-1:0] a, b,
 output reg [WIDTH-1:0] c);
 
    always@(posedge clk)
        begin
            if(rst) c <= {(WIDTH){1'b0}};
            else if (update) c <= a + b;
        end
endmodule

module integrator
  
# ( parameter WINDOW = 8)  

(input clk, rst, en1,en2,
 output update,
output [WINDOW-1:0] y);
    wire flag;
    wire [WINDOW-1:0] y1;
    counter_WINDOW #(.WINDOW(WINDOW)) counter1(clk, rst, en1, update, y1);
	  wire en1_1;
	  dff_1_syn0 dff_1_update1(clk, rst, en1, en1_1);
    counter_WINDOW #(.WINDOW(WINDOW)) counter2(clk, rst | (update & en1), en1_1 & en2, flag, y);
endmodule

module filter

# ( parameter WIDTH = 10,
    parameter ZERO = 1,
    parameter GAIN = 4)

(input clk, rst, update,
 input [WIDTH-1:0] x,
 output [WIDTH+GAIN-3:0] y);
    
    wire [WIDTH+GAIN-3:0] x2, x10, x22, xz1, x2y, yz1;
    assign x10[WIDTH+GAIN-3:WIDTH] = {(GAIN-2){x[WIDTH-1]}};
    assign x10[WIDTH-1:0] = x[WIDTH-1:0];
    assign x2[WIDTH+GAIN-3:WIDTH+GAIN-3-ZERO] = {(ZERO+1){x[WIDTH-1]}};
    assign x2[WIDTH+GAIN-4-ZERO:0] = x10[WIDTH+GAIN-3:ZERO];
    assign x22 = ~x2 + 1'b1;
    dff_WIDTH_GAIN #(.WIDTH(WIDTH), .GAIN(GAIN)) dff_WIDTH_GAIN_1(clk, rst, update, x22, xz1);
    dff_WIDTH_GAIN #(.WIDTH(WIDTH), .GAIN(GAIN)) dff_WIDTH_GAIN_2(clk, rst, update, y, yz1);
    assign x2y = xz1 + x10;
    assign y = x2y + yz1;
    
endmodule

module stdtrack

# ( parameter WIDTH = 10,
    parameter WINDOW = 8,
    parameter ZERO =1,
    parameter GAIN = 4)

(input clk, rst, en,
 input [WIDTH-1:0] x,
 output update,
 output [WIDTH-3:0] std,
 output [WIDTH+GAIN-3:0] y);


    
    wire c;
    wire [WINDOW-1:0] data1;
    wire [WIDTH-1:0] data2;
    wire [WIDTH-1:0] data3;        
    comp #(.WIDTH(WIDTH))comp(x, {{2{1'b0}},std}, c);
    integrator #(.WINDOW(WINDOW)) integrator(clk, rst, en, c, update, data1);
    substractor #(.WIDTH(WIDTH)) substractor(clk, rst, update & en, {{(WIDTH-WINDOW){1'b0}},data1}, {{(WIDTH-WINDOW+2){1'b1}},3'b011,{(WINDOW-5){1'b0}}}, data2);    
    filter #(.WIDTH(WIDTH), .ZERO(ZERO), .GAIN(GAIN)) filter(clk, rst, update & en, data2, y);
    assign std = y[WIDTH+GAIN-3:GAIN];
    
endmodule