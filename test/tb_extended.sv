`timescale 1ns/1ps
module tb_extended;
    logic clk=0, rst_n=0;
    logic [15:0] mem[0:255], instr;
    logic [7:0] gpio_in=0, peer_set=0, peer_clear=0;
    logic [2:0] side_pin=2;
    wire [7:0] pc, pins, oe, events, event_set, event_clear, flags;
    wire [15:0] x,y,limit;
    wire [31:0] isr,osr,rx_data;
    logic [31:0] tx_data=0;
    logic tx_valid=0,rx_ready=0;
    wire fetch, halted, fault, tx_ready, rx_valid;
    integer i;
    onyx_engine dut(.*);
    onyx_events fabric(clk,rst_n,event_set,peer_set,event_clear,peer_clear,events);
    always #8.333333 clk=~clk;
    always @(posedge clk) if(fetch) instr<=mem[pc];
    task tick(input integer n);
        repeat(n) @(negedge clk);
    endtask
    task boot;
        begin
            rst_n=0; tick(2); rst_n=1; tick(1);
        end
    endtask
    task done;
        if ({fault,halted}!==2'b01) $fatal(1,"Expected clean halt pc=%h",pc);
    endtask
    initial begin
        if ($test$plusargs("waves")) begin
            $dumpfile("extended.vcd"); $dumpvars(0,tb_extended);
        end
        mem[0]=16'h1003; mem[1]=16'hd002; mem[2]=16'h2100; mem[3]=16'hd301;
        mem[4]=16'hd403; mem[5]=16'hd608; mem[6]=16'hd803; mem[7]=16'hdc01;
        mem[8]=16'hde02; mem[9]=16'hda05; mem[10]=16'h570c; mem[11]=16'hffff;
        mem[12]=16'hf004; mem[13]=16'h580f; mem[14]=16'hffff; mem[15]=16'hf000;
        boot(); tick(16); done();
        if(x!==5 || y!==4 || flags[1:0]!==2) $fatal(1,"ALU");
        $display("PASS ALU, MOV and comparisons");

        // Rising edge exactly LIMIT clocks after first test wins.
        mem[0]=16'h1603; mem[1]=16'h6840; mem[2]=16'h6440;
        mem[3]=16'h6c40; mem[4]=16'h5b06; mem[5]=16'hffff; mem[6]=16'hf000;
        boot(); tick(3);
        if (fetch!==0 || pc!==2) $fatal(1,"wait stalled");
        tick(1); gpio_in=1; tick(2);
        if (flags[2]!==0 || instr!==16'h6c40) $fatal(1,"edge priority");
        tick(4);
        if (flags[2]!==1) $fatal(1,"fall timeout");
        tick(3); done();
        mem[0]=16'he300; mem[1]=16'hf000;
        gpio_in=0; boot(); tick(2); gpio_in=2; tick(17); gpio_in=0; tick(2); done();
        if(x!==17 || flags[2]!==0) $fatal(1,"width %d",x);
        mem[0]=16'h1602; mem[1]=16'he3c0; mem[2]=16'hf000;
        boot(); tick(4); gpio_in=2; tick(1); done();
        if(flags[2]!==1 || y!==0) $fatal(1,"measurement timeout");
        $display("PASS WAIT, timeout priority and MEASURE");

        mem[0]=16'h160a; mem[1]=16'hc000; mem[2]=16'hc405; mem[3]=16'h8040;
        mem[4]=16'hc800; mem[5]=16'h8000; mem[6]=16'hcc00; mem[7]=16'hc401;
        mem[8]=16'hf000; boot(); tick(2);
        for(i=1;i<=14;i=i+1) begin
            tick(1);
            if(pins[0] !== (i>=6 && i<11)) $fatal(1,"AT %0d",i);
        end
        done();
        if(x!==12 || flags[3]!==1) $fatal(1,"stamp/late");
        $display("PASS MARK, AT, ATREG, STAMP and LATE");

        mem[0]=16'hb100; mem[1]=16'hb500; mem[2]=16'hb900; mem[3]=16'hbd00; mem[4]=16'hf000;
        boot(); tick(1);
        if(events!==4) $fatal(1,"signal");
        tick(3);
        if(events!==0 || fetch!==0) $fatal(1,"await");
        peer_set=4; tick(3);
        if(events!==4) $fatal(1,"set priority");
        peer_set=0; tick(1); done();
        mem[0]=16'hbd00; mem[1]=16'hf000;
        boot(); peer_set=4; tick(1); peer_set=0; tick(2); done();
        if(events!==0) $fatal(1,"consume");
        $display("PASS event wait, consume and simultaneous set");

        mem[0]=16'ha800; mem[1]=16'h2230; mem[2]=16'h2080;
        mem[3]=16'h9800; mem[4]=16'h9800; mem[5]=16'h9800; mem[6]=16'h9800;
        mem[7]=16'h9000; mem[8]=16'h9880; mem[9]=16'hf001; mem[10]=16'hf002;
        mem[11]=16'ha000; mem[12]=16'hf003; mem[13]=16'hf000;
        boot(); tick(5);
        if(fetch!==0 || pc!==1) $fatal(1,"empty TX stall");
        tx_data=32'hca123456; tx_valid=1; tick(1); tx_valid=0; tick(10);
        if(flags[6:5]!==3 || fetch!==0 || x!==16'hca) $fatal(1,"full RX");
        rx_ready=1;
        for(i=0;i<5;i=i+1) begin
            if(!rx_valid || rx_data!==(i==4 ? 32'hca : tx_data)) $fatal(1,"RX order");
            tick(1);
        end
        if(flags[6]!==1) $fatal(1,"empty nonblocking");
        tick(2); done();
        if(rx_valid!==0 || isr!==0 || osr!==0 || flags[6]!==0) $fatal(1,"clear");
        $display("PASS FIFO backpressure, ordering, nonblocking and CTRL");
        $finish;
    end
endmodule
