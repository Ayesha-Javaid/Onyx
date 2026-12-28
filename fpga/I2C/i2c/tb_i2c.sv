`timescale 1ns/1ps
module tb_i2c;
reg clk=0,rst=0,link=1;
always #8.333 clk=~clk;
tri1 [2:0] jb;
tranif1 jumper(jb[0],jb[1],link);
wire [3:0] led;
arty a(clk,rst,jb,led,,,);
initial begin
repeat(10) @(negedge clk);rst=1;
wait(led[3]||led[2]||a.seq==4);
if(led[3]) $fatal(1,"error state %d data %h",a.state,a.rdata);
$display("PASS connected %d",a.seq);
rst=0; link=0;repeat(10) @(negedge clk);rst=1;
wait(led[3]); if(a.state!==5 || a.rdata[1:0]!==3) $fatal(1,"missing NACKs"); $display("disconnected %d %h",a.state,a.rdata); $finish;
end
initial #5000000 $fatal(1,"timeout");
endmodule
