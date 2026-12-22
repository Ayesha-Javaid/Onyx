`timescale 1ns/1ps
module tb_engine;
    logic clk=0, rst_n=0;
    logic [15:0] mem[0:255], instr;
    logic [7:0] gpio_in=0;
    logic [2:0] side_pin=2;
    wire [7:0] pc, pins, oe;
    wire [15:0] x,y,limit;
    wire [31:0] isr,osr;
    wire fetch, halted, fault;
    integer i;
    wire [31:0] tx_data=0; wire [31:0] rx_data; wire tx_valid=0,rx_ready=0; wire tx_ready,rx_valid;
    wire [7:0] events=0; wire [7:0] event_set,event_clear,flags;
    onyx_engine dut (.*);
    always #8.333333 clk = ~clk;
    always @(posedge clk) if (fetch) instr <= mem[pc];

    task boot;
        begin
            rst_n=0;
            repeat(2) @(negedge clk);
            if (oe !== 0 || fault !== 0) $fatal(1,"reset");
            rst_n=1;
            @(negedge clk); // fill
        end
    endtask

    localparam [9:0] FRAME={1'b1,8'h41,1'b0};
    localparam [7:0] TX=8'h96, RX=8'h35;
    initial begin
        if ($test$plusargs("waves")) begin
            if ($test$plusargs("loops")) $dumpfile("loops.vcd");
            else $dumpfile("onyx_engine.vcd");
            $dumpvars(0,tb_engine);
        end
        $readmemh("firmware/blink.hex",mem,0,2);
        mem[3]=16'hffff;
        boot();
        for(i=0;i<600;i=i+1) begin
            @(negedge clk);
            if(pins !== (i%60<30 ? 8'd1 : 8'd0) || oe !== 1 || halted !== 0 || fault !== 0)
                $fatal(1,"blink cycle %0d",i);
        end
        $display("PASS blink and branch flush");
        if ($test$plusargs("loops")) $readmemh("firmware/uart_loop.hex",mem,0,8);
        else $readmemh("firmware/uart.hex",mem,0,12);
        boot();
        @(negedge clk); // SET OSR
        if ($test$plusargs("loops")) @(negedge clk);
        for(i=0;i<660;i=i+1) begin
            @(negedge clk);
            if(pins[0] !== (i<60 ? 1'b1 : FRAME[i/60-1]) || oe!==1 || halted!==0)
                $fatal(1,"UART cycle %0d",i);
        end
        repeat(3) @(negedge clk);
        if({fault,halted,pins[0]}!==3'b011 || osr!==0) $fatal(1,"UART halt");
        $display("PASS UART 0x41, 60 clocks per bit");
        if ($test$plusargs("loops")) $readmemh("firmware/spi_loop.hex",mem,0,11);
        else $readmemh("firmware/spi.hex",mem,0,22);
        boot();
        repeat(9) @(negedge clk);
        if ($test$plusargs("loops")) @(negedge clk);
        for(i=0;i<96;i=i+1) begin
            gpio_in[1]=RX[i/12];
            @(negedge clk);
            if(oe!==8'h0d || pins[3]!==0 || pins[2] !== (i%12>=6) || pins[0]!==TX[i/12])
                $fatal(1,"SPI cycle %0d",i);
        end
        repeat(8) @(negedge clk);
        if(isr!==32'h35000000 || pins[3:2]!==2'b10 || {fault,halted}!==2'b01)
            $fatal(1,"SPI readback %h",isr);
        $display("PASS SPI LSB first, TX 96 RX 35");
        mem[0]=16'h1034; mem[1]=16'h1212; mem[2]=16'h1178; mem[3]=16'h1356;
        mem[4]=16'h16bc; mem[5]=16'h179a; mem[6]=16'h1401; mem[7]=16'h1505;
        mem[8]=16'h33c2; mem[9]=16'h4440; // left IN P1 toggle P2, OUT P2 conflict
        gpio_in=2;
        boot();
        repeat(11) @(negedge clk);
        if(x!==16'h1234 || y!==16'h5678 || limit!==16'h9abc || isr!==1 || pins!==5)
            $fatal(1,"registers or repeated shift");
        @(negedge clk);
        if({fault,halted}!==3 || oe!==0 || pins!==5) $fatal(1,"collision");
        mem[0]=16'h1801;
        for(i=1;i<=32;i=i+1) mem[i]=16'h4100;
        mem[33]=16'hffff;
        boot();
        @(negedge clk);
        for(i=1;i<=32;i=i+1) begin
            @(negedge clk);
            if(pins[0] !== (i==32) || oe!==0) $fatal(1,"left OUT");
        end
        @(negedge clk);
        if({fault,halted}!==3) $fatal(1,"invalid word");
        $display("PASS SET, shifts, delay, toggle and faults");
        $finish;
    end
endmodule
