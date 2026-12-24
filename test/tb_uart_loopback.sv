`timescale 1ns/1ps

module tb_uart_loopback;

    logic clk   = 0;
    logic rst_n = 0;
    logic tck   = 0;
    logic tms   = 1;
    logic tdi   = 0;

    wire tdo;
    wire tdo_oe;

    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;
    wire uart_line = gpio_oe[0] ? gpio_out[0] : 1'b1;
    wire [7:0] gpio_in = {6'b0,uart_line,1'b0};

    onyx_top dut (.*);

    // Approximately 60 MHz
    always #8.333 clk = ~clk;

    // Generate a JTAG clock pulse
    task automatic tick(
        input bit m,
        input bit d
    );
        begin
            tms = m;
            tdi = d;

            #100;
            tck = 1;

            #100;
            tck = 0;

            #100;
        end
    endtask

    logic [43:0] result;

    // Perform an instruction or data register scan
    task automatic scan(
        input bit ir,
        input integer n,
        input [43:0] bits
    );

        integer i;

        begin

            tick(1,0);

            if (ir)
                tick(1,0);

            tick(0,0);
            tick(0,0);

            for (i=0; i<n; i=i+1) begin

                if (tdo_oe !== 1)
                    $fatal(1,"TDO enable failed");

                result[i] = tdo;

                tick(i == n-1, bits[i]);

            end

            if (tdo_oe !== 0)
                $fatal(1,"TDO release failed");

            tick(1,0);
            tick(0,0);

        end

    endtask

    // Perform and verify a host transaction
    task automatic bus(
        input bit w,
        input [9:0] a,
        input [31:0] d,
        input bit e
    );

        begin

            scan(0,44,{1'b1,w,a,d});

            scan(0,44,44'b0);

            if (result[33:32] !== {1'b1,e} ||
                (!w && !e && result[31:0] !== d))

                $fatal(1,
                    "Address %h Reply %h Expected %h",
                    a,result,d);

        end

    endtask

    // Verify the external frame independently of the Onyx receiver.
    task automatic send_check(input logic [7:0] value);
        logic [9:0] expected;
        integer j;
        begin
            expected = {1'b1,value,1'b0};
            if (gpio_oe[1:0] !== 2'b01 || uart_line !== 1'b1)
                $fatal(1,"Expected P0 idle high and P1 released");
            fork
                bus(1,10'h210,{24'b0,value},0);
                begin
                    @(negedge uart_line);
                    for (j=0; j<600; j=j+1) begin
                        @(negedge clk);
                        if (gpio_oe[1:0] !== 2'b01 ||
                            uart_line !== expected[j/60])
                            $fatal(1,"TX %h cycle %0d got %b",value,j,uart_line);
                    end
                end
            join
            bus(0,10'h221,{24'b0,value},0);
            $display("PASS P0 -> P1 byte 0x%02h",value);
        end
    endtask

    integer i;
    initial begin
        if ($test$plusargs("waves")) begin
            $dumpfile("uart_loopback.vcd");
            $dumpvars(1,tb_uart_loopback);
        end
        #200;
        rst_n = 1;
        repeat(5) tick(1,0);
        tick(0,0);
        scan(1,4,2);                    // ONYX_ACCESS
        if (result[3:0] !== 1) $fatal(1,"IR capture");
        bus(1,10'h200,0,0);            // Both engines stopped
        bus(1,10'h201,32'hF2,0);       // P0 owned by E0, P1 by E1, push-pull

        // TX: idle, wait for data, start, 8 bits, stop, repeat.
        bus(1,10'h000,16'h807B,0);
        bus(1,10'h001,16'hA800,0);
        bus(1,10'h002,16'h803B,0);
        for (i=3;i<=10;i=i+1) bus(1,i,16'h403B,0);
        bus(1,10'h00B,16'h807B,0);
        bus(1,10'h00C,16'h5001,0);    // JMP local PC 1

        // RX: wait for falling edge on P1, then sample at bit centers.
        bus(1,10'h100,16'h6C80,0);
        bus(1,10'h101,16'h0058,0);    // 1 WAIT completion + 89 delay cycles
        for (i=2;i<=9;i=i+1) bus(1,256+i,16'h323B,0);
        bus(1,10'h10A,16'h2280,0);    // ISR = zero-extended ISR[31:24]
        bus(1,10'h10B,16'h9800,0);    // Blocking PUSH ISR
        bus(1,10'h10C,16'h5000,0);    // JMP local PC 0

        bus(1,10'h200,3,0);
        if ($test$plusargs("full")) begin
            for (i=0;i<256;i=i+1) send_check(i[7:0]);
        end else begin
            send_check(8'h00);
            send_check(8'hFF);
            send_check(8'h55);
            send_check(8'hAA);
            send_check(8'h01);
            send_check(8'h80);
            send_check(8'h96);
            send_check(8'hA5);
        end
        bus(0,10'h221,0,1);           // Empty RX must reject a second pop
        bus(0,10'h204,0,0);           // No denied pin drives
        bus(1,10'h200,0,0);
        $display("PASS UART loopback, empty RX and ownership checks");
        $finish;
    end
    initial begin
        #30000000;
        $fatal(1,"Timeout waiting for loopback");
    end
endmodule
