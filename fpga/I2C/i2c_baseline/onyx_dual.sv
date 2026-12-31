// Synchronous host port. Sample rsp_valid, rsp_error and rdata in the
// cycle following each request. A rejected transaction has no host effects.
module onyx_dual(
    output wire [31:0] tx_shift,rx_shift,
    input wire clk, rst_n,
    input wire req, we,
    input wire [9:0] addr,
    input wire [31:0] wdata,
    output logic rsp_valid, rsp_error,
    output wire [31:0] rdata,
    input wire [7:0] gpio_in,
    output wire [7:0] gpio_out, gpio_oe
);
    logic [1:0] run;
    logic [7:0] owner, od, denied;
    logic [2:0] side0, side1;
    (* async_reg = "true" *) logic [7:0] meta, synced;
    always @(posedge clk) begin
        if (!rst_n) begin meta<=0; synced<=0; end
        else begin meta<=gpio_in; synced<=meta; end
    end

    wire [7:0] pins0,pins1,oe0,oe1,pc0,pc1,flags0,flags1;
    wire [7:0] set0,set1,clear0,clear1,events;
    wire [1:0] halted,fault,tx_ok,rx_ok;
    wire [31:0] rx0,rx1;
    wire [15:0] instr0,instr1;
    wire fetch0,fetch1;
    wire [7:0] drive0 = oe0 & {8{run[0]}};
    wire [7:0] drive1 = oe1 & {8{run[1]}};
    wire [7:0] attempted = (drive0 & owner) | (drive1 & ~owner);
    wire [7:0] selected = (pins0 & ~owner) | (pins1 & owner);
    wire [7:0] enables = (drive0 & ~owner) | (drive1 & owner);
    assign gpio_out = selected & ~od;
    assign gpio_oe = enables & ~(selected & od) & {8{rst_n}};

    // RAM windows at 000..0ff and 100..1ff. Control space starts at 200.
    wire accept = req && rst_n;
    wire access0 = accept && addr[9:8]==0 && !run[0];
    wire access1 = accept && addr[9:8]==1 && !run[1];
    wire tx0 = accept && we && addr==10'h210 && run[0] && tx_ok[0];
    wire tx1 = accept && we && addr==10'h220 && run[1] && tx_ok[1];
    wire pop0 = accept && !we && addr==10'h211 && run[0] && rx_ok[0];
    wire pop1 = accept && !we && addr==10'h221 && run[1] && rx_ok[1];
    wire [7:0] host_clear = (accept && we && addr==10'h203) ? wdata[7:0] : 0;
    onyx_events shared_events(clk,rst_n,set0,set1,clear0|host_clear,clear1,events);

    logic [31:0] result;
    logic rd0,rd1;
    assign rdata = rd0 ? {16'b0,instr0} : rd1 ? {16'b0,instr1} : result;
    always @(posedge clk) begin
        if (!rst_n) begin
            rsp_valid<=0; rsp_error<=0; rd0<=0; rd1<=0; result<=0;
            run<=0; owner<=8'hf0; od<=0; side0<=2; side1<=6; denied<=0;
        end else begin
            rsp_valid<=req; rsp_error<=0; result<=0;
            rd0<=access0 && !we; rd1<=access1 && !we;
            denied<=denied | attempted;
            if (req) begin
                if (!addr[9]) rsp_error<=!(access0 || access1);
                else case (addr)
                    10'h200: if (we) run<=wdata[1:0]; else result<={30'b0,run};
                    10'h201: if (!we) result<={16'b0,od,owner};
                             else if (|run) rsp_error<=1;
                             else begin owner<=wdata[7:0]; od<=wdata[15:8]; end
                    10'h202: if (!we) result<={26'b0,side1,side0};
                             else if (|run) rsp_error<=1;
                             else begin side0<=wdata[2:0]; side1<=wdata[5:3]; end
                    10'h203: if (!we) result<={24'b0,events};
                    10'h204: if (we) denied<=(denied & ~wdata[7:0]) | attempted;
                             else result<={24'b0,denied};
                    10'h205: if (we) rsp_error<=1;
                             else result<={8'b0,gpio_oe,gpio_out,synced};
                    10'h210: rsp_error<=!tx0;
                    10'h220: rsp_error<=!tx1;
                    10'h211: if (pop0) result<=rx0; else rsp_error<=1;
                    10'h221: if (pop1) result<=rx1; else rsp_error<=1;
                    10'h212: if (we) rsp_error<=1;
                        else result<={12'b0,rx_ok[0],tx_ok[0],fault[0],halted[0],flags0,pc0};
                    10'h222: if (we) rsp_error<=1;
                        else result<={12'b0,rx_ok[1],tx_ok[1],fault[1],halted[1],flags1,pc1};
                    default: rsp_error<=1;
                endcase
            end
        end
    end

    // Engine 0 and its independent single-port SRAM.
    wire men0 = access0 || fetch0;
    wire [7:0] a0 = run[0] ? pc0 : addr[7:0];
    wire wen0 = access0 && we;
    onyx_engine engine0 (
        .clk(clk), .rst_n(rst_n && run[0]), .instr(instr0),
        .pc(pc0), .fetch(fetch0), .gpio_in(synced), .side_pin(side0),
        .pins(pins0), .oe(oe0), .tx_data(wdata), .tx_valid(tx0),
        .tx_ready(tx_ok[0]), .rx_data(rx0), .rx_ready(pop0),
        .rx_valid(rx_ok[0]), .events(events), .event_set(set0),
        .event_clear(clear0), .flags(flags0), .halted(halted[0]),
        .fault(fault[0]), .x(), .y(), .isr(rx_shift), .osr(tx_shift), .limit()
    );
`ifdef ONYX_GENERIC
    reg [15:0] mem0[0:255];
    reg [15:0] q0;
    always @(posedge clk) if (men0) begin
        if (wen0) mem0[a0]<=wdata[15:0];
        else q0<=mem0[a0];
    end
    assign instr0=q0;
`else
    RM_IHPSG13_1P_256x16_c2_bm_bist u_imem0 (
        .A_CLK(clk), .A_MEN(men0), .A_REN(men0 && !wen0), .A_WEN(wen0),
        .A_ADDR(a0), .A_DIN(wdata[15:0]), .A_DOUT(instr0),
        .A_BM(16'hffff), .A_DLY(1'b1),
        .A_BIST_CLK(1'b0), .A_BIST_EN(1'b0), .A_BIST_MEN(1'b0),
        .A_BIST_REN(1'b0), .A_BIST_WEN(1'b0), .A_BIST_ADDR(8'b0),
        .A_BIST_DIN(16'b0), .A_BIST_BM(16'b0)
    );
`endif

    // Engine 1 and its independent single-port SRAM.
    wire men1 = access1 || fetch1;
    wire [7:0] a1 = run[1] ? pc1 : addr[7:0];
    wire wen1 = access1 && we;
    onyx_engine engine1 (
        .clk(clk), .rst_n(rst_n && run[1]), .instr(instr1),
        .pc(pc1), .fetch(fetch1), .gpio_in(synced), .side_pin(side1),
        .pins(pins1), .oe(oe1), .tx_data(wdata), .tx_valid(tx1),
        .tx_ready(tx_ok[1]), .rx_data(rx1), .rx_ready(pop1),
        .rx_valid(rx_ok[1]), .events(events), .event_set(set1),
        .event_clear(clear1), .flags(flags1), .halted(halted[1]),
        .fault(fault[1]), .x(), .y(), .isr(), .osr(), .limit()
    );
`ifdef ONYX_GENERIC
    reg [15:0] mem1[0:255];
    reg [15:0] q1;
    always @(posedge clk) if (men1) begin
        if (wen1) mem1[a1]<=wdata[15:0];
        else q1<=mem1[a1];
    end
    assign instr1=q1;
`else
    RM_IHPSG13_1P_256x16_c2_bm_bist u_imem1 (
        .A_CLK(clk), .A_MEN(men1), .A_REN(men1 && !wen1), .A_WEN(wen1),
        .A_ADDR(a1), .A_DIN(wdata[15:0]), .A_DOUT(instr1),
        .A_BM(16'hffff), .A_DLY(1'b1),
        .A_BIST_CLK(1'b0), .A_BIST_EN(1'b0), .A_BIST_MEN(1'b0),
        .A_BIST_REN(1'b0), .A_BIST_WEN(1'b0), .A_BIST_ADDR(8'b0),
        .A_BIST_DIN(16'b0), .A_BIST_BM(16'b0)
    );
`endif
`ifdef WITH_ILA
    onyx_ila scope(.clk(clk),.probe0(synced[0]),.probe1(synced[1]),.probe2(synced[2]),.probe3(gpio_oe[0]),.probe4(pc0),.probe5(pc1),.probe6(gpio_oe[1]),.probe7(gpio_oe[2]),.probe8(gpio_oe[3]),.probe9(tx0),.probe10(rx0[8:0]),.probe11(rx1[8:0]),.probe12(pop0),.probe13(pop1),.probe14(tx1),.probe15(wdata[31:24]));
`endif
endmodule
