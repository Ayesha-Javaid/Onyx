module onyx_core(
    input wire clk, rst_n, run,
    input wire prog_en, prog_we,
    input wire [7:0] prog_addr,
    input wire [15:0] prog_wdata,
    output wire prog_ready,
    output wire [15:0] prog_rdata,
    input wire [7:0] gpio_in, events,
    input wire [2:0] side_pin,
    output wire [7:0] pins, oe, event_set, event_clear, flags,
    input wire [31:0] tx_data,
    input wire tx_valid, rx_ready,
    output wire tx_ready, rx_valid,
    output wire [31:0] rx_data,
    output wire halted, fault
);
    // All host signals synchronous to clk. Dropping run resets engine and FIFOs.
    wire execute = rst_n && run;
    assign prog_ready = rst_n && !run;
    wire fetch, tx_ok, rx_ok;
    wire [7:0] pc;
    wire [15:0] instr;
    wire access_prog = prog_ready && prog_en;
    wire men = fetch || access_prog;
    wire wen = access_prog && prog_we;
    wire [7:0] addr = run ? pc : prog_addr;
    assign prog_rdata = instr; // valid after accepted host read
    assign tx_ready = execute && tx_ok;
    assign rx_valid = execute && rx_ok;

    onyx_engine engine (
        .clk(clk), .rst_n(execute), .instr(instr), .pc(pc), .fetch(fetch),
        .gpio_in(gpio_in), .side_pin(side_pin), .pins(pins), .oe(oe),
        .tx_data(tx_data), .tx_valid(tx_valid && execute), .tx_ready(tx_ok),
        .rx_data(rx_data), .rx_ready(rx_ready && execute), .rx_valid(rx_ok),
        .events(events), .event_set(event_set), .event_clear(event_clear),
        .flags(flags), .halted(halted), .fault(fault),
        .x(), .y(), .isr(), .osr(), .limit()
    );

    // Default is the physical macro. Keep its name stable for PDN and placement.
`ifdef ONYX_GENERIC
    reg [15:0] mem [0:255];
    reg [15:0] q;
    always @(posedge clk) if (men) begin
        if (wen) mem[addr] <= prog_wdata;
        else q <= mem[addr];
    end
    assign instr = q;
`else
    RM_IHPSG13_1P_256x16_c2_bm_bist u_imem (
        .A_CLK(clk), .A_MEN(men), .A_REN(men && !wen), .A_WEN(wen),
        .A_ADDR(addr), .A_DIN(prog_wdata), .A_DOUT(instr),
        .A_BM(16'hffff), .A_DLY(1'b1),
        .A_BIST_CLK(1'b0), .A_BIST_EN(1'b0), .A_BIST_MEN(1'b0),
        .A_BIST_REN(1'b0), .A_BIST_WEN(1'b0), .A_BIST_ADDR(8'b0),
        .A_BIST_DIN(16'b0), .A_BIST_BM(16'b0)
    );
`endif
endmodule
