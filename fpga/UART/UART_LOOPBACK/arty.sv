module arty(input wire CLK100MHZ, ck_rst, input wire [2:0] ja_in,
            output wire ja_out, inout wire [7:0] jb, output wire [3:0] led);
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
  wire [7:0] gpio_in=jb; wire [7:0] gpio_out,gpio_oe;
  for(genvar i=0;i<8;i=i+1)
    assign jb[i]=(rst_n && gpio_oe[i])?gpio_out[i]:1'bz;
  wire tck,tms,tdi,tdo,tdo_oe;
  onyx_top chip(.*);
`ifdef EXTERNAL
  assign {tdi,tms,tck}=ja_in;
  assign ja_out=(rst_n && tdo_oe)?tdo:1'bz;
  assign led={tdo_oe,gpio_oe[0],count[24],rst_n};
`else
  assign ja_out=1'b0;
  reg [11:0] idx;
  reg [3:0] vector;
  reg pass,fail;
  `include "demo_rom.svh"
  assign tck=count[5]; // 937.5 kHz
  assign {tms,tdi}=vector[3:2];
  always @(posedge clk) begin
    if(!rst_n) begin idx<=0; pass<=0; fail<=0; end
    else begin
      if(count[5:0]==31 && vector[1] && (!tdo_oe || tdo!=vector[0])) fail<=1;
      if(count[5:0]==63) begin
        if(idx==LAST) begin idx<=AGAIN; pass<=1; end
        else idx<=idx+1'b1;
      end
    end
  end
  assign led={fail,pass && !fail,count[24],rst_n};
`endif
endmodule
