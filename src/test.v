`timescale 1ns/100ps
module test;
    reg clk,rst;
    
    integer i, w_file_std;
    initial begin #0 clk = 0; #0 rst = 1; #55000 rst = 0;end

    always #25000 clk = ~clk;

    reg [9:0] data_mem[0:640000], data;

    initial
      begin
        $readmemh("data.txt",data_mem);
      end
    initial w_file_std = $fopen("std.txt");

   always @(posedge clk)
      begin
          if(rst)
            begin
              data <= 0;
              i <= 0;
            end
          else
            begin              
              data <= data_mem[i]; //copy new data sample every clock cycle
              i <= i + 1;
            end
      end

  wire [7:0] std;
  wire [14:0] th;
  thresh thresh(clk, rst, 1'b1, data, flag, std, th); //instantiate threshold calculator and one sample
  
  
  integer stop;
  always @(posedge clk)
       begin
        if(rst)
            begin
              stop <= 0;
            end
        else if (flag) //output port of the threshold calculator indicating it's done
            begin
              stop <= stop + 1; //if 
            end
        end  
        
  always @(i)
       begin
        if(stop == 0)
           $fdisplay(w_file_std, "%h", std); //threshold calculator constantly outputs std of noise and save it
        if (stop == 1)
          begin
          $fdisplay(w_file_std, "%h", th); //only save threshold when threshold calc is done
          $stop;
          end  
        end            

endmodule



