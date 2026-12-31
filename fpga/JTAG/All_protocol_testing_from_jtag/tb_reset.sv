`timescale 1ns/1ps
module tb_reset;
reg clk=0,locked=0;
wire [3:0] ja;
arty dut(.CLK100MHZ(clk),.ck_rst(locked),.ja(ja),.tck(1'b0),.tdi(1'b0),.tms(1'b1));
always #5 clk=~clk;
initial begin
 repeat(4) @(negedge clk);
 locked=1;
 repeat(6) @(negedge clk);
 if(dut.rst_n!==1) $fatal(1,"startup");
 force dut.oe=8'hff;
 #1 locked=0;
 #1;
 if(ja!==4'bzzzz || dut.rst_n!==1) $fatal(1,"pad isolation or asynchronous core reset");
 #1 locked=1;
 release dut.oe;
 repeat(2) @(negedge clk);
 if(dut.rst_n!==0) $fatal(1,"lost short pulse");
 repeat(5) @(negedge clk);
 if(dut.rst_n!==1) $fatal(1,"recovery");
 $display("PASS startup, short lock loss, pad isolation, synchronous reset and recovery");
 $finish;
end
endmodule
