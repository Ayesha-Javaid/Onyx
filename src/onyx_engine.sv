module onyx_engine(
    input  logic clk, rst_n,
    input  logic [15:0] instr,
    input  logic [7:0] gpio_in,  // already synchronized
    input  logic [2:0] side_pin, // keep stable during execution
    output logic [15:0] x, y, limit,
    output logic [31:0] isr, osr,
    output logic [7:0] pc, pins, oe,
    output logic fetch, halted, fault
);
    logic valid, illegal, shift_left;
    logic [11:0] remaining, extra;
    logic [3:0] op, dst;
    logic [7:0] imm;
    logic [2:0] pin_id, pin_mode;
    logic [1:0] side;

    wire shifting = op == onyx_pkg::IN || op == onyx_pkg::OUT;
    wire conflict = shifting && side != onyx_pkg::KEEP && pin_id == side_pin;

    onyx_decoder dec (.*);

    assign fetch = rst_n && !halted && (remaining == 0);

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            x <= 0;
            y <= 0;
            limit <= 0;
            isr <= 0;
            osr <= 0;
            pc <= 0;
            valid <= 0;
            remaining <= 0;
            pins <= 0;
            oe <= 0;
            halted <= 0;
            fault <= 0;
        end else if (!halted) begin
            if (remaining != 0)
                remaining <= remaining - 1'b1;
            else begin
                pc <= pc + 1'b1;
                valid <= 1;
                if (valid) begin
                    if (illegal || conflict) begin
                        fault <= 1;
                        halted <= 1;
                        oe <= 0;
                    end else case (op)
                        onyx_pkg::DELAY: remaining <= extra;
                        onyx_pkg::SET: begin
                            case (dst)
                                0: x <= {8'b0, imm};
                                1: y <= {8'b0, imm};
                                2: x[15:8] <= imm;
                                3: y[15:8] <= imm;
                                4: pins <= imm;
                                5: oe <= imm;
                                6: limit[7:0] <= imm;
                                7: limit[15:8] <= imm;
                                8: osr <= {24'b0, imm};
                                default: ;
                            endcase
                        end
                        onyx_pkg::IN, onyx_pkg::OUT: begin
                            // Commit once. SRAM holds the following word during stalls.
                            remaining <= extra;
                            if (op == onyx_pkg::IN)
                                isr <= shift_left ? {isr[30:0], gpio_in[pin_id]}
                                                  : {gpio_in[pin_id], isr[31:1]};
                            else begin
                                pins[pin_id] <= shift_left ? osr[31] : osr[0];
                                osr <= shift_left ? osr << 1 : osr >> 1;
                            end
                            // Only change the latch. Firmware controls direction.
                            case (side)
                                onyx_pkg::LOW: pins[side_pin] <= 0;
                                onyx_pkg::HIGH: pins[side_pin] <= 1;
                                onyx_pkg::TOGGLE: pins[side_pin] <= ~pins[side_pin];
                                default: ;
                            endcase
                        end
                        onyx_pkg::PIN: begin
                            remaining <= extra;
                            case (pin_mode)
                                0, 1: begin
                                    pins[pin_id] <= pin_mode[0];
                                    oe[pin_id] <= 1;
                                end
                                2: pins[pin_id] <= ~pins[pin_id];
                                3: oe[pin_id] <= 0;
                                4, 5: pins[pin_id] <= pin_mode[0];
                                6: oe[pin_id] <= 1;
                                default: ;
                            endcase
                        end
                        onyx_pkg::JMP: begin
                            pc <= imm;
                            valid <= 0;
                        end
                        onyx_pkg::HALT: halted <= 1;
                        default: begin
                            fault <= 1;
                            halted <= 1;
                            oe <= 0;
                        end
                    endcase
                end
            end
        end
    end
endmodule
