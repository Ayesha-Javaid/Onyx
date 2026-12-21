module thresh
  
# ( parameter WIDTH = 10,
    parameter WINDOW = 7,
    parameter ZERO = 5,
    parameter GAIN = 6,
    parameter M1 = 16,
    parameter M2 = 4) 
    
(input clk, rst, en, //standard stuff
 input [WIDTH-1:0] data, //10 bit input sample, fed in stream
 output flag, //output flag indicating new threshold is calculated
 output [WIDTH-3:0] std, //not needed for me
 output [2*WIDTH-6:0] th); //threshold can be saved in 15 bits apparently ==> 16 bits should also be fine
 
   wire flags, flagz; //internal signals for keeping track if std calc and rms freq calc are done
   reg flags1, flagz1; //1bit registers to save those flags until next assignment
   //wire [WIDTH-3:0] std;
   wire [2*WIDTH+7:0] th1; 
   reg [2*WIDTH-7:0] std1;
   wire [11:0] sum;
   reg [18:0] sum1;
   wire [6:0] sum2;
   wire [13:0] sum3;
   reg donezero;
   stdcal #(.WIDTH(WIDTH), .WINDOW(WINDOW), .ZERO(ZERO), .GAIN(GAIN), .M1(M1), .M2(M2) ) stdcal(clk, 1'b1, rst, data, update, flags, std);  
   zerocross zerocross(clk & ~donezero, rst, data[9], flagz, sum);
   always @(posedge clk)
      begin
        if (rst)
          begin 
           flagz1 <= 1'b0;
           flags1 <= 1'b0;
           sum1 <= 19'b0;
           std1 <= {(2*WIDTH-4){1'b0}};
           donezero <= 1'b0;
         end
        else
          begin
            if (flagz) begin flagz1 <= flagz; sum1 <= sum*7'd100; donezero <= 1'b1;end
            if (flags) begin flags1 <= flags; std1 <= std[WIDTH-4:0]*std[WIDTH-4:0]; end
          end
      end
   // pi ~ 100/32; left shift by 40;
   assign sum2 = sum1[18:12]; // left shift by 12 
   assign sum3 = sum2*sum2; // left shift by 24
   assign th1 = sum3*std1;
   assign th = th1[2*WIDTH+7:16]*5'd19/2; // left shift by 16; 16+24=40;
   assign flag = flagz1 & flags1; 

endmodule
