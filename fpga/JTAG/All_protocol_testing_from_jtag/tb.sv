module tb;
reg clk=0,rst=0,tck=0,tms=1,tdi=0;
wire tdo;
wire [3:0] led,r,g,b;
tri [3:0] ja;
pullup(ja[0]); pullup(ja[1]); pullup(ja[2]); pullup(ja[3]);
tran jumper(ja[0],ja[1]);
arty dut(.*, .CLK100MHZ(clk),.ck_rst(rst));
always #5 clk=~clk;
integer n,i;
reg [43:0] word_in,result;
task tick(input m,input d);
begin tms=m; tdi=d; #50; tck=1; #50; tck=0; #50; end
endtask
initial begin
 #100 rst=1; #300;
 repeat(6) tick(1,0);
 tick(0,0);
 while($fscanf(32'h80000000,"%d %h",n,word_in)==2) begin
  tick(1,0);
  if(n==4) tick(1,0);
  tick(0,0);tick(0,0);
  result=0;
  for(i=0;i<n;i=i+1) begin result[i]=tdo; tick(i==n-1,word_in[i]); end
  tick(1,0);tick(0,0);
  $display("%h",result); $fflush();
 end
 $finish;
end
endmodule
