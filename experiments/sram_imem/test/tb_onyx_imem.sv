`timescale 1ns/1ps

module tb_onyx_imem;

    logic        clk;
    logic        en;
    logic        we;
    logic [7:0]  addr;
    logic [15:0] wdata;
    logic [15:0] rdata;

    logic [15:0] reference_mem [0:255];

    integer errors;
    integer i;

    onyx_imem dut (
        .clk   (clk),
        .en    (en),
        .we    (we),
        .addr  (addr),
        .wdata (wdata),
        .rdata (rdata)
    );

    // Approximately 60 MHz
    initial clk = 0;
    always #8.333333 clk = ~clk;

    task automatic write_mem(
        input logic [7:0]  address,
        input logic [15:0] data
    );
        begin
            @(negedge clk);

            en    = 1;
            we    = 1;
            addr  = address;
            wdata = data;

            @(posedge clk);
            #1;

            reference_mem[address] = data;
        end
    endtask

    task automatic read_mem(
        input logic [7:0] address
    );
        begin
            @(negedge clk);

            en   = 1;
            we   = 0;
            addr = address;

            @(posedge clk);
            #1;

            if (rdata !== reference_mem[address]) begin
                $display(
                    "ERROR addr=%0d expected=%h actual=%h",
                    address,
                    reference_mem[address],
                    rdata
                );

                errors = errors + 1;
            end
        end
    endtask

    initial begin

        $dumpfile("onyx_imem.vcd");
        $dumpvars(0, tb_onyx_imem);

        errors = 0;
        en     = 0;
        we     = 0;
        addr   = 0;
        wdata  = 0;

        repeat (3) @(posedge clk);

        // Test 1: Sequential writes

        $display("TEST 1 - Sequential writes");

        for (i = 0; i < 256; i = i + 1)
            write_mem(i[7:0], 16'hA500 | i);

        // Test 2: Sequential readback

        $display("TEST 2 - Sequential readback");

        for (i = 0; i < 256; i = i + 1)
            read_mem(i[7:0]);

        // Test 3: Random data

        $display("TEST 3 - Random writes");

        for (i = 0; i < 256; i = i + 1)
            write_mem(i[7:0], $urandom);

        // Test 4: Reverse readback

        $display("TEST 4 - Reverse readback");

        for (i = 255; i >= 0; i = i - 1)
            read_mem(i[7:0]);

        // Test 5: Boundary addresses

        $display("TEST 5 - Boundary addresses");

        write_mem(8'h00, 16'hDEAD);
        write_mem(8'hFF, 16'hBEEF);

        read_mem(8'h00);
        read_mem(8'hFF);

        // Test 6: Disabled write

        $display("TEST 6 - Disabled write");

        @(negedge clk);

        en    = 0;
        we    = 1;
        addr  = 8'h00;
        wdata = 16'hFFFF;

        @(posedge clk);
        #1;

        if (rdata !== 16'hBEEF)
            errors = errors + 1;

        read_mem(8'h00);

        // Test 7: Random accesses

        $display("TEST 7 - Random accesses");

        for (i = 0; i < 1000; i = i + 1) begin

            if ($urandom_range(0, 1))
                write_mem($urandom, $urandom);
            else
                read_mem($urandom);

        end

        // Final memory verification

        for (i = 0; i < 256; i = i + 1)
            read_mem(i[7:0]);

        if (errors == 0)
            $display("PASS - All SRAM tests passed");
        else
            $fatal(1, "FAIL - %0d errors", errors);

        $finish;

    end

endmodule