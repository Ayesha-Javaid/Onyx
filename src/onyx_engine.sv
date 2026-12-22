module onyx_engine(
    input  logic clk, rst_n,
    input  logic [15:0] instr,
    input  logic [7:0] gpio_in,  // already synchronized
    input  logic [2:0] side_pin, // keep stable during execution
    output logic [15:0] x, y, limit,
    output logic [31:0] isr, osr,
    output logic [7:0] pc, pins, oe,
    input wire [31:0] tx_data,
    input wire tx_valid, rx_ready,
    output wire tx_ready, rx_valid,
    output wire [31:0] rx_data,
    input wire [7:0] events,
    output wire [7:0] event_set, event_clear,
    output wire [7:0] flags,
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


    logic z, carry, timeout_flag, late, io_fail, measuring;
    logic [7:0] prev;
    logic [15:0] timer, age, width_count;
    logic [31:0] source;
    logic condition, wait_hit, stall;
    wire [3:0] sub = instr[11:8];
    wire [2:0] sel = instr[9:7];
    wire [1:0] mode = instr[11:10];
    wire [15:0] counter = instr[11] ? y : x;
    wire [15:0] operand = instr[8] ? y : x;
    wire [15:0] literal = {8'b0,imm};
    wire [15:0] deadline = mode==1 ? {6'b0,instr[9:0]} : limit;
    // elapsed on this edge, with MARK itself defined as edge zero.
    wire [15:0] elapsed = (&timer) ? timer : timer + 1'b1;
    wire expired = instr[6] && age >= limit;
    wire sample_bit = gpio_in[instr[11:9]];
    wire start_edge = sample_bit == instr[8] && prev[instr[11:9]] != sample_bit;
    wire finished = measuring && sample_bit != instr[8];
    wire active = rst_n && !halted && valid && remaining==0 && !illegal && !conflict;

    wire tx_empty,tx_full,rx_empty,rx_full;
    wire [31:0] tx_head;
    wire [31:0] payload = instr[8:7]==0 ? isr :
                          instr[8:7]==1 ? {16'b0,x} :
                          instr[8:7]==2 ? {16'b0,y} : osr;
    assign tx_ready = rst_n && !tx_full;
    assign rx_valid = rst_n && !rx_empty;
    onyx_fifo txq(clk,rst_n,tx_data,tx_valid,active && op==onyx_pkg::PULL,
                  tx_head,tx_full,tx_empty);
    onyx_fifo rxq(clk,rst_n,payload,active && op==onyx_pkg::PUSH,rx_ready,
                  rx_data,rx_full,rx_empty);
    assign flags = {fault,io_fail,rx_full,tx_empty,late,timeout_flag,carry,z};
    wire [7:0] mask = 8'b1 << sel;
    wire event_op = active && op==onyx_pkg::EVENT_OP;
    assign event_set = event_op && mode==0 ? mask : 0;
    assign event_clear = event_op && (mode==1 || (mode==3 && events[sel])) ? mask : 0;

    always @* begin
        case (instr[7:4])
            0: source = {16'b0,x};
            1: source = {16'b0,y};
            2: source = isr;
            3: source = osr;
            4: source = {24'b0,pins};
            5: source = {24'b0,oe};
            6: source = {16'b0,limit};
            7: source = {24'b0,gpio_in};
            default: source = {24'b0,isr[31:24]};
        endcase
        case (sub)
            0: condition=1;
            1: condition=x==0;
            2: condition=x!=0;
            3: condition=y==0;
            4: condition=y!=0;
            5: condition=x==y;
            6: condition=x!=y;
            7: condition=z;
            8: condition=!z;
            9: condition=carry;
            10: condition=!carry;
            11: condition=timeout_flag;
            12: condition=late;
            13: condition=tx_empty;
            14: condition=rx_full;
            15: condition=io_fail;
        endcase
        case (mode)
            0: wait_hit=!gpio_in[sel];
            1: wait_hit=gpio_in[sel];
            2: wait_hit=gpio_in[sel] && !prev[sel];
            3: wait_hit=!gpio_in[sel] && prev[sel];
        endcase
        case (op)
            onyx_pkg::WAIT_OP: stall=!wait_hit && !expired;
            onyx_pkg::MEASURE: stall=!finished && !expired && !(&width_count);
            onyx_pkg::PUSH: stall=instr[11] && rx_full;
            onyx_pkg::PULL: stall=instr[11] && tx_empty;
            onyx_pkg::EVENT_OP: stall=instr[11] && !events[sel];
            onyx_pkg::TIME_OP: stall=(mode==1 || mode==2) && elapsed<deadline;
            default: stall=0;
        endcase
    end
    // Hold the current SRAM output until a blocking operation can retire.
    wire blocked = active && stall;
    assign fetch = rst_n && !halted && remaining==0 && !blocked;

    logic [15:0] result;
    always @* begin
        case (instr[11:9])
            0: result=operand+literal;
            1: result=operand-literal;
            2: result=operand & literal;
            3: result=operand | literal;
            4: result=operand ^ literal;
            5: result=operand;
            6: result=operand << imm[3:0];
            7: result=operand >> imm[3:0];
        endcase
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            z<=0; carry<=0; timeout_flag<=0; late<=0; io_fail<=0;
            prev<=gpio_in; timer<=0; age<=0; measuring<=0; width_count<=0;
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
            timer <= elapsed;
            prev <= gpio_in;
            if (!blocked) begin
                age <= 0;
                measuring <= 0;
                width_count <= 0;
            end
            if (remaining != 0)
                remaining <= remaining - 1'b1;
            else if (blocked) begin
                if (!(&age)) age <= age + 1'b1;
                if (op == onyx_pkg::MEASURE && (measuring || start_edge)) begin
                    measuring <= 1;
                    width_count <= width_count + 1'b1;
                end
            end else begin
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
                        onyx_pkg::JMP: if (condition) begin
                            pc <= imm;
                            valid <= 0;
                        end
                        onyx_pkg::LOOP: begin
                            if (instr[11]) y <= counter==0 ? 0 : counter-1'b1;
                            else x <= counter==0 ? 0 : counter-1'b1;
                            if (counter>1) begin
                                pc <= imm;
                                valid <= 0;
                            end
                        end
                        onyx_pkg::MOV: case (sub)
                            0: x<=source[15:0];
                            1: y<=source[15:0];
                            2: isr<=source;
                            3: osr<=source;
                            4: pins<=source[7:0];
                            5: oe<=source[7:0];
                            6: limit<=source[15:0];
                            default: ;
                        endcase
                        onyx_pkg::ALU: begin
                            if (instr[11:9]==5) begin
                                z <= operand==literal;
                                carry <= operand>=literal;
                            end else if (instr[8]) y <= result;
                            else x <= result;
                        end
                        onyx_pkg::WAIT_OP: timeout_flag <= !wait_hit;
                        onyx_pkg::MEASURE: begin
                            timeout_flag <= !finished;
                            if (finished) begin
                                if (instr[7]) y <= width_count;
                                else x <= width_count;
                            end
                        end
                        onyx_pkg::PUSH: io_fail <= rx_full;
                        onyx_pkg::PULL: begin
                            io_fail <= tx_empty;
                            if (!tx_empty) case (instr[8:7])
                                0: osr<=tx_head;
                                1: x<=tx_head[15:0];
                                2: y<=tx_head[15:0];
                                3: isr<=tx_head;
                            endcase
                        end
                        onyx_pkg::EVENT_OP: ; // fabric samples combinational strobes
                        onyx_pkg::TIME_OP: case (mode)
                            0: begin timer<=0; late<=0; end
                            1,2: late <= elapsed > deadline;
                            3: x <= elapsed;
                        endcase
                        onyx_pkg::CTRL: case (instr[3:0])
                            0: halted<=1;
                            1: isr<=0;
                            2: osr<=0;
                            3: begin z<=0; carry<=0; late<=0; timeout_flag<=0; io_fail<=0; end
                            4: begin z<=x==y; carry<=x>=y; end
                            default: ;
                        endcase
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
