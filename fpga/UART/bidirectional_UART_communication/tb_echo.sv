`timescale 1ns/1ps
module tb_echo;
 reg clk=0,rst=0,rx=1;
 wire tx;
 wire [3:0] led,r,g,b;
 arty dut(clk,rst,rx,tx,led,r,g,b);
 always #8.333 clk=~clk;
 integer i,j,k,l;
 reg [9:0] f,q;
 initial begin
   #100; rst=1; repeat(200) @(negedge clk);
   if(led[0]!==1) $fatal(1,"startup");
   fork
     for(i=0;i<256;i=i+1) begin
       f={1'b1,i[7:0],1'b0};
       for(j=0;j<10;j=j+1) begin rx=f[j]; repeat(60) @(negedge clk); end
     end
     for(k=0;k<256;k=k+1) begin
       @(negedge tx); repeat(30) @(negedge clk);
       q={1'b1,k[7:0],1'b0};
       for(l=0;l<10;l=l+1) begin
         if(tx!==q[l]) $fatal(1,"byte %d bit %d",k,l);
         if(l<9) repeat(60) @(negedge clk);
       end
     end
   join
   if(led[3]!==0 || led[2]!==1) $fatal(1,"status");
   $display("PASS 256 consecutive UART bytes"); $finish;
 end
 initial #4000000 $fatal(1,"timeout");
endmodule
