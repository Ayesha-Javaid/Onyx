`timescale 1ns/1ps
module tb_board;
  reg clk=0,r=0;
  always #8.333 clk=~clk;
  wire [7:0] jb;
  wire [3:0] led;
  pullup(jb[1]);
  assign jb[1]=$test$plusargs("broken")?1'bz:jb[0];
  arty dut(clk,r,3'b0,,jb,led);
  initial begin
    #200; r=1; repeat(230000) @(posedge clk);
    if(led[3:2]!==($test$plusargs("broken")?2'b10:2'b01)) $fatal(1,"LED %b",led);
    $display("PASS board LEDs %b",led); $finish;
  end
endmodule
