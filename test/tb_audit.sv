`timescale 1ns/1ps

module tb_audit;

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

  integer pc,i;
  reg [15:0] packet;
  reg [31:0] pattern;
  reg [1:0] line_state;
  task automatic emit(input [15:0] w);
    begin bus(1,pc,w,0); pc=pc+1; end
  endtask
  task automatic symbol(input [1:0] state_code,input integer cycles);
    begin emit(16'h1400|state_code); emit(cycles-2); end
  endtask
  task automatic check_symbol(input [1:0] val,input integer cycles);
    repeat(cycles) begin
      @(negedge clk);
      if(gpio_oe!==8'h03 || gpio_out[1:0]!==val) $fatal(1,"symbol %b expected %b",gpio_out,val);
    end
  endtask
  initial begin
    #200; rst_n=1; repeat(5) tick(1,0); tick(0,0); scan(1,4,2);
    pc=0; packet=16'hd280; // SYNC + ACK, LSB first, P0 D+, P1 D-
    emit('h1402); emit('h1503);
    line_state=2;
    for(i=0;i<16;i=i+1) begin
      if(!packet[i]) line_state=~line_state;
      symbol(line_state,40);
    end
    symbol(0,80); symbol(2,40); emit('h1500); emit('hf000);
    fork
      bus(1,'h200,1,0);
      begin
        @(posedge gpio_oe[0]); check_symbol(2,1);
        // K J K J K J K K | J J K J J K K K
        for(i=0;i<16;i=i+1) check_symbol((16'he4d5>>i)&1 ? 1:2,40);
        check_symbol(0,80); check_symbol(2,40);
        @(negedge clk); if(gpio_oe!==0) $fatal(1,"release");
      end
    join
    $display("PASS low-speed USB ACK digital waveform");
    bus(1,'h200,0,0); pc=0; pattern=32'hd5555555;
    emit('h1400); emit('h1503);
    for(i=0;i<32;i=i+1) begin
      symbol(pattern[i]?2:1,3); symbol(pattern[i]?1:2,3);
    end
    emit('h1500); emit('hf000);
    fork
      bus(1,'h200,1,0);
      begin
        @(posedge gpio_oe[0]); check_symbol(0,1);
        for(i=0;i<32;i=i+1) begin
          check_symbol(pattern[i]?2:1,3); check_symbol(pattern[i]?1:2,3);
        end
        @(negedge clk); if(gpio_oe!==0) $fatal(1,"release");
      end
    join
    $display("PASS 32 Manchester bits at 6 cycles per bit"); $finish;
  end
  initial #10000000 $fatal(1,"timeout");
endmodule
