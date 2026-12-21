LIBRARY IEEE;
LIBRARY WORK;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE ieee.NUMERIC_STD.ALL;
USE WORK.TYPES.ALL;

ENTITY CLASSIFIER IS
    GENERIC (
        BIT_WIDTH : INTEGER;
        N : INTEGER; --number of input neurons ==> sample window
        NR_NEURONS : INTEGER -- NUMBER OF NEURONS IN HIDDENLAYER
    );
    PORT (
        CLK, RST, CE : IN STD_LOGIC;
        --KLOPPEN NOG NIET
        X : IN STD_LOGIC_VECTOR (N * BIT_WIDTH - 1 DOWNTO 0);
        Y : OUT STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0); --TODO 20 bit is te veel ==> checken wat de uiteindelijke maximale grootte kan worden
        DONE_FLAG : OUT STD_LOGIC
    );
END CLASSIFIER;

ARCHITECTURE BEHAVIOURAL OF CLASSIFIER IS

    --NEURONS IN THE HIDDENLAYER (INPUT IS IMPLICIT)
    COMPONENT INPUT_NEURON IS
        GENERIC (
            N : INTEGER; --NUMBER OF INPUTS
            BIT_WIDTH : INTEGER;
            WEIGHTS : WEIGHTS;
            BIAS : INTEGER;
            Z2_Q1 : INTEGER
        );
        PORT (
            CLK, RST, CE : IN STD_LOGIC;
            X : IN STD_LOGIC_VECTOR (N * BIT_WIDTH - 1 DOWNTO 0);
            Y : OUT STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0) --UINT8 ACTIVATION FUNCTIONS
        );
    END COMPONENT;

    --OUTPUT NEURON
    COMPONENT OUTPUT_NEURON IS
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
    END COMPONENT;

    SIGNAL sigY : STD_LOGIC_VECTOR(BIT_WIDTH - 1 DOWNTO 0) := (OTHERS => '0');
    SIGNAL sigX2 : STD_LOGIC_VECTOR(NR_NEURONS * BIT_WIDTH - 1 DOWNTO 0) := (OTHERS => '0'); --SIGNAL TO SAVE INTERMEDIATE OUTPUT VALUES
    -- --declare new signal t
    TYPE WEIGHTS_TYPE IS ARRAY (0 TO NR_NEURONS - 1) OF WEIGHTS; --SEE TYPES.VHD FOR HARDCODED ARRAY SIZE OF WEIGHTS
    CONSTANT WEIGHTS : WEIGHTS_TYPE :=
    (
    (-49, 17, -35, -7, 9, 21, 28, -18, -7, -20, -11, -4, -7, -20, 19, -14, 3, -18, -34, -12, 10, -16, 15, -24, 28, 4, -10, 16, -25, 1, 15, 9, 2, 0, 12, 22, -34, -45, -77, -37),
    (32, -27, 33, -17, 23, -5, -6, -3, 9, -3, 8, 0, 16, 1, -1, 4, 1, 20, -6, 19, 12, -1, -11, 9, -7, -5, 1, -1, -3, -6, 8, -5, -13, -5, 1, -8, 28, 40, -1, 88),
    (36, -41, 45, 1, -6, 6, -10, 22, 29, 47, 36, 14, 24, 39, 4, -6, -5, -41, -43, -56, -44, -16, -15, 8, -3, 13, 20, 18, 47, 13, 30, 33, 30, 8, 19, 9, -5, -44, -45, -127),
    (-6, 13, 30, 1, -11, -46, -22, -50, -20, -17, 29, 10, -14, -60, -21, -8, 12, -1, -40, -46, -18, -27, -10, -33, -8, -27, -6, -9, -5, -12, 14, 4, 7, -16, -32, 0, 8, -15, -62, -41)
    );
    TYPE BIAS_TYPE IS ARRAY (0 TO NR_NEURONS - 1) OF INTEGER;
    CONSTANT BIASES : BIAS_TYPE := (129, -610, -382, -40);
    CONSTANT Z2_Q1 : BIAS_TYPE := (879, -657, -132, 1665); --ARRAY OF INTEGERS
BEGIN
    INPUT_LAYER : FOR I IN 0 TO NR_NEURONS - 1 GENERATE
    BEGIN
        NEURON : INPUT_NEURON
        GENERIC MAP(
            N => N, --NUMBER OF INPUTS
            BIT_WIDTH => BIT_WIDTH,
            WEIGHTS => WEIGHTS(I),
            BIAS => BIASES(I),
            Z2_Q1 => Z2_Q1(I)
        )
        PORT MAP(
            CLK => CLK,
            RST => RST,
            CE => CE,
            X => X,
            Y => sigX2(NR_NEURONS * BIT_WIDTH - 1 - I * BIT_WIDTH DOWNTO BIT_WIDTH * NR_NEURONS - (I + 1) * BIT_WIDTH)
        );
    END GENERATE INPUT_LAYER;

    OUT_NEURON : OUTPUT_NEURON
    GENERIC MAP(
        N => NR_NEURONS,
        BIT_WIDTH => BIT_WIDTH
    )
    PORT MAP(
        CLK => CLK,
        RST => RST,
        CE => CE,
        X => sigX2,
        Y => sigY,
        DONE_FLAG => DONE_FLAG
    );

    Y <= sigY;
END BEHAVIOURAL;