module onyx_imem (
    input  logic        clk,
    input  logic        en,
    input  logic        we,
    input  logic [7:0]  addr,
    input  logic [15:0] wdata,
    output logic [15:0] rdata
);

`ifdef ONYX_IHP

    RM_IHPSG13_1P_256x16_c2_bm_bist u_imem (
        .A_CLK       (clk),
        .A_MEN       (en),
        .A_WEN       (en && we),
        .A_REN       (en && !we),

        .A_ADDR      (addr),
        .A_DIN       (wdata),
        .A_DOUT      (rdata),

        .A_BM        (16'hFFFF),
        .A_DLY       (1'b1),

        // BIST disabled
        .A_BIST_CLK  (1'b0),
        .A_BIST_EN   (1'b0),
        .A_BIST_MEN  (1'b0),
        .A_BIST_WEN  (1'b0),
        .A_BIST_REN  (1'b0),
        .A_BIST_ADDR (8'h00),
        .A_BIST_DIN  (16'h0000),
        .A_BIST_BM   (16'h0000)
    );

`else

    // FPGA and generic RTL simulation
    logic [15:0] mem [0:255];

    always_ff @(posedge clk) begin
        if (en) begin
            if (we)
                mem[addr] <= wdata;
            else
                rdata <= mem[addr];
        end
    end

`endif

endmodule