-- Testbench created online at:
--   https://www.doulos.com/knowhow/perl/vhdl-testbench-creation-using-perl/
-- Copyright Doulos Ltd

LIBRARY IEEE;
USE IEEE.Std_logic_1164.ALL;
USE IEEE.Numeric_Std.ALL;
USE WORK.TYPES.ALL

ENTITY INPUT_NEURON_tb IS
  GENERIC (
    N : INTEGER := 2;
    BIT_WIDTH : INTEGER := 10
  );
END;

ARCHITECTURE bench OF INPUT_NEURON_tb IS

  COMPONENT NEURON
    GENERIC (
      N : INTEGER; --NUMBER OF INPUTS
      BIT_WIDTH : INTEGER;
      WEIGHT : WEIGHTS(N - 1 DOWNTO 0);
      BIAS : INTEGER
    );
    PORT (
      CLK, RST, CE : IN STD_LOGIC;
      X : IN INPUT_ARRAY(N - 1 DOWNTO 0)(BIT_WIDTH - 1 DOWNTO 0);
      Y : OUT STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0) --UINT8 ACTIVATION FUNCTIONS
    );
  END COMPONENT;

  SIGNAL CLK, RST, CE : STD_LOGIC;
  -- SIGNAL X : STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
  SIGNAL X : INPUT_ARRAY(N - 1 DOWNTO 0)(BIT_WIDTH - 1 DOWNTO 0);
  SIGNAL Y : STD_LOGIC_VECTOR ((BIT_WIDTH * 2 - 1) DOWNTO 0);

  CONSTANT clock_period : TIME := 10 ns;
  SIGNAL stop_the_clock : BOOLEAN;

  CONSTANT weight : weights := ("1","2");
  CONSTANT Bias : INTEGER := 10;
BEGIN

  -- Insert values for generic parameters !!
  uut : INPUT_NEURON GENERIC MAP(
    N => 2,
    BIT_WIDTH => 8,
    WEIGHT => weight,
    BIAS => bias)
  PORT MAP(
    CLK => CLK,
    RST => RST,
    CE => CE,
    X => X,
    Y => Y);

  stimulus : PROCESS
  BEGIN

    -- Put initialisation code here
    -- Put test bench stimulus code here

    WAIT FOR 4ns;
    -- Put test bench stimulus code here
    x(0) <= b"0100000000";
    x(1) <= b"1111000000";
    WAIT FOR clock_period;
    -- x <= b"1111000000";
    -- WAIT FOR clock_period;
    -- x <= b"0100001100";
    -- WAIT FOR clock_period;
    -- x <= b"1100101001";
    stop_the_clock <= true;
    WAIT;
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