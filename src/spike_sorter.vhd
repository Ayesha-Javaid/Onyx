--top module
LIBRARY IEEE;
LIBRARY WORK;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE ieee.NUMERIC_STD.ALL;
USE WORK.TYPES.ALL;

ENTITY SPIKE_SORTER IS
    GENERIC (
        N : INTEGER := 40; --CLASSIFIER WINDOWSIZE
        NR_NEURONS : INTEGER := 4; -- NUMBER OF NEURONS IN THE HIDDENLAYER
        BIT_WIDTH : INTEGER := 10 --10 BIT INPUT VALUES ==> CLASSIFIER REQUIRES 8BIT INPUTS
    );
    PORT (
        CLK, RST, CE, CALCULATE_THRESHOLD : IN STD_LOGIC;
        X : IN STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0);
        Y, FLAG : OUT STD_LOGIC --FLAGS INDICATING DETECTION AND CLASSIFICATION
    );
END SPIKE_SORTER;

ARCHITECTURE BEHAVIOURAL OF SPIKE_SORTER IS

    --COMPONENT DECLARATION
    COMPONENT SPIKE_DETECTOR IS
        GENERIC (
            BIT_WIDTH : INTEGER --bitwidth of input data
        );
        PORT (
            CLK, RST, CE_THR, CE_NEO, CALCULATE_THRESHOLD : IN STD_LOGIC;
            X : IN STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
            Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0); --relay filter output
            Detected_flag, threshold_flag : OUT STD_LOGIC
        );
    END COMPONENT;

    COMPONENT CLASSIFIER IS
        GENERIC (
            BIT_WIDTH : INTEGER;
            N : INTEGER;
            NR_NEURONS : INTEGER
        );
        PORT (
            CLK, RST, CE : IN STD_LOGIC;
            --KLOPPEN NOG NIET
            X : IN STD_LOGIC_VECTOR (N * BIT_WIDTH - 1 DOWNTO 0);
            Y : OUT STD_LOGIC_VECTOR (BIT_WIDTH - 1 DOWNTO 0);
            DONE_FLAG : OUT STD_LOGIC
        );
    END COMPONENT;

    SIGNAL sigCE_NEO, sigCE_THRESH, sigRST_THRESH, sigCE_CLASSIFIER : STD_LOGIC;

    --SIGNAL DECLARATION HERE
    TYPE State_type IS (INIT, RUNNING, DETECTED, CLASSIFYING); -- DIFFERENT STATES
    SIGNAL State : State_Type := INIT; -- FSM SIGNAL

    SIGNAL THRESH_FLAG, DETECTION_FLAG, CLASSIFICATION_FLAG : STD_LOGIC := '0';
    SIGNAL CLASSIFIER_CE : STD_LOGIC;

    TYPE MEM IS ARRAY(0 TO N - 1) OF STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL MEM_SAMPLE_WINDOW : MEM;
    SIGNAL REG_FILTERED_SIGNAL : STD_LOGIC_VECTOR(BIT_WIDTH - 1 DOWNTO 0); --SIGNAL CONNECTED TO OUTPUT PORT DETECTOR
    SIGNAL REG_SAMPLE_WINDOW : STD_LOGIC_VECTOR(N * 8 - 1 DOWNTO 0); --SAVE N BYTES 
    SIGNAL REG_OUTPUT : STD_LOGIC_VECTOR (7 DOWNTO 0); --output classifier

BEGIN
    --COMPONENT INSTANTIATION HERE
    DETECTOR : SPIKE_DETECTOR
    GENERIC MAP(
        BIT_WIDTH => BIT_WIDTH
    )
    PORT MAP(
        CLK => CLK,
        RST => RST,
        CE_THR => sigCE_THRESH,
        CE_NEO => sigCE_NEO,
        CALCULATE_THRESHOLD => CALCULATE_THRESHOLD,
        X => X,
        Y => REG_FILTERED_SIGNAL,
        Detected_flag => detection_flag,
        threshold_flag => THRESH_FLAG
    );

    NN_CLASSIFIER : CLASSIFIER
    GENERIC MAP(
        BIT_WIDTH => 8,
        N => N,
        NR_NEURONS => NR_NEURONS
    )
    PORT MAP(
        CLK => CLK,
        RST => RST,
        CE => sigCE_CLASSIFIER,
        X => REG_SAMPLE_WINDOW,
        Y => REG_OUTPUT,
        DONE_FLAG => CLASSIFICATION_FLAG
    );
    PROCESS (RST, CLK)
        VARIABLE I : INTEGER;
    BEGIN
        IF (RST = '1') THEN
            sigCE_THRESH <= '0'; --ENABLE THRESHOLD CALCULATOR
            sigCE_NEO <= '0';
            --RESET SOME STUFF and go to init state
            reset_loop : FOR i IN 0 TO N - 1 LOOP
                MEM_SAMPLE_WINDOW(i) <= (OTHERS => '0'); --erase saved samples
            END LOOP;
            STATE <= INIT;

        ELSIF (CLK'EVENT AND CLK = '1') THEN

            CASE STATE IS

                WHEN INIT =>

                    I := 0;
                    sigCE_THRESH <= '1'; --ENABLE THRESHOLD CALCULATOR
                    sigCE_NEO <= '0';
                    --wait until the threshold is calculated
                    IF (THRESH_FLAG = '1') THEN
                        sigCE_NEO <= '1';
                        STATE <= RUNNING;
                    END IF;
                    Y <= '0';
                    FLAG <= '0';
                WHEN RUNNING =>

                    Y <= '0';
                    FLAG <= '0';
                    IF (DETECTION_FLAG = '1') THEN
                        STATE <= DETECTED;
                    END IF;
                WHEN DETECTED =>
                    MEM_SAMPLE_WINDOW(I) <= REG_FILTERED_SIGNAL(BIT_WIDTH - 1 DOWNTO 2); --ONLY 8 MSBs
                    I := I + 1;
                    IF (I = N) THEN
                        STATE <= CLASSIFYING;
                        sigCE_CLASSIFIER <= '1'; --ENABLE CLASSIFIER
                    END IF;
                WHEN CLASSIFYING =>
                    I := 0;--RESET FOR NEXT RUN
                    IF (CLASSIFICATION_FLAG = '1' AND TO_INTEGER(SIGNED(REG_OUTPUT)) >- 128) THEN
                        Y <= '1';
                        FLAG <= '1';
                        sigCE_CLASSIFIER <= '0'; --DISABLE CLASSIFIER
                        STATE <= RUNNING;
                    ELSIF (CLASSIFICATION_FLAG = '1' AND TO_INTEGER(SIGNED(REG_OUTPUT)) =- 128) THEN
                        Y <= '0';
                        FLAG <= '1';
                        sigCE_CLASSIFIER <= '0'; --DISABLE CLASSIFIER
                        STATE <= RUNNING;
                    END IF;
                WHEN OTHERS =>
                    STATE <= INIT;

            END CASE;
        END IF;
    END PROCESS;
    INPUT_VECTOR_GENERATE : FOR i IN 0 TO N - 1 GENERATE
        REG_SAMPLE_WINDOW(N * 8 - 1 - I * 8 DOWNTO N * 8 - (I + 1) * 8) <= MEM_SAMPLE_WINDOW(I); --generate input vector
    END GENERATE INPUT_VECTOR_GENERATE;
END BEHAVIOURAL;