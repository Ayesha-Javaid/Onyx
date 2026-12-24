`timescale 1ns/1ps
module tb_dual;
 logic clk=0,rst_n=0,req=0,we=0;
 logic [9:0] addr=0;
 logic [31:0] wdata=0;
 logic [7:0] gpio_in=0;
 wire [7:0] gpio_out,gpio_oe;
 wire rsp_valid,rsp_error;
 wire [31:0] rdata;
 integer i;
 onyx_dual dut(.*);
 always #8.333 clk=~clk;
 task bus(input bit write,input [9:0] a,input [31:0] data,input bit err);
 begin
    req=1; we=write; addr=a; wdata=data;
    @(negedge clk);
    if(rsp_valid!==1 || rsp_error!==err || (!write && !err && rdata!==data))
        $fatal(1,"addr %h got %h err %b expected %h err %b",a,rdata,rsp_error,data,err);
    req=0;
 end endtask
 task wr(input [9:0] a,input [31:0] d); bus(1,a,d,0); endtask
 task rd(input [9:0] a,input [31:0] d); bus(0,a,d,0); endtask
 initial begin
    if($test$plusargs("waves")) begin $dumpfile("dual.vcd"); $dumpvars(0,tb_dual); end
    repeat(3) @(negedge clk); rst_n=1;
    for(i=0;i<512;i=i+1) wr(i,16'h5a00^i);
    for(i=0;i<512;i=i+1) rd(i,16'h5a00^i);
    $display("PASS two independent SRAMs, 512 writes and reads");
    wr('h201,'h20f0); // open drain P5
    wr(0,'h8040); wr(1,'hb000); wr(2,'h8840); wr(3,'hf000);
    wr('h100,'hbc00); wr('h101,'h8840); wr('h102,'h8a40); wr('h103,'hf000);
    wr('h200,3); bus(1,0,0,1); bus(1,'h201,0,1);
    repeat(10) @(negedge clk);
    if(dut.halted!==3 || dut.fault!==0 || gpio_oe!==8'h11 || gpio_out!==8'h11)
       $fatal(1,"event or OD high %h %h",gpio_oe,gpio_out);
    rd('h203,0); rd('h204,16);
    wr('h200,0); wr('h204,16); rd('h204,0);
    $display("PASS simultaneous run, event await-clear, ownership, OD release, write protection");
    wr(0,'ha800); wr(1,'h9980); wr(2,'hf000); // PULL OSR, PUSH OSR
    wr('h200,1);
    wr('h100,'h8a00); wr('h101,'ha800); wr('h102,'h9980); wr('h103,'hf000);
    if(dut.engine0.blocked!==1) $fatal(1,"expected PULL wait");
    wr('h200,3); wr('h210,'hdeadbeef); wr('h220,'h12345678);
    repeat(6) @(negedge clk);
    if(gpio_oe!==32 || gpio_out!==0) $fatal(1,"OD low");
    rd('h211,'hdeadbeef); rd('h221,'h12345678);
    bus(0,'h211,0,1); bus(1,'h100,0,1);
    for(i=0;i<4;i=i+1) wr('h210,i);
    bus(1,'h210,5,1);
    $display("PASS live peer programming, isolated TX/RX FIFOs, empty/full errors and OD low");
    wr('h200,0); rd(0,'ha800);
    gpio_in='h69; repeat(2) @(negedge clk); rd('h205,'h69);
    wr(0,'hffff); wr('h100,'h8840); wr('h101,'hf000);
    wr('h200,3); repeat(6) @(negedge clk);
    if(dut.fault!==1 || gpio_oe!==16 || gpio_out!==16) $fatal(1,"fault isolation");
    $display("PASS synchronized input and independent fault containment");
    $finish;
 end
 initial #100000 $fatal(1,"timeout");
endmodule
