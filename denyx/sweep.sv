module sweep;
    reg [15:0] instr;
    wire illegal;
    integer i;
    onyx_decoder dut(.instr(instr), .illegal(illegal));
    initial begin
        for (i=0; i<65536; i=i+1) begin
            instr=i;
            #1;
            $display("%04h %b",instr,illegal);
        end
    end
endmodule
