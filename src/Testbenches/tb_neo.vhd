-- Testbench created online at:
--   https://www.doulos.com/knowhow/perl/vhdl-testbench-creation-using-perl/
-- Copyright Doulos Ltd

library IEEE;
use IEEE.Std_logic_1164.all;
use IEEE.Numeric_Std.all;
use STD.textio.all;
use ieee.std_logic_textio.all;

entity neo_tb is
GENERIC (
          BIT_WIDTH : INTEGER := 10
      );
end;

architecture bench of neo_tb is

  component NEO_CALCULATOR 
      GENERIC (
          BIT_WIDTH : INTEGER := 10
      );
      PORT (
          CLK, RST,CE : IN STD_LOGIC;
          X : IN STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
          Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH*2 -1 ) DOWNTO 0)
      );
  end component;

  file file_INPUT : text;
  file file_OUTPUT : text;

  signal CLK, RST,CE: STD_LOGIC;
  signal X: STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
  signal Y: STD_LOGIC_VECTOR ((BIT_WIDTH*2 -1 ) DOWNTO 0) ;

  constant clock_period: time := 10 ns;
  signal stop_the_clock: boolean;

begin

  -- Insert values for generic parameters !!
  uut: NEO_CALCULATOR generic map ( BIT_WIDTH =>  10)
                 port map ( CLK       => CLK,
                            RST       => RST,
                            CE        => CE,
                            X         => X,
                            Y         => Y );

  stimulus: process
  variable v_ILINE     : line;
  variable v_OLINE     : line;
  variable v_INPUT : std_logic_vector((BIT_WIDTH-1) downto 0);

  begin
  
    -- Put initialisation code here
    file_open(file_INPUT, "input_vectors.txt",  read_mode);
    file_open(file_OUTPUT, "output_results.txt", write_mode);

    while not endfile(file_INPUT) loop
      readline(file_INPUT, v_ILINE);
      read(v_ILINE, v_INPUT);
 
      -- Pass the variable to a signal to allow the ripple-carry to use it
      X <= v_INPUT;
      wait for clock_period;
      write(v_OLINE, Y, right, BIT_WIDTH);
      writeline(file_OUTPUT, v_OLINE);
    end loop;
 
    file_close(file_INPUT);
    file_close(file_OUTPUT);

    wait for 4ns;
    -- -- Put test bench stimulus code here
    -- x <= b"0100000000";
    -- wait for clock_period;
    -- x <= b"0111000000";
    -- wait for clock_period;
    -- x <= b"0100001100";
    -- wait for clock_period;
    -- x <= b"0100101001";
    -- stop_the_clock <= true;
    -- wait;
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