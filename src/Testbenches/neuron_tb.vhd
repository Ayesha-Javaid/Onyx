-- Testbench created online at:
--   https://www.doulos.com/knowhow/perl/vhdl-testbench-creation-using-perl/
-- Copyright Doulos Ltd

LIBRARY IEEE;
LIBRARY WORK;
USE IEEE.Std_logic_1164.ALL;
USE IEEE.Numeric_Std.ALL;
USE WORK.TYPES.ALL;

ENTITY NEURON_tb IS
  GENERIC (
    N : INTEGER := 2;
    BIT_WIDTH : INTEGER := 4
  );
END;

ARCHITECTURE bench OF NEURON_tb IS

  COMPONENT OUTPUT_NEURON
    GENERIC (
      N : INTEGER; --NUMBER OF INPUTS
      BIT_WIDTH : INTEGER
    );
    PORT (
      CLK, RST, CE : IN STD_LOGIC;
      -- X : IN INPUT_ARRAY(N - 1 DOWNTO 0)(BIT_WIDTH - 1 DOWNTO 0);
      -- X0,X1,X2,X3,X4,X5,X6,X7 : IN STD_LOGIC_VECTOR (7 DOWNTO 0); --werkt niet
      X : IN STD_LOGIC_VECTOR (7 DOWNTO 0); 
      Y : OUT STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0) --UINT8 ACTIVATION FUNCTIONS
    );
  END COMPONENT;

  SIGNAL CLK, RST, CE : STD_LOGIC;
  -- SIGNAL X : STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
  -- SIGNAL X : INPUT_ARRAY(N - 1 DOWNTO 0)(BIT_WIDTH - 1 DOWNTO 0);
  -- SIGNAL X0,X1,X2,X3,X4,X5,X6,X7 : STD_LOGIC_VECTOR (7 DOWNTO 0); --werkt niet
  SIGNAL X0 : STD_LOGIC_VECTOR (7 DOWNTO 0); --werkt niet
  SIGNAL Y : STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);

  CONSTANT clock_period : TIME := 10 ns;
  SIGNAL stop_the_clock : BOOLEAN;
  -- CONSTANT weight : weights := (-55,-127,-68,72,98,-72,67,41);
  -- CONSTANT Bias : INTEGER := 6681;
BEGIN

  -- Insert values for generic parameters !!
  uut : OUTPUT_NEURON GENERIC MAP(
    N => N,
    BIT_WIDTH => BIT_WIDTH
    )
  PORT MAP(
    CLK => CLK,
    RST => RST,
    CE => CE,
    X => X0,
    -- X1 => X1,
    -- X2 => X2,
    -- X3 => X3,
    -- X4 => X4,
    -- X5 => X5,
    -- X6 => X6,
    -- X7 => X7,
    Y => Y);

  stimulus : PROCESS
  BEGIN
--test
    -- Put initialisation code here
    -- Put test bench stimulus code here

    WAIT FOR 4 ns;
    -- Put test bench stimulus code here
    X0 <= b"01010101";
    -- X1 <= b"01000000";
    -- X2 <= b"11110000";
    -- X3 <= b"11110000";
    -- X4 <= b"11110000";
    -- X5 <= b"11110000";
    -- X6 <= b"11110000";
    -- X7 <= b"11110000";
    WAIT FOR clock_period;
    X0 <= b"01110101";
    -- X1 <= b"00001100";
    -- X2 <= b"11111100";
    -- X3 <= b"01110010";
    -- X4 <= b"11111100";
    -- X5 <= b"00000001";
    -- X6 <= b"11111100";
    WAIT FOR clock_period;
    X0 <= b"01110010";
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