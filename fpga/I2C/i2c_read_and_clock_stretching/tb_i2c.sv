`timescale 1ns/1ps
module tb_i2c;
reg clk=0,rst=0,link=1,sw=0;
always #8.333 clk=~clk;
tri1 [2:0] jb;
tranif1 jumper(jb[0],jb[1],link);
wire [3:0] led;
arty a(clk,rst,sw,jb,led,,,);
integer held=0,fd,cycle;
always @(posedge clk) if(rst && a.rst_n) begin
 if(a.oe[3] && !a.oe[2]) begin
   if(jb[2]!==0) $fatal(1,"SCL not held");
   held=held+1;
 end
 if(fd && cycle<32768) begin
  $fdisplay(fd,"%0d,%0d,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h,%h",cycle,cycle,a.core.synced[0],a.core.synced[1],a.core.synced[2],a.oe[0],a.core.pc0,a.core.pc1,a.oe[1],a.oe[2],a.oe[3],a.core.tx0,a.core.rx0[8:0],a.core.rx1[8:0],a.core.pop0,a.core.pop1,a.core.tx1,a.wdata[31:24]);
  cycle=cycle+1;
 end
end
task run(input mode);
begin
 rst=0;sw=mode;held=0;cycle=0;
 fd=$fopen(mode?"sim_stretch.csv":"sim_base.csv","w");
 $fdisplay(fd,"Sample in Buffer,Sample in Window,core/synced[0:0],core/synced_1[1:1],core/synced_2[2:2],core/gpio_oe[0:0],core/pc0[7:0],core/pc1[7:0],core/gpio_oe_1[1:1],core/gpio_oe_2[2:2],core/gpio_oe_3[3:3],core/tx0,core/rx0[8:0],core/rx1[8:0],core/pop0,core/pop1,core/tx1,core/wdata[31:24]");
 $fdisplay(fd,"Radix - UNSIGNED,UNSIGNED,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX,HEX");
 repeat(10) @(negedge clk);rst=1;
 wait(led[3]||led[2]);
 if(led[3] || !led[2] || (mode ? held<4000 : held!=0)) $fatal(1,"state %d data %h held %d",a.state,a.rdata,held);
 $display("PASS mode %d reads 256 next %d held %d",mode,a.seq,held);
 $fclose(fd);fd=0;
end endtask
initial begin
 run(0);run(1);
 rst=0;link=0;repeat(10) @(negedge clk);rst=1;
 wait(led[3]); if(a.state!==5 || a.rdata[8]!==1) $fatal(1,"missing NACK");
 $display("PASS disconnected");$finish;
end
initial #300000000 $fatal(1,"timeout");
endmodule
