----------------------------------------------------------------------------------
-- Simple Generic FF
----------------------------------------------------------------------------------
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY DFlipFlop IS
    PORT (
        CLK, Enable, Clear, D : IN STD_LOGIC;
        Q : OUT STD_LOGIC);
END DFlipFlop;

ARCHITECTURE behavioural OF DFlipFlop IS

BEGIN

    PROCESS (CLK, Clear, Enable)
    BEGIN
        IF (Clear = '1') THEN
            Q <= '0';
        ELSIF (CLK'event AND CLK = '1') THEN
            IF (Enable = '1') THEN
                Q <= D;
            END IF;
        END IF;

    END PROCESS;

END behavioural;