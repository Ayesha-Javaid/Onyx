-- Testbench created online at:
--   https://www.doulos.com/knowhow/perl/vhdl-testbench-creation-using-perl/
-- Copyright Doulos Ltd

library IEEE;
use IEEE.Std_logic_1164.all;
use IEEE.Numeric_Std.all;
use STD.textio.all;
use ieee.std_logic_textio.all;

entity threshold_tb is
GENERIC (
          BIT_WIDTH : INTEGER := 10
      );
end;

architecture bench of threshold_tb is

  component thresh
    GENERIC (
        WIDTH : INTEGER := BIT_WIDTH;
        WINDOW : INTEGER := 7;
        ZERO : INTEGER := 5;
        GAIN : INTEGER := 6;
        M1 : INTEGER := 16;
        M2 : INTEGER := 4
     );
     PORT (
        CLK, RST,EN : IN STD_LOGIC;
        data : IN STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
        flag : OUT STD_LOGIC; --indicates newly calculated threshold
        std : OUT STD_LOGIC_VECTOR ((BIT_WIDTH -3 ) DOWNTO 0); -- not needed; delete later
        th : OUT STD_LOGIC_VECTOR ((2*BIT_WIDTH -6 ) DOWNTO 0) --15 bit value ==> change it to 16 bits if needed
     );
     end component;

  file file_INPUT : text;
  file file_OUTPUT : text;

  signal CLK, RST,CE: STD_LOGIC;
  signal X: STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
  signal Y: STD_LOGIC_VECTOR ((BIT_WIDTH*2 -6 ) DOWNTO 0) ;
  signal threshflag : STD_LOGIC;
  signal sig_std : STD_LOGIC_VECTOR ((BIT_WIDTH -3 ) DOWNTO 0); --NOT NEEDED; delete later

  constant clock_period: time := 10 ns;
  signal stop_the_clock: boolean;

begin

  uut : thresh
                generic map (
                WIDTH => 10,
                WINDOW => 7,
                ZERO => 5,
                GAIN => 6,
                M1 => 16,
                M2 => 4)
              port map (  CLK       => CLK,
                          RST       => RST,
                          --EN        => CE,
                          EN        => '1',
                          data      => X,
                          flag      => threshflag,
                          std       => sig_std,
                          th        => Y);


  stimulus: process
  variable v_ILINE     : line;
  variable v_OLINE     : line;
  variable v_INPUT : std_logic_vector((BIT_WIDTH-1) downto 0);
  variable init : boolean := True;

  begin
  
    -- Put initialisation code here
    --file_open(file_INPUT, "data.txt",  read_mode);
    file_open(file_INPUT, "input_vectors.txt",  read_mode);

    if init then
    RST <= '1';
    WAIT FOR 10 * clock_period;
    RST <= '0';
    --WAIT FOR 3 * clock_period;
    init := False;
    else

    while not endfile(file_INPUT) loop
      readline(file_INPUT, v_ILINE);
      read(v_ILINE, v_INPUT);
 
      -- Pass the variable to a signal to allow the ripple-carry to use it
      X <= v_INPUT;
      wait for clock_period;
    end loop;
    end if;
    file_close(file_INPUT);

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