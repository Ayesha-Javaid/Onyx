-- Testbench created online at:
--   https://www.doulos.com/knowhow/perl/vhdl-testbench-creation-using-perl/
-- Copyright Doulos Ltd

LIBRARY IEEE;
USE IEEE.Std_logic_1164.ALL;
USE IEEE.Numeric_Std.ALL;
USE STD.textio.ALL;
USE ieee.std_logic_textio.ALL;

ENTITY top_tb IS
  GENERIC (
    BIT_WIDTH : INTEGER := 10
  );
END;

ARCHITECTURE bench OF top_tb IS
  COMPONENT SPIKE_SORTER IS
    GENERIC (
      N : INTEGER := 40; --CLASSIFIER WINDOWSIZE
      NR_NEURONS : INTEGER := 4; -- NUMBER OF NEURONS IN THE HIDDENLAYER
      BIT_WIDTH : INTEGER := 10 --10 BIT INPUT VALUES ==> CLASSIFIER REQUIRES 8BIT INPUTS
    );
    PORT (
      CLK, RST, CE, CALCULATE_THRESHOLD : IN STD_LOGIC;
      X : IN STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0);
      Y, FLAG : OUT STD_LOGIC --FLAGS INDICATING DETECTION AND CLASSIFICATION
    );
  END COMPONENT;

  FILE file_INPUT : text;
  FILE file_OUTPUT : text;

  SIGNAL CLK, RST, CE, THRES_E : STD_LOGIC;
  SIGNAL X : STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0) := (OTHERS => '0');
  SIGNAL Y : STD_LOGIC;
  SIGNAL SIGFLAG : STD_LOGIC;

  CONSTANT clock_period : TIME := 10 ns;
  SIGNAL stop_the_clock : BOOLEAN;

BEGIN

  -- Insert values for generic parameters !!
  uut : SPIKE_SORTER
  GENERIC MAP(
    N => 40, --CLASSIFIER WINDOWSIZE
    NR_NEURONS => 4, -- NUMBER OF NEURONS IN THE HIDDENLAYER
    BIT_WIDTH => 10 --10 BIT INPUT VALUES ==> CLASSIFIER REQUIRES 8BIT INPUTS
  )
  PORT MAP(
    CLK => CLK,
    RST => RST,
    CE => CE,
    CALCULATE_THRESHOLD => THRES_E,
    X => X,
    Y => Y,
    FLAG => SIGFLAG
  );

  stimulus : PROCESS
    VARIABLE v_ILINE : line;
    VARIABLE v_OLINE : line;
    VARIABLE v_INPUT : STD_LOGIC_VECTOR((BIT_WIDTH - 1) DOWNTO 0);
    VARIABLE init : BOOLEAN := True;
  BEGIN

    -- Put initialisation code here
    file_open(file_INPUT, "input_vectors.txt", read_mode);
    file_open(file_OUTPUT, "output_results.txt", write_mode);

    IF init THEN
      RST <= '1';
      WAIT FOR 10.5 * clock_period;
      RST <= '0';
      --WAIT FOR 3 * clock_period;
      init := False;
    END IF;

    WHILE NOT endfile(file_INPUT) LOOP
      readline(file_INPUT, v_ILINE);
      read(v_ILINE, v_INPUT);
      X <= v_INPUT;
      WAIT FOR clock_period;
      write(v_OLINE, Y, right, BIT_WIDTH);
      writeline(file_OUTPUT, v_OLINE);
    END LOOP;
    file_close(file_INPUT);
    file_close(file_OUTPUT);

    WAIT FOR 4ns;
  END PROCESS;

  thresh_calc_request : PROCESS
  BEGIN 
  WAIT FOR 400000.5*CLOCK_PERIOD;
  THRES_E <='1';
  WAIT FOR CLOCK_PERIOD;
  THRES_E <='0';
  END PROCESS;

  clocking : PROCESS
  BEGIN
    WHILE NOT stop_the_clock LOOP
      CLK <= '0', '1' AFTER clock_period / 2;
      WAIT FOR clock_period;

    END LOOP;
    WAIT;
  END PROCESS;

END;