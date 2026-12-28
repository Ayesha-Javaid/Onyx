module arty(input wire CLK100MHZ,ck_rst,input wire [1:0] sw,inout wire [3:0] jb,output wire [3:0] led,r,g,b);
  wire clk, locked;
`ifdef SIM
  assign clk=CLK100MHZ; // TB supplies 60 MHz
  assign locked=ck_rst;
`else
  wire fb, feedback, raw;
  MMCME2_BASE #(.CLKIN1_PERIOD(10.0),.CLKFBOUT_MULT_F(9.0),
      .DIVCLK_DIVIDE(1),.CLKOUT0_DIVIDE_F(15.0)) mmcm(
      .CLKIN1(CLK100MHZ),.CLKFBIN(feedback),.CLKFBOUT(fb),
      .CLKOUT0(raw),.LOCKED(locked),.PWRDWN(1'b0),.RST(~ck_rst));
  BUFG b0(.I(fb),.O(feedback));
  BUFG b1(.I(raw),.O(clk));
`endif
  (* ASYNC_REG="TRUE" *) reg [3:0] ready=0;
  always @(posedge clk or negedge locked)
    if(!locked) ready<=0; else ready<={ready[2:0],1'b1};
  wire rst_n=ready[3];
  reg [25:0] count;
  always @(posedge clk) if(!rst_n) count<=0; else count<=count+1'b1;
  wire [7:0] pins,oe;
  wire [31:0] rdata,tx_shift,rx_shift;
  wire rsp_valid,rsp_error;
  reg req,we;
  reg [9:0] addr;
  reg [31:0] wdata;
  onyx_dual core(.clk(clk),.rst_n(rst_n),.req(req),.we(we),.addr(addr),
    .wdata(wdata),.rsp_valid(rsp_valid),.rsp_error(rsp_error),.rdata(rdata),
    .gpio_in({4'b0,jb}),.gpio_out(pins),.gpio_oe(oe),
    .tx_shift(tx_shift),.rx_shift(rx_shift));
  // MISO is input-only, even during reset or a firmware error.
  assign jb[1]=1'bz;
  assign jb[0]=oe[0] && rst_n ? pins[0] : 1'b0;
  assign jb[2]=oe[2] && rst_n ? pins[2] : 1'b0;
  assign jb[3]=oe[3] && rst_n ? pins[3] : 1'b1;
  (* ASYNC_REG="TRUE" *) reg [1:0] meta,sel;
  always @(posedge clk) begin meta<=sw; sel<=meta; end
  reg [5:0] delay_code;
  localparam LOAD=0, SEND=1, STATUS=2, POP=3;
  reg [1:0] state;
  reg [4:0] n;
  reg [7:0] seq;
  wire [7:0] expected=seq ^ 8'h96;
  reg busy,failed,passed;
  reg [15:0] timeout_count;
  assign led={failed,passed && !failed,count[24],rst_n && state!=LOAD};
  always @* begin
    req=rst_n && !busy;
    we=0; addr=0; wdata=0;
    case(state)
      LOAD: begin
        we=1; addr=n;
        case(n)
          0: wdata='h1408; // CS idle high
          1: wdata='h150d; // enable P0, P2, P3
          2: wdata='ha800; // blocking PULL
          3: wdata='h8600 | delay_code; // assert CS
          // 4..19: OUT side low, IN side high
          20: wdata='h8400 | delay_code; // SCLK low
          21: wdata='h8640 | delay_code; // release CS
          22: wdata='h2280; // align ISR
          23: wdata='h9800; // PUSH
          24: wdata='h5002; // JMP to PULL
          25: begin addr='h200; wdata=1; end
          default: wdata=(n[0] ? 32'h3280 : 32'h4040) | delay_code;
        endcase
      end
      SEND: begin addr='h210; we=1; wdata=expected; end
      STATUS: addr='h212;
      POP: addr='h211;
    endcase
  end
  always @(posedge clk) begin
    if(!rst_n) begin
      state<=LOAD; n<=0; busy<=0; seq<=0; passed<=0; failed<=0;
      delay_code<=29; timeout_count<=0;
    end else begin
      if(state==LOAD && n==0)
        case(sel)
          0: delay_code<=29;
          1: delay_code<=14;
          2: delay_code<=9;
          3: delay_code<=5;
        endcase
      if(req) busy<=1;
      timeout_count<=timeout_count+1'b1;
      if(&timeout_count) failed<=1;
      if(rsp_valid) begin
        busy<=0;
        if(rsp_error) failed<=1;
        case(state)
          LOAD: if(n==25) state<=SEND; else n<=n+1'b1;
          SEND: state<=STATUS;
          STATUS: if(rdata[19]) state<=POP; else if(|rdata[17:16]) failed<=1;
          POP: begin
            if(rdata[7:0]!=expected) failed<=1;
            if(&seq) passed<=1;
            seq<=seq+1'b1; state<=SEND; timeout_count<=0;
          end
        endcase
      end
    end
  end
  // Six 64-step hue sectors. Keep peak PWM below 25%.
  reg [8:0] hue;
  always @(posedge clk)
    if(!rst_n) hue<=0;
    else if(&count[18:0]) hue<=hue==383 ? 0 : hue+1'b1;
  function automatic [17:0] wheel(input [9:0] phase);
    reg [8:0] h;
    reg [5:0] up,dn;
    begin
      h=phase>=384 ? phase-384 : phase;
      up=h[5:0]; dn=~up;
      case(h[8:6])
        0: wheel={6'd63,up,6'd0};
        1: wheel={dn,6'd63,6'd0};
        2: wheel={6'd0,6'd63,up};
        3: wheel={6'd0,dn,6'd63};
        4: wheel={up,6'd0,6'd63};
        default: wheel={6'd63,6'd0,dn};
      endcase
    end
  endfunction
  for(genvar i=0;i<4;i=i+1) begin: colors
    wire [17:0] c=wheel(hue+96*i);
    assign r[i]=rst_n && count[12:5]<c[17:12];
    assign g[i]=rst_n && count[12:5]<c[11:6];
    assign b[i]=rst_n && count[12:5]<c[5:0];
  end
endmodule
