----------------------------------------------------------------------------------
--First order exponential filter used to smoothen neural signal (exponential filter 1 in schematic)
-- filter is implemented as y(n) = 0.25 x(n) + 0.75y(n-1)
----------------------------------------------------------------------------------

LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE ieee.NUMERIC_STD.ALL;

ENTITY Filter1 IS 
    GENERIC (
        BIT_WIDTH : INTEGER --bitwidth of input data
    );
    PORT (
        CLK, RST,CE : IN STD_LOGIC;
        X : IN STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
        Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0)
    );
END Filter1;

ARCHITECTURE behavioural OF Filter1 IS 

    --SIGNAL DECLARION
    constant GAIN : INTEGER := 3;
    SIGNAL sig_temp : signed ((BIT_WIDTH -1 ) DOWNTO 0) := (others => '0'); --all 0 --save previous output
BEGIN

    PROCESS(CLK)
    VARIABLE INP, OUTP, TEMP : SIGNED ((BIT_WIDTH-1) DOWNTO 0 ) := (others => '0'); --all 0
    
    BEGIN
    IF(CLK'EVENT AND CLK='1') THEN
    --0.25 times x(n) so shift to right by 2
    --0.75 times y(n-1) so shift right by 2 and multiply by 3
    TEMP := sig_temp;
    INP := signed(X((BIT_WIDTH-1) DOWNTO 0));
    OUTP:= shift_right(INP,2) + TO_SIGNED(GAIN*TO_INTEGER(shift_right(TEMP,2)),BIT_WIDTH);
    sig_temp <= OUTP; --update last sample
    END IF;
    Y <= std_logic_vector(OUTP);
    END PROCESS;
    

END behavioural;