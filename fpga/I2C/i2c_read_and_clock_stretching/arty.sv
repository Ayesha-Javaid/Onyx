module arty(input wire CLK100MHZ,ck_rst,sw0,inout wire [2:0] jb,output wire [3:0] led,r,g,b);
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
    .gpio_in({5'b0,jb}),.gpio_out(pins),.gpio_oe(oe),
    .tx_shift(tx_shift),.rx_shift(rx_shift));
  for(genvar j=0;j<2;j=j+1) assign jb[j]=oe[j] && !pins[j] ? 1'b0 : 1'bz;
  // Combine the two open-drain requests at the single JB3 pad.
  assign jb[2]=(oe[2] || oe[3]) ? 1'b0 : 1'bz;
  (* ASYNC_REG="TRUE" *) reg [1:0] sw_pipe;
  reg stretch_en;
  always @(posedge clk) begin
    sw_pipe<={sw_pipe[0],sw0};
    if(!rst_n) stretch_en<=sw_pipe[1];
  end
  localparam LOAD=0,CONFIG=1,GO=2,SEND=3,CHECK0=4,ACK=5,CHECK1=6,DATA=7,PREP=8;
  reg [3:0] state;
  reg [8:0] n;
  reg [7:0] seq;
  reg busy,failed,passed;
  reg [16:0] timeout_count;
  assign led={failed,passed && !failed,count[24],rst_n && state>=SEND};
  always @* begin
    req=rst_n && !busy && !failed;
    we=0; addr=0; wdata=0;
    case(state)
      LOAD: begin
        we=1; addr=n;
        case(n)
          `include "program.vh"
        endcase
      end
      CONFIG: begin we=1; addr='h201; wdata='h0f0a; end
      GO: begin we=1; addr='h200; wdata=3; end
      PREP: begin we=1; addr='h220; wdata={seq,24'b0}; end
      SEND: begin we=1; addr='h210; wdata=32'ha1000000; end
      CHECK0: addr='h212;
      ACK: addr='h211;
      CHECK1: addr='h222;
      DATA: addr='h221;
    endcase
  end
  always @(posedge clk) begin
    if(!rst_n) begin
      state<=LOAD; n<=0; busy<=0; seq<=0; passed<=0; failed<=0; timeout_count<=0;
    end else begin
      if(req) busy<=1;
      timeout_count<=timeout_count+1'b1;
      if(&timeout_count) failed<=1;
      if(rsp_valid) begin
        busy<=0;
        if(rsp_error) failed<=1;
        case(state)
          LOAD: if(&n) state<=CONFIG; else n<=n+1'b1;
          CONFIG: state<=GO;
          GO: state<=PREP;
          PREP: state<=SEND;
          SEND: state<=CHECK0;
          CHECK0: if(rdata[19]) state<=ACK; else if(|rdata[17:16]) failed<=1;
          ACK: if(rdata[8:0]!={1'b0,seq}) failed<=1; else state<=CHECK1;
          CHECK1: if(rdata[19]) state<=DATA; else if(|rdata[17:16]) failed<=1;
          DATA: begin
            if(rdata[8:0]!={8'ha1,1'b1}) failed<=1;
            if(&seq) passed<=1;
            seq<=seq+1'b1; state<=PREP; timeout_count<=0;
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
