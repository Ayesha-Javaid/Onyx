package onyx_pkg;
  localparam logic [3:0] DELAY=0, SET=1, IN=3, OUT=4,
                         JMP=5, PIN=8, HALT=15;
  localparam logic [1:0] KEEP=0, LOW=1, HIGH=2, TOGGLE=3;
  localparam logic [3:0] MOV=2, WAIT_OP=6, LOOP=7, PUSH=9, PULL=10,
                         EVENT_OP=11, TIME_OP=12, ALU=13, MEASURE=14, CTRL=15;
endpackage
