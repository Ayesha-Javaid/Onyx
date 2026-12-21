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
          (i >= 'h3000 && i < 'h5100) ||
          (i >= 'h8000 && i < 'h9000 && i%512 < 448) ||
          i == 'hf000)) $fatal(1,"Illegal flag %h",instr);
      if (!illegal) count = count + 1;
      if (op !== instr[15:12]) $fatal(1,"Opcode %h",instr);
      if (op==3 || op==4)
        if ({pin_id,shift_left,side,extra} !==
            {instr[11:6],6'b0,instr[5:0]}) $fatal(1,"Shift %h",instr);
    end
    $display("PASS: %0d legal words",count);
  end
endmodule
