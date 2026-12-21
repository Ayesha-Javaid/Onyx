
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE ieee.NUMERIC_STD.ALL;


ENTITY Spike_Detector IS
    GENERIC (
        BIT_WIDTH : INTEGER --bitwidth of input data
    );
    PORT (
        CLK, RST, CE_THR, CE_NEO, CALCULATE_THRESHOLD : IN STD_LOGIC;
        X : IN STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
        Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0); --relay filter output
        Detected_flag, threshold_flag : OUT STD_LOGIC
    );
END Spike_Detector;

ARCHITECTURE Behavioural OF Spike_Detector IS

    COMPONENT Filter1
        GENERIC (
            BIT_WIDTH : INTEGER := 10
        );
        PORT (
            CLK, RST, CE : IN STD_LOGIC;
            X : IN STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
            Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0)
        );
    END COMPONENT;

    COMPONENT NEO_CALCULATOR
        GENERIC (
            BIT_WIDTH : INTEGER := 10
        );
        PORT (
            CLK, RST, CE : IN STD_LOGIC;
            X : IN STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
            Y : OUT STD_LOGIC_VECTOR ((BIT_WIDTH * 2 - 1) DOWNTO 0)
        );
    END COMPONENT;
    COMPONENT thresh
        GENERIC (
            WIDTH : INTEGER := BIT_WIDTH;
            WINDOW : INTEGER := 7;
            ZERO : INTEGER := 5;
            GAIN : INTEGER := 6;
            M1 : INTEGER := 16;
            M2 : INTEGER := 4
        );
        PORT (
            CLK, RST, EN : IN STD_LOGIC;
            data : IN STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0);
            flag : OUT STD_LOGIC; --indicates newly calculated threshold
            std : OUT STD_LOGIC_VECTOR ((BIT_WIDTH - 3) DOWNTO 0);
            th : OUT STD_LOGIC_VECTOR ((2 * BIT_WIDTH - 6) DOWNTO 0)
        );
    END COMPONENT;

    --signal CLK, RST,CE: STD_LOGIC;
    TYPE State_type IS (THRESH_CALC, NEO, THRES_PLUS_NEO, DUMMY);
    SIGNAL State : State_Type := THRESH_CALC; -- START WITH CALCULATING THRESHOLD

    SIGNAL sig_X : STD_LOGIC_VECTOR ((BIT_WIDTH - 1) DOWNTO 0); --output of filter1 ==> input to the rest
    SIGNAL sig_OUT_NEO : STD_LOGIC_VECTOR ((BIT_WIDTH * 2 - 1) DOWNTO 0);
    SIGNAL sig_threshflag, threshCE, thresh_RST : STD_LOGIC := '0';
    SIGNAL sig_std : STD_LOGIC_VECTOR ((BIT_WIDTH - 3) DOWNTO 0);
    SIGNAL sig_threshold, reg_threshold : STD_LOGIC_VECTOR ((2 * BIT_WIDTH - 6) DOWNTO 0); --15 bit value ==> change it to 16 bits if needed
    SIGNAL sig_detected_flag : STD_LOGIC := '0';
BEGIN

    input_filter : Filter1 GENERIC MAP(BIT_WIDTH => 10)
    PORT MAP(
        CLK => CLK,
        RST => RST,
        CE => '1', --TODO change it
        X => X,
        Y => sig_X);

    NEO_MODULE : NEO_CALCULATOR GENERIC MAP(BIT_WIDTH => 10)
    PORT MAP(
        CLK => CLK,
        RST => RST,
        CE => CE_NEO,
        X => sig_X,
        Y => sig_OUT_NEO);

    THRESHOLD_CALCULATOR : thresh
    PORT MAP(
        CLK => CLK,
        RST => thresh_RST,
        EN => CE_THR,
        data => sig_X,
        flag => sig_threshflag,
        std => sig_std,
        th => sig_threshold);

    PROCESS (CLK)
    BEGIN
        IF (RST = '1') THEN 
            THRESH_RST <= '1';
        END IF;
        IF (CLK'EVENT AND CLK = '1') THEN
            CASE STATE IS

                WHEN THRESH_CALC =>
                    THRESH_RST <= '0';
                    --WAIT UNTIL THRESHOLD IS CALCULATED
                    IF (sig_threshflag = '1') THEN
                        STATE <= NEO;
                        reg_threshold <= sig_threshold; --save threshold when it's done
                    END IF;
                WHEN NEO =>
                    --CHECK IF WE NEED TO RECALCULATE THE THRESHOLD
                    IF (CALCULATE_THRESHOLD = '1') THEN
                        THRESH_RST <= '1';
                        STATE <= DUMMY;
                    END IF;
                    --comparator
                    IF ((SIGNED(sig_OUT_NEO) > SIGNED(reg_threshold))) THEN
                        sig_detected_flag <= '1';
                    ELSE
                        sig_detected_flag <= '0';
                    END IF;

                WHEN DUMMY =>
                    STATE <= THRES_PLUS_NEO;
                WHEN THRES_PLUS_NEO =>
                    THRESH_RST <= '0';
                    --WAIT UNTIL NEW THRESHOLD IS CALCULATED
                    IF (sig_threshflag = '1' AND THRESH_RST = '0') THEN
                        STATE <= NEO;
                        reg_threshold <= sig_threshold; --save threshold when it's done
                    END IF;
                    --AND PERFORM NEO IN THE MEANTIME
                    IF ((SIGNED(sig_OUT_NEO) > SIGNED(reg_threshold))) THEN
                        sig_detected_flag <= '1';
                    ELSE
                        sig_detected_flag <= '0';
                    END IF;
                WHEN OTHERS =>
                    STATE <= THRESH_CALC;
            END CASE;
        END IF;
        Y <= sig_X; --output of filter to output port
        Detected_flag <= sig_detected_flag;
        threshold_flag <= sig_threshflag;
    END PROCESS;

END Behavioural;