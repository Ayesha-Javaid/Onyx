----------------------------------------------------------------------------------
--NEO calculator ==> neo(n)=x(n)^2-x(n-1)*x(n+1)
----------------------------------------------------------------------------------
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE ieee.NUMERIC_STD.ALL;

ENTITY NEO_CALCULATOR IS 
    GENERIC (
        BIT_WIDTH : INTEGER --bitwidth of input data
    );
    PORT (
        CLK, RST,CE : IN STD_LOGIC;
        X : IN STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
        Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH*2 -1 ) DOWNTO 0) --twice the bitwidth as output
    );
END NEO_CALCULATOR;

ARCHITECTURE behavioural OF NEO_CALCULATOR IS 
--data comes in a stream so neo(n+1)=x(n+1)**2 -x(n)*x(n+2) ==> neo value always lags one sample period
    component Filter2 
    GENERIC (
        BIT_WIDTH : INTEGER
    );
    PORT (
        CLK, RST,CE : IN STD_LOGIC;
        X : IN STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
        Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0)
    );
    end component;

--SIGNAL DECLARATION
    SIGNAL SIG_NEO_OUT : STD_LOGIC_VECTOR ((BIT_WIDTH*2 - 1) DOWNTO 0);
    SIGNAL SIG_CURRENT : signed ((BIT_WIDTH -1 ) DOWNTO 0) := (others => '0'); --all 0 --save current sample
    SIGNAL SIG_NEXT : signed ((BIT_WIDTH -1 ) DOWNTO 0) := (others => '0'); --all 0 --save previous output
BEGIN 

    FILTER: Filter2 GENERIC MAP (BIT_WIDTH => BIT_WIDTH*2)
                    PORT MAP (CLK       => CLK,
                    RST       => RST,
                    CE        => CE,
                    X         => SIG_NEO_OUT,
                    Y         => Y );

    CALCULATOR: PROCESS(CLK)
        VARIABLE NEO : INTEGER; --NEO RESULT
        VARIABLE INPUT : signed ((BIT_WIDTH -1 ) DOWNTO 0);
        BEGIN
        IF(CLK'EVENT AND CLK='1') THEN
            INPUT := signed(X((BIT_WIDTH-1) DOWNTO 0));
            NEO := TO_INTEGER(SIG_CURRENT)*TO_INTEGER(SIG_CURRENT) - TO_INTEGER(INPUT)*TO_INTEGER(SIG_NEXT);
            
            --update values for next round
            SIG_CURRENT <= INPUT;
            SIG_NEXT <= SIG_CURRENT;
        END IF;
        SIG_NEO_OUT<=STD_LOGIC_VECTOR(TO_SIGNED(NEO,BIT_WIDTH*2));
        END PROCESS; 

END behavioural;

----------------------------------------------------------------------------------
--First order exponential filter used to smoothen neural signal (exponential filter 2 in schematic)
-- filter is implemented as y(n) = 3/32 x(n) + 29/32 y(n-1)
----------------------------------------------------------------------------------
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE ieee.NUMERIC_STD.ALL;

ENTITY Filter2 IS 
    GENERIC (
        BIT_WIDTH : INTEGER --bitwidth of input data
    );
    PORT (
        CLK, RST,CE : IN STD_LOGIC;
        X : IN STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0);
        Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH -1 ) DOWNTO 0)
    );
END Filter2;

ARCHITECTURE behavioural OF Filter2 IS
    constant GAIN1 : INTEGER := 3; --3/32
    constant GAIN2 : INTEGER := 29; --29/32
    --SIGNAL DECLARION
    SIGNAL sig_temp : signed ((BIT_WIDTH -1 ) DOWNTO 0) := (others => '0'); --all 0 --save previous output
BEGIN

    PROCESS(CLK)
    VARIABLE INP, OUTP, TEMP : SIGNED ((BIT_WIDTH-1) DOWNTO 0 ) := (others => '0'); --all 0
    
    BEGIN
    --3/32 times x(n) so shift to right by 5 and multiply by 3
    --29/32 times y(n-1) so shift right by 5 and multiply by 
    IF(CLK'EVENT AND CLK='1' and CE='1') THEN
    TEMP := sig_temp;
    INP := signed(X((BIT_WIDTH-1) DOWNTO 0));
    --overflow is probably not gonna occur
    OUTP:= TO_SIGNED(GAIN1*TO_INTEGER(shift_right(INP,5)),BIT_WIDTH) + TO_SIGNED(GAIN2*TO_INTEGER(shift_right(TEMP,5)),BIT_WIDTH);
    sig_temp <= OUTP; --update last sample
    END IF;
    Y <= std_logic_vector(OUTP);
    END PROCESS;

END behavioural;