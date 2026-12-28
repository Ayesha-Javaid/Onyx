`timescale 1ns/1ps
module tb_board;
  reg clk=0,r=0;
  always #8.333 clk=~clk;
  wire [7:0] jb;
  wire [3:0] led;
  pullup(jb[1]);
  wire usb;
  reg broken;
  initial broken=$test$plusargs("broken");
  reg [47:0] message=48'h0a0d58594e4f;
  integer i,j;
  initial for(i=0;i<6;i=i+1) begin
    @(negedge usb); repeat(30) @(negedge clk);
    if(usb!==0) $fatal(1,"start");
    for(j=0;j<8;j=j+1) begin
      repeat(60) @(negedge clk);
      if(usb!==message[8*i+j]) $fatal(1,"serial data");
    end
    repeat(60) @(negedge clk);
    if(usb!==1) $fatal(1,"stop");
  end
  arty dut(broken,usb,clk,r,3'b0,,jb,led);
  initial begin
    #200; r=1; repeat(310000) @(posedge clk);
    if(led[3:2]!==($test$plusargs("broken")?2'b10:2'b01)) $fatal(1,"LED %b",led);
    if(i!==6) $fatal(1,"missing bytes");
    $display("PASS board LEDs %b",led); $finish;
  end
endmodule
