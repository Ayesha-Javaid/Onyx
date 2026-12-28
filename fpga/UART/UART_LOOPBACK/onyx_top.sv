module onyx_top(
    input wire clk, rst_n, tck, tms, tdi,
    output logic tdo, tdo_oe,
    input wire [7:0] gpio_in,
    output wire [7:0] gpio_out, gpio_oe
);
    (* async_reg="true" *) logic [2:0] meta, sync;
    logic prev;
    wire rise = sync[2] && !prev;
    wire fall = !sync[2] && prev;
    always @(posedge clk) begin
        if (!rst_n) begin
            meta <= 3'b010; sync <= 3'b010; prev <= 0;
        end else begin
            meta <= {tck,tms,tdi};
            sync <= meta;
            prev <= sync[2];
        end
    end

    localparam [3:0] RESET=0, IDLE=1, SD=2, CD=3, SHD=4, ED=5,
        PD=6, E2D=7, UD=8, SI=9, CI=10, SHI=11, EI=12,
        PI=13, E2I=14, UI=15;
    logic [3:0] state, ir, ish;
    logic [43:0] dr;
    logic [33:0] reply;
    wire valid, err;
    wire [31:0] data;
    wire req = rst_n && fall && state==UD && ir==2 && dr[43];
    onyx_dual core(.clk(clk),.rst_n(rst_n),.req(req),.we(dr[42]),
        .addr(dr[41:32]),.wdata(dr[31:0]),.rsp_valid(valid),
        .rsp_error(err),.rdata(data),.gpio_in(gpio_in),
        .gpio_out(gpio_out),.gpio_oe(gpio_oe));

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= RESET; ir <= 15; ish <= 0; dr <= 0;
            reply <= 0; tdo <= 0; tdo_oe <= 0;
        end else begin
            if (req) reply <= 0;
            if (valid) reply <= {1'b1,err,data};
            if (rise) begin
                case (state)
                    RESET: state <= sync[1] ? RESET : IDLE;
                    IDLE:  state <= sync[1] ? SD : IDLE;
                    SD:    state <= sync[1] ? SI : CD;
                    CD,SHD:state <= sync[1] ? ED : SHD;
                    ED:    state <= sync[1] ? UD : PD;
                    E2D:   state <= sync[1] ? UD : SHD;
                    PD:    state <= sync[1] ? E2D : PD;
                    UD,UI: state <= sync[1] ? SD : IDLE;
                    SI:    state <= sync[1] ? RESET : CI;
                    CI,SHI:state <= sync[1] ? EI : SHI;
                    EI:    state <= sync[1] ? UI : PI;
                    PI:    state <= sync[1] ? E2I : PI;
                    E2I:   state <= sync[1] ? UI : SHI;
                endcase
                if (state==CI) ish <= 4'b0001;
                if (state==SHI) ish <= {sync[0],ish[3:1]};
                if (state==CD) dr <= ir==2 ? {10'b0,reply} : 44'b0;
                if (state==SHD) begin
                    if (ir==2) dr <= {sync[0],dr[43:1]};
                    else dr[0] <= sync[0];
                end
            end
            if (fall) begin
                if (state==RESET) ir <= 15;
                if (state==UI) ir <= ish;
                tdo_oe <= state==SHI || state==SHD;
                tdo <= state==SHI ? ish[0] : dr[0];
            end
        end
    end
endmodule
