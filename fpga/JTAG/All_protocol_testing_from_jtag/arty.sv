module arty(input wire CLK100MHZ,ck_rst,tck,tms,tdi,output wire tdo,output wire [3:0] led,r,g,b,inout wire [3:0] ja);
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
  // Only synchronous registers drive the core reset and BRAM control cone.
  // Keep the asynchronous release chain above to retain a short lock loss.
  (* ASYNC_REG="TRUE", SHREG_EXTRACT="NO" *) reg [1:0] core_ready=0;
  always @(posedge clk) core_ready <= {core_ready[0],ready[3]};
  wire rst_n=core_ready[1];
  wire pads_ready=ready[3] && rst_n;
  reg [25:0] count;
  always @(posedge clk) if(!rst_n) count<=0; else count<=count+1'b1;
  wire [7:0] pins,oe;
  wire q,en;
  wire [7:0] sense;
  onyx_top tap(.clk(clk),.rst_n(rst_n),.tck(tck),.tms(tms),.tdi(tdi),
    .tdo(q),.tdo_oe(en),.gpio_in(sense),.gpio_out(pins),.gpio_oe(oe));
  assign tdo=pads_ready & en & q;
  assign led={oe[0],pins[0],count[24],pads_ready};
  assign ja[0]=!pads_ready ? 1'bz : oe[0]?pins[0]:1'bz;
  assign ja[1]=!pads_ready ? 1'bz : oe[1]?pins[1]:1'bz;
  assign ja[2]=!pads_ready ? 1'bz : oe[4]?1'b0:oe[2]?pins[2]:1'bz;
  assign ja[3]=!pads_ready ? 1'bz : oe[3]?pins[3]:1'bz;
  // P4 is the target clock request. Toggle once per extended target hold.
  reg [10:0] held;
  reg marker;
  always @(posedge clk) begin
    if(!rst_n) begin held<=0; marker<=0; end
    else if(oe[4] && !oe[2]) begin
      if(!(&held)) held<=held+1'b1;
      if(held==899) marker<=~marker;
    end else held<=0;
  end
  assign sense={marker,3'b000,ja};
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
