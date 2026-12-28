module arty(input wire CLK100MHZ,ck_rst,usb_rx,output wire usb_tx,output wire [3:0] led,r,g,b);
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
    .gpio_in({6'b0,usb_rx,1'b0}),.gpio_out(pins),.gpio_oe(oe),
    .tx_shift(tx_shift),.rx_shift(rx_shift));
  assign usb_tx=(rst_n && oe[0]) ? pins[0] : 1'b1;
  // Board-only bus master. Load both programs, then forward RX1 to TX0.
  localparam LOAD=0, STATUS=1, POP=2, SEND=3;
  reg [1:0] state;
  reg [4:0] n;
  reg [7:0] payload;
  reg busy,failed;
  reg [22:0] activity;
  assign led={failed,|activity,count[24],rst_n && state!=LOAD};
  always @* begin
    req=rst_n && !busy && !failed;
    we=0; addr=0; wdata=0;
    case(state)
      LOAD: begin
        we=1;
        addr=n<13 ? n : 256+n-13;
        case(n)
          0: wdata='h807b; // idle
          1: wdata='ha800; // blocking pull
          2: wdata='h803b; // start
          11: wdata='h8078; // 57 clocks plus branch, refill and pull
          12: wdata='h5001;
          13: wdata='h6c80; // falling edge P1
          14: wdata='h0058;
          23: wdata='h2280;
          24: wdata='h9800;
          25: wdata='h5000;
          26: begin addr='h201; wdata='hf2; end
          27: begin addr='h200; wdata=3; end
          default: wdata=n<11 ? 'h403b : 'h323b;
        endcase
      end
      STATUS: addr='h222;
      POP: addr='h221;
      SEND: begin addr='h210; we=1; wdata=payload; end
    endcase
  end
  always @(posedge clk) begin
    if(!rst_n) begin
      state<=LOAD; n<=0; busy<=0; payload<=0; failed<=0; activity<=0;
    end else begin
      if(activity!=0) activity<=activity-1'b1;
      if(req) busy<=1;
      if(rsp_valid) begin
        busy<=0;
        if(rsp_error && state!=SEND) failed<=1;
        else case(state)
          LOAD: if(n==27) state<=STATUS; else n<=n+1'b1;
          STATUS: if(rdata[17]) failed<=1; else if(rdata[19]) state<=POP;
          POP: begin payload<=rdata[7:0]; state<=SEND; end
          SEND: if(!rsp_error) begin state<=STATUS; activity<=23'd6000000; end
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
