module tb_decoder;
  logic [15:0] instr;
  wire [3:0] op, dst;
  wire [7:0] imm;
  wire [2:0] pin_id, pin_mode;
  wire shift_left, illegal;
  wire [1:0] side;
  wire [11:0] extra;
  onyx_decoder dut(.*);

  integer i, count;
  initial begin
    count = 0;
    for (i=0; i<65536; i=i+1) begin
      instr = i[15:0];
      #1;
      if (illegal !== !(i < 'h1900 ||
          ((i/256==25 || i/256==26) && (i%256==1 || i%256==2 || i%256==4 || i%256==8)) ||
          ((i/256==27 || i/256==28) && (i%256==0 || i%256==8 || i%256==16 || i%256==32)) ||
          (i >= 'h2000 && i < 'h2700 && i%256<=128 && i%16==0) ||
          (i >= 'h3000 && i < 'h6000) ||
          ((i/4096==6 || i/4096==14) && i%64==0) ||
          (i/4096==7 && i%2048<256) ||
          (i/4096==8 && i%512<448) ||
          ((i/4096==9 || i/4096==10) && i%2048<512 && i%128==0) ||
          (i/4096==11 && i%128==0) ||
          (i/4096==12 && (i%1024==0 || i%4096/1024==1)) ||
          i/4096==13 || (i>='hf000 && i<='hf004))) $fatal(1,"Illegal flag %h",instr);
      if (!illegal) count = count + 1;
      if (op !== instr[15:12]) $fatal(1,"Opcode %h",instr);
      if (op==3 || op==4)
        if ({pin_id,shift_left,side,extra} !==
            {instr[11:6],6'b0,instr[5:0]}) $fatal(1,"Shift %h",instr);
    end
    $display("PASS: %0d legal words",count);
  end
endmodule
