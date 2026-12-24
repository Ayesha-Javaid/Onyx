`timescale 1ns/1ps
module tb_lanes;
    logic clk=0, rst_n=0;
    logic [15:0] mem[0:255], instr;
    logic [7:0] gpio_in=0;
    logic [2:0] side_pin=2;
    wire [7:0] pc, pins, oe;
    wire [15:0] x,y,limit;
    wire [31:0] isr,osr;
    wire fetch, halted, fault;
    integer i;
    logic [31:0] tx_data=0; wire [31:0] rx_data; logic tx_valid=0,rx_ready=0; wire tx_ready,rx_valid;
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

    integer n,b,d,r,s,k,num;
    reg bad;
    reg [7:0] expected;
    reg [31:0] word,ei,eo;
    initial begin
        if ($test$plusargs("waves")) begin
            $dumpfile("lanes.vcd");
            $dumpvars(0,tb_lanes);
        end
        $readmemh("firmware/lanes.hex",mem,0,7);
        gpio_in=8'h30;
        boot();
        repeat(5) @(negedge clk);
        repeat(3) begin
            if (pins!==11 || osr!==10 || oe!==15) $fatal(1,"low nibble");
            @(negedge clk);
        end
        if (pins!==10 || osr!==0) $fatal(1,"high nibble");
        @(negedge clk);
        if (isr!==32'hc0000000) $fatal(1,"independent IN width");
        @(negedge clk);
        if (halted!==1 || fault!==0) $fatal(1,"demo halt");
        if ($test$plusargs("waves")) $dumpoff;
        num=0;
        for(n=1;n<=8;n=n*2)
        for(b=0;b<8;b=b+1)
        for(d=0;d<2;d=d+1)
        for(r=0;r<2;r=r+1)
        for(s=0;s<4;s=s+1)
        for(i=0;i<8;i=i+1) begin
            side_pin=i; word=$random; gpio_in=$random;
            mem[0]=16'hA800;
            mem[1]=16'h14A5;
            mem[2]=16'h155A;
            mem[3]=(d ? 16'h1A00 : 16'h1900) | n;
            mem[4]={d ? 4'h4 : 4'h3,b[2:0],r[0],s[1:0],6'd2};
            mem[5]=16'hF000;
            tx_valid=1; tx_data=word;
            boot();
            tx_valid=0;
            repeat(5) @(negedge clk);
            bad=(b+n>8) || (s!=0 && i>=b && i<b+n);
            expected=8'hA5; ei=0; eo=word;
            if (!bad) begin
                for(k=0;k<n;k=k+1)
                    if(d) expected[b+k]=word[r ? 32-n+k : k];
                    else ei[r ? k : 32-n+k]=gpio_in[b+k];
                if(d) eo=r ? word<<n : word>>n;
                case(s)
                    1: expected[i]=0;
                    2: expected[i]=1;
                    3: expected[i]=~expected[i];
                endcase
            end
            repeat(3) begin
                if(fault!==bad || halted!==bad || oe!==(bad ? 8'h00 : 8'h5A) ||
                   pins!==expected || osr!==eo || isr!==ei)
                    $fatal(1,"case %0d n=%0d base=%0d instr=%h side_pin=%d",num,n,b,mem[4],i);
                @(negedge clk);
            end
            if(halted!==1 || fault!==bad) $fatal(1,"delay");
            num=num+1;
        end
        $display("PASS parallel demo and %0d lane cases",num);
        $finish;
    end
endmodule
