`timescale 1ns/1ps

module tb_serial;

    logic clk   = 0;
    logic rst_n = 0;
    logic tck   = 0;
    logic tms   = 1;
    logic tdi   = 0;

    wire tdo;
    wire tdo_oe;

    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;

    tri1 [7:0] gpio_in; reg ack=0, i2c=0;
    for(genvar k=0;k<8;k++) assign gpio_in[k]=gpio_oe[k]?gpio_out[k]:1'bz;
    assign gpio_in[0]=ack?1'b0:1'bz;
    assign gpio_in[1]=i2c?1'bz:gpio_in[0];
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

  integer pc=0,i,n=0;
  reg [7:0] received=0;
  task automatic emit(input [15:0] w);
    begin bus(1,pc,w,0); pc=pc+1; end
  endtask
  always @(posedge gpio_in[2]) if(!i2c && gpio_in[3]===0) begin
    received[n]=gpio_in[0]; n=n+1;
  end
  always @(negedge clk) if(i2c && |(gpio_out & gpio_oe & 8'h03)) $fatal(1,"active high");
  initial begin
    #200; rst_n=1; repeat(5) tick(1,0); tick(0,0); scan(1,4,2);
    emit('h1896); emit('h1408); emit('h150d); emit('h8605);
    repeat(8) begin emit('h4045); emit('h3285); end
    emit('h8405); emit('h8640); emit('h2280); emit('h9800); emit('hf000);
    bus(1,'h200,1,0);
    if(n!=8 || received!==8'h96 || gpio_in[3]!==1) $fatal(1,"SPI %h %d",received,n);
    bus(0,'h211,'h96,0);
    $display("PASS SPI mode 0 loopback");
    bus(1,'h200,0,0); i2c=1; pc=0;
    bus(1,'h201,'h03f0,0);
    emit('h824f); emit('h804f); emit('h800f);
    for(i=7;i>=0;i=i-1) begin
      emit('h820f); emit((8'ha0>>i)&1?'h804f:'h800f);
      emit('h824f); emit('h6480);
    end
    emit('h820f); emit('h804f); emit('h824f); emit('h6480); emit('h3000);
    emit('h820f); emit('h800f); emit('h824f); emit('h804f); emit('h9800); emit('hf000);
    fork
      bus(1,'h200,1,0);
      begin
        @(negedge gpio_in[0]); if(gpio_in[1]!==1) $fatal(1,"START");
        repeat(8) begin @(posedge gpio_in[1]); received={received[6:0],gpio_in[0]}; end
        if(received!==8'ha0) $fatal(1,"address %h",received);
        @(negedge gpio_in[1]); #400; if(gpio_oe[0]!==0) $fatal(1,"SDA held");
        ack=1; @(posedge gpio_in[1]); @(negedge gpio_in[1]); ack=0;
        @(posedge gpio_in[1]); if(gpio_in[0]!==0) $fatal(1,"STOP setup");
        @(posedge gpio_in[0]); if(gpio_in[1]!==1) $fatal(1,"STOP");
      end
    join
    bus(0,'h211,0,0);
    $display("PASS I2C address and ACK"); $finish;
  end
  initial #6000000 $fatal(1,"timeout");
endmodule
