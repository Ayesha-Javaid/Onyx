// Synchronous first-word-fall-through queue. Full queues apply backpressure.
module onyx_fifo(
    input wire clk, rst_n,
    input wire [31:0] din,
    input wire put, take,
    output wire [31:0] dout,
    output wire full, empty
);
    logic [31:0] mem[0:3];
    logic [2:0] wr, rd;
    assign full = wr == {~rd[2],rd[1:0]};
    assign empty = wr == rd;
    assign dout = mem[rd[1:0]];
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            wr <= 0;
            rd <= 0;
        end else begin
            if (put && !full) begin
                mem[wr[1:0]] <= din;
                wr <= wr + 1'b1;
            end
            if (take && !empty) rd <= rd + 1'b1;
        end
    end
endmodule

// Broadcast flags. Both engines see the same old value. Set wins over clear.
module onyx_events(
    input wire clk, rst_n,
    input wire [7:0] set0, set1, clear0, clear1,
    output logic [7:0] events
);
    always_ff @(posedge clk)
        if (!rst_n) events <= 0;
        else events <= (events & ~(clear0 | clear1)) | set0 | set1;
endmodule
