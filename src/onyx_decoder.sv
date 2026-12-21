module onyx_decoder(
  input  logic [15:0] instr,
  output logic [3:0]  op, dst,
  output logic [7:0]  imm,
  output logic [2:0]  pin_id, pin_mode,
  output logic        shift_left, illegal,
  output logic [1:0]  side,
  output logic [11:0] extra
);
  always @* begin
    op = instr[15:12];
    dst = 0;
    imm = 0;
    pin_id = 0;
    pin_mode = 0;
    shift_left = 0;
    side = onyx_pkg::KEEP;
    extra = 0;
    illegal = 0;
    case (instr[15:12])
      onyx_pkg::DELAY: extra = instr[11:0];
      onyx_pkg::SET: begin
        dst = instr[11:8];
        imm = instr[7:0];
        illegal = dst > 8;
      end
      onyx_pkg::IN, onyx_pkg::OUT: begin
        pin_id = instr[11:9];
        shift_left = instr[8];
        side = instr[7:6];
        extra = {6'b0, instr[5:0]};
      end
      onyx_pkg::JMP: begin
        imm = instr[7:0];
        illegal = instr[11:8] != 0;
      end
      onyx_pkg::PIN: begin
        pin_id = instr[11:9];
        pin_mode = instr[8:6];
        extra = {6'b0, instr[5:0]};
        illegal = pin_mode == 7;
      end
      onyx_pkg::HALT: illegal = instr[11:0] != 0;
      default: illegal = 1;
    endcase
  end
endmodule
