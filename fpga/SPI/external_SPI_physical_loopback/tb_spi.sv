`timescale 1ns/1ps
module tb_spi;
 reg clk=0,rst=0,connected=1;
 reg [1:0] sw=0;
 wire [3:0] jb,led,r,g,b;
 always #8.333 clk=~clk;
 pullup(jb[1]);
 assign #3 jb[1]=connected?jb[0]:1'bz;
 arty dut(clk,rst,sw,jb,led,r,g,b);
 integer mode,frame,bitno,t=0,half,prev;
 reg [7:0] value;
 always @(posedge clk) t<=t+1;
 initial begin
  for(mode=0;mode<4;mode=mode+1) begin
    rst=0; sw=mode; repeat(12) @(negedge clk); rst=1;
    case(mode) 0:half=30;1:half=15;2:half=10;3:half=6;endcase
    for(frame=0;frame<256;frame=frame+1) begin
      @(negedge jb[3]); prev=t;
      if(jb[2]!==0) $fatal(1,"clock not low");
      for(bitno=0;bitno<8;bitno=bitno+1) begin
        @(posedge jb[2]);
        if(t-prev!=(bitno==0?2*half:half) || jb[3]!==0 || jb[1]!==jb[0]) $fatal(1,"rise %d %d",t-prev,half);
        value[bitno]=jb[0]; prev=t;
        @(negedge jb[2]);
        if(t-prev!=half || jb[3]!==0) $fatal(1,"fall");
        prev=t;
      end
      @(posedge jb[3]);
      if(t-prev!=half || value!==(frame[7:0]^8'h96)) $fatal(1,"CS or MOSI %h",value);
      wait(dut.core.pop0===1);
      @(negedge clk);
      if(dut.core.rx0[7:0]!==value) $fatal(1,"RX mismatch");
    end
    repeat(4) @(negedge clk);
    if(led[3:2]!==2'b01) $fatal(1,"pass LED");
    $display("PASS %d MHz, 256 bytes",30/half);
  end
  connected=0; repeat(800) @(negedge clk);
  if(led[3:2]!==2'b10) $fatal(1,"disconnect");
  $display("PASS missing jumper detected"); $finish;
 end
 initial #12000000 $fatal(1,"timeout");
endmodule
