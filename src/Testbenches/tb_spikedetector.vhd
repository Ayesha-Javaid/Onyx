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

  COMPONENT Spike_Detector
    GENERIC (
      BIT_WIDTH : INTEGER := 10
    );
    PORT (
      CLK, RST,CE_THR, CE_NEO : IN STD_LOGIC;
      X : IN STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
      Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
      Detected_flag : OUT STD_LOGIC
    );
  END COMPONENT;

  FILE file_INPUT : text;
  FILE file_OUTPUT : text;

  SIGNAL CLK, RST, CE_NEO, CE_THR, Flag : STD_LOGIC := '0';
  SIGNAL X : STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0) := (OTHERS => '0');
  SIGNAL Y : STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);

  CONSTANT clock_period : TIME := 10 ns;
  SIGNAL stop_the_clock : BOOLEAN;

BEGIN

  -- Insert values for generic parameters !!
  uut : Spike_Detector GENERIC MAP(BIT_WIDTH => 10)
  PORT MAP(
    CLK => CLK,
    RST => RST,
    CE_THR => CE_THR,
    CE_NEO => CE_NEO,
    X => X,
    Y => Y,
    Detected_flag => flag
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
      CE_THR <= '1';
      --WAIT FOR 3 * clock_period;
      init := False;
    END IF;

    if(Flag = '1') then
      CE_NEO <='0';
      else
      CE_NEO <='1'; 
    end if;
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

  clocking : PROCESS
  BEGIN
    WHILE NOT stop_the_clock LOOP
      CLK <= '0', '1' AFTER clock_period / 2;
      WAIT FOR clock_period;

    END LOOP;
    WAIT;
  END PROCESS;

END;