module arty(input wire CLK100MHZ,ck_rst,tck,tms,tdi,output wire tdo,output wire [3:0] led);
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
  wire q,en;
  onyx_top tap(.clk(clk),.rst_n(rst_n),.tck(tck),.tms(tms),.tdi(tdi),
    .tdo(q),.tdo_oe(en),.gpio_in(8'b0),.gpio_out(pins),.gpio_oe(oe));
  assign tdo=en & q;
  assign led={oe[0],pins[0],count[24],rst_n};
endmodule
