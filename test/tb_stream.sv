`timescale 1ns/1ps
module tb_stream;
    logic clk=0, rst_n=0;
    logic [15:0] mem[0:255], instr;
    logic [7:0] gpio_in=0;
    logic [2:0] side_pin=7;
    wire [7:0] pins, oe;
    wire [31:0] osr;
    wire fetch, halted, fault;
    integer i;
    logic [31:0] tx_data=0; wire [31:0] rx_data; logic tx_valid=0,rx_ready=0; wire tx_ready,rx_valid;
    wire [7:0] events=0; wire [7:0] event_set,event_clear,flags;
    logic run=0, prog_en=0, prog_we=0;
    logic [7:0] prog_addr=0;
    logic [15:0] prog_wdata=0;
    wire prog_ready;
    wire [15:0] prog_rdata;
    onyx_core dut(.*);
    always #8.333333 clk = ~clk;
    assign fetch=dut.fetch;
    assign instr=dut.instr;
    assign osr=dut.engine.osr;
    task load(input integer count);
        integer j;
        begin
            run=0; tx_valid=0; rx_ready=0;
            repeat(2) @(negedge clk);
            rst_n=1; prog_en=1; prog_we=1;
            for(j=0;j<count;j=j+1) begin
                prog_addr=j; prog_wdata=mem[j]; @(negedge clk);
            end
            prog_en=0; run=1;
            @(negedge clk); // first fetch
        end
    endtask
    integer n,t,d,j,m,h;
    reg [31:0] w[0:1], expected, piece;
    initial begin
        if ($test$plusargs("waves")) begin
            $dumpfile("stream.vcd"); $dumpvars(0,tb_stream);
        end
        // Empty TX, side toggle, delay, and no prefetch after final OUT.
        $readmemh("firmware/stream.hex",mem,0,7);
        load(8);
        repeat(6) @(negedge clk);
        if (fetch!==0 || pins!==0 || instr!==16'h40c2) $fatal(1,"TX stall");
        tx_valid=1; tx_data=8'hab; @(negedge clk);
        if(pins!==0) $fatal(1,"empty bypass");
        tx_data=8'h32; @(negedge clk); tx_valid=0;
        repeat(3) begin
            if(pins!==8'h8b) $fatal(1,"delay");
            @(negedge clk);
        end
        if(pins!==8'h0a) $fatal(1,"second nibble");
        @(negedge clk); if(pins!==8'h82) $fatal(1,"reload");
        @(negedge clk); if(pins!==8'h03) $fatal(1,"last nibble");
        @(negedge clk); if(!halted || fault) $fatal(1,"halt");
        // RX saturation. On resume sample the current GPIO, exactly once.
        mem[0]=16'h1904; mem[1]=16'h1c08;
        for(j=2;j<12;j=j+1) mem[j]=16'h31c0;
        mem[12]=16'hf000;
        load(13);
        repeat(2) @(negedge clk);
        for(j=0;j<9;j=j+1) begin gpio_in=j; @(negedge clk); end
        gpio_in=9;
        repeat(4) begin
            @(negedge clk);
            if(fetch!==0 || pins!==128 || dut.engine.isr!==8) $fatal(1,"RX stall");
        end
        rx_ready=1;
        for(j=0;j<5;j=j+1) begin
            if(j==1) gpio_in=10;
            if(rx_valid!==1 || rx_data!==(j==4 ? 32'h8a : 34*j+1)) $fatal(1,"queue %d %h",j,rx_data);
            @(negedge clk);
        end
        if(rx_valid!==0 || pins!==0 || halted!==1 || fault!==0) $fatal(1,"drain");
        $display("PASS TX starvation, delay, side-set, RX backpressure and resume");
        if ($test$plusargs("waves")) $dumpoff;
        for(n=1;n<=8;n=n*2)
        for(t=8;t<=32;t=t*2)
        for(d=0;d<2;d=d+1) begin
            m=t/n; h=2*m;
            mem[0]=16'h1a00+n; mem[1]=16'h1900+n;
            mem[2]=16'h1b00+t; mem[3]=16'h1c00+t;
            mem[4]=16'h15ff;
            for(j=0;j<h;j=j+1) begin
                mem[5+j]=d ? 16'h4100 : 16'h4000;
                mem[5+h+j]=d ? 16'h3100 : 16'h3000;
            end
            mem[5+2*h]=16'hf000;
            load(6+2*h);
            w[0]=$random; w[1]=$random;
            tx_valid=1; tx_data=w[0]; @(negedge clk);
            tx_data=w[1]; @(negedge clk); tx_valid=0;
            repeat(3) @(negedge clk);
            for(j=0;j<h;j=j+1) begin
                @(negedge clk);
                piece=w[j/m] >> (d ? 32-n*(j%m+1) : n*(j%m));
                if(pins!==(piece & ((1<<n)-1))) $fatal(1,"OUT %d %d %d",n,t,d);
            end
            rx_ready=1;
            for(j=0;j<h;j=j+1) begin
                gpio_in=$random;
                if(j%m==0) expected=0;
                piece=gpio_in & ((1<<n)-1);
                expected=d ? (expected<<n)|piece : (expected>>n)|(piece<<(32-n));
                @(negedge clk);
                if(rx_valid!==(j%m==m-1) || (rx_valid && rx_data!==expected)) $fatal(1,"IN %d %d %d",n,t,d);
            end
            @(negedge clk);
            if({halted,fault,rx_valid,dut.engine.tx_empty}!==4'b1001) $fatal(1,"end");
        end
        $display("PASS 24 stream combinations, two words each direction");
        $finish;
    end
    initial #2000000 $fatal(1,"watchdog");
endmodule
