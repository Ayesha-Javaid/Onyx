
module fifo_formal(
    input wire clk
);

    // Symbolic inputs

    (* anyseq *) reg rst_n;
    (* anyseq *) reg put;
    (* anyseq *) reg take;
    (* anyseq *) reg [31:0] din;

    // DUT outputs

    wire [31:0] dout;
    wire full;
    wire empty;

    // Instantiate the actual Onyx FIFO

    onyx_fifo dut (
        .clk   (clk),
        .rst_n (rst_n),
        .din   (din),
        .put   (put),
        .take  (take),
        .dout  (dout),
        .full  (full),
        .empty (empty)
    );

    // Establish initial reset

    initial assume(!rst_n);

    // Track whether a previous clock sample exists

    reg past_valid = 0;

    always @(posedge clk)
        past_valid <= 1;

    // Independent reference occupancy

    reg [2:0] count;

    wire accepted_write = put && (count < 4);
    wire accepted_read  = take && (count != 0);

    always @(posedge clk) begin

        if (!rst_n)
            count <= 0;

        else begin

            case ({accepted_write, accepted_read})

                2'b10: count <= count + 1'b1;

                2'b01: count <= count - 1'b1;

                default: count <= count;

            endcase

        end

    end

    // Formal assertions

    always @(posedge clk) begin

        if (past_valid) begin

            // P1: Occupancy must remain legal

            assert(count <= 4);

            // P2: Full and empty are mutually exclusive

            assert(!(full && empty));

            // P3: Correct empty indication

            assert(empty == (count == 0));

            // P4: Correct full indication

            assert(full == (count == 4));

            // P5: Reset must empty the FIFO

            if (!$past(rst_n)) begin

                assert(empty);
                assert(!full);
                assert(count == 0);

            end

        end

    end

    // Coverage objectives

    always @(posedge clk) begin

        if (past_valid && rst_n) begin

            cover(full);

            cover(full && put);

            cover(empty && take);

            cover(put && take && !empty && !full);

        end

    end

endmodule