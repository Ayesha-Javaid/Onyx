module compare;
 reg clk=0,rst_n=0;
 reg [15:0] rom[0:255],instr;
 wire fetch;
 integer i;
 onyx_engine dut(.clk(clk),.rst_n(rst_n),.instr(instr),.gpio_in(8'h05),
    .side_pin(3'd2),.tx_data(32'h0),.tx_valid(1'b0),.rx_ready(1'b0),
    .events(8'h00),.fetch(fetch));
 always @(posedge clk) if(fetch) instr<=rom[dut.pc];
 initial begin
   $readmemh("program.hex",rom);
   #5 clk=1; #5 clk=0; rst_n=1;
   for(i=0;i<128;i=i+1) begin
     #5 clk=1; #4;
     $display("%d %d %d %d %d %d %d %d %d %d %d %d",dut.pc,dut.x,dut.y,dut.isr,dut.osr,dut.pins,dut.oe,dut.flags,dut.remaining,dut.valid,dut.halted,dut.limit);
     #1 clk=0;
   end
 end
endmodule
