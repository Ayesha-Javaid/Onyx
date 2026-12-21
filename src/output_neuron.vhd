--byte 
--

LIBRARY IEEE;
LIBRARY WORK;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE ieee.NUMERIC_STD.ALL;
USE work.types.ALL;

ENTITY OUTPUT_NEURON IS
    GENERIC (
        N : INTEGER; --NUMBER OF INPUTS
        BIT_WIDTH : INTEGER
    );
    PORT (
        CLK, RST, CE : IN STD_LOGIC;
        -- X : IN INPUT_ARRAY(N - 1 DOWNTO 0)(BIT_WIDTH - 1 DOWNTO 0);
        X : IN STD_LOGIC_VECTOR (N * BIT_WIDTH - 1 DOWNTO 0);
        Y : OUT STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0); --UINT8 ACTIVATION FUNCTIONS
        DONE_FLAG : OUT STD_LOGIC
    );
END OUTPUT_NEURON;

ARCHITECTURE BEHAVIOURAL OF OUTPUT_NEURON IS

    SIGNAL REG_FLAG : STD_LOGIC;
    SIGNAL sigOUTP : STD_LOGIC_VECTOR(BIT_WIDTH - 1 DOWNTO 0) := (OTHERS => '0');

    TYPE WEIGHTS IS ARRAY(0 TO N - 1) OF INTEGER RANGE -128 TO 127;
    CONSTANT WEIGHT : WEIGHTS := (100,-3,-80,127); --HARDCODED WEIGHTS
    CONSTANT BIAS : INTEGER := 26; --HARDCODED BIAS
    --CONSTANTS NEEDED FOR SCALING DOWN MAC RESULT
    CONSTANT M_0 : INTEGER := 1135831383; --2^31*ACTUAL M_0
    CONSTANT Z2_Q1 : INTEGER := 18432; --2^31*ACTUAL M_0
BEGIN
    PROCESS (CLK)

        VARIABLE SUM : INTEGER := 0;
        VARIABLE SCALED_DOWN : SIGNED(63 DOWNTO 0) := (OTHERS => '0');
    BEGIN

        IF (CLK'EVENT AND CLK = '1') THEN
            IF (CE = '1') THEN
                SUM := 0; --reset
                FOR K IN 0 TO N - 1 LOOP
                    SUM := SUM + WEIGHT(K) * TO_INTEGER(SIGNED(X(BIT_WIDTH * N - 1 - K * BIT_WIDTH DOWNTO BIT_WIDTH * N - (K + 1) * BIT_WIDTH)));
                   
                END LOOP;

                --scale down 
                SCALED_DOWN := SHIFT_RIGHT(TO_SIGNED(M_0, 32) * TO_SIGNED(SUM + BIAS + Z2_Q1, 32),36)+TO_SIGNED(-128,32); --OVERFLOW
                --SATURATED CAST TO INT8 (RELU)
                IF (TO_INTEGER(SCALED_DOWN) <- 128) THEN
                    Y <= STD_LOGIC_VECTOR(TO_SIGNED(-128, BIT_WIDTH)); --int8 activation function
                    DONE_FLAG <= '1';
                ELSIF (TO_INTEGER(SCALED_DOWN) > 127) THEN
                    Y <= STD_LOGIC_VECTOR(TO_SIGNED(127, BIT_WIDTH)); --int8 activation function
                    DONE_FLAG <= '1';
                ELSE
                    Y <= STD_LOGIC_VECTOR(SCALED_DOWN(7 DOWNTO 0)); --int8 activation function
                    DONE_FLAG <= '1';
                END IF;

            ELSIF (CE = '0') THEN
                DONE_FLAG <= '0';
            END IF;
        END IF;
    END PROCESS;

END BEHAVIOURAL;