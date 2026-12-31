module bench;
reg clk=0,rst=0;
reg [2:0] pins=2;
wire tdo;
wire [3:0] led;
arty dut(clk,rst,pins[0],pins[1],pins[2],tdo,led);
always #5 clk=~clk;
integer r;
initial begin
 #100 rst=1; #200;
 forever begin
 r=$fscanf(32'h80000000,"%d",pins);
 if(r!=1) $finish;
 #200;
 $display("%b",tdo);
 $fflush();
 end
end
endmodule
