-- Testbench created online at:
--   https://www.doulos.com/knowhow/perl/vhdl-testbench-creation-using-perl/
-- Copyright Doulos Ltd

library IEEE;
use IEEE.Std_logic_1164.all;
use IEEE.Numeric_Std.all;

entity Filter_tb is
GENERIC (
          BIT_WIDTH : INTEGER := 10
      );
end;

architecture bench of Filter_tb is

  component Filter 
      GENERIC (
          BIT_WIDTH : INTEGER := 10
      );
      PORT (
          CLK, RST,CE : IN STD_LOGIC;
          X : IN STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
          Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0)
      );
  end component;

  signal CLK, RST,CE: STD_LOGIC;
  signal X: STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
  signal Y: STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0) ;
  signal tem : std_logic :='0';

  constant clock_period: time := 10 ns;
  signal stop_the_clock: boolean;

begin

  -- Insert values for generic parameters !!
  uut: Filter generic map ( BIT_WIDTH =>  10)
                 port map ( CLK       => CLK,
                            RST       => RST,
                            CE        => CE,
                            X         => X,
                            Y         => Y );

  stimulus: process
  begin
  
    -- Put initialisation code here


    wait for 4ns;
    -- Put test bench stimulus code here
    x <= b"0100000000";
    wait for clock_period;
    x <= b"0111000000";
    wait for clock_period;
    x <= b"0100001100";
    wait for clock_period;
    x <= b"0100101001";
    stop_the_clock <= true;
    wait;
  end process;

  clocking: process
  begin
    while not stop_the_clock loop
      CLK <= '0', '1' after clock_period / 2;
      wait for clock_period;
      
    end loop;
    wait;
  end process;

end;