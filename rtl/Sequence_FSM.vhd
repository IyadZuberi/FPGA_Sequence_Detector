-- Sequence_FSM: finds the symbol sequence 4 2 2 3 1 in the first ten symbols entered.
--
-- A symbol arrives as a 3-bit code (1 to 4) with symbol_valid high for one clock. The state
-- follows how much of the sequence has been seen so far. Once the whole sequence has been
-- seen, match_found latches high. If ten symbols have been entered without a match,
-- locked latches high. Both stay set until reset (the initialisation button) clears them.
--
-- Only symbol 4 can start the sequence, so any wrong symbol falls back to S_IDLE, except a
-- 4, which goes to S_4. That is enough to find the sequence anywhere in the ten symbols,
-- for example 2 4 1 2 3 4 2 2 3 1.

library ieee;
use ieee.std_logic_1164.all;

entity Sequence_FSM is
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;                     -- initialisation pulse
        symbol_valid : in  std_logic;
        symbol       : in  std_logic_vector(2 downto 0);  -- 001 = 1 ... 100 = 4
        match_found  : out std_logic;
        locked       : out std_logic
    );
end entity Sequence_FSM;

architecture rtl of Sequence_FSM is

    -- one state per step of the sequence 4-2-2-3-1
    type state_type is (
        S_IDLE,     -- nothing matched
        S_4,        -- seen 4
        S_42,       -- seen 4 2
        S_422,      -- seen 4 2 2
        S_4223,     -- seen 4 2 2 3
        S_MATCH,    -- sequence found
        S_LOCKED    -- ten symbols entered, no match
    );

    signal state_reg, state_next : state_type := S_IDLE;
    signal count_reg             : integer range 0 to 10 := 0;
    signal match_reg             : std_logic := '0';
    signal lock_reg              : std_logic := '0';

begin

    --------------------------------------------------------------------
    -- Registers: state, symbol counter and the match / lock flags
    --------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state_reg <= S_IDLE;
                count_reg <= 0;
                match_reg <= '0';
                lock_reg  <= '0';

            else
                state_reg <= state_next;

                -- count symbols until a match or a lock
                if (symbol_valid = '1') and (match_reg = '0') and (lock_reg = '0') then

                    if count_reg < 10 then
                        count_reg <= count_reg + 1;
                    end if;

                    -- the tenth symbol did not complete the sequence: lock
                    if (count_reg = 9) and (state_next /= S_MATCH) then
                        lock_reg <= '1';
                    end if;
                end if;

                -- latch the match when the last symbol arrives
                if state_next = S_MATCH then
                    match_reg <= '1';
                end if;
            end if;
        end if;
    end process;

    --------------------------------------------------------------------
    -- Next-state logic
    --------------------------------------------------------------------
    process(state_reg, match_reg, lock_reg, symbol_valid, symbol)
        variable s : state_type;
    begin
        s := state_reg;                 -- hold the state unless a symbol arrives

        if lock_reg = '1' then          -- locked or matched: stay until reset
            s := S_LOCKED;

        elsif match_reg = '1' then
            s := S_MATCH;

        elsif symbol_valid = '1' then
            case state_reg is

                when S_IDLE =>
                    if symbol = "100" then          -- 4
                        s := S_4;
                    else
                        s := S_IDLE;
                    end if;

                when S_4 =>
                    if    symbol = "010" then       -- 2
                        s := S_42;
                    elsif symbol = "100" then       -- 4 again
                        s := S_4;
                    else
                        s := S_IDLE;
                    end if;

                when S_42 =>
                    if    symbol = "010" then       -- 2
                        s := S_422;
                    elsif symbol = "100" then
                        s := S_4;
                    else
                        s := S_IDLE;
                    end if;

                when S_422 =>
                    if    symbol = "011" then       -- 3
                        s := S_4223;
                    elsif symbol = "100" then
                        s := S_4;
                    else
                        s := S_IDLE;
                    end if;

                when S_4223 =>
                    if    symbol = "001" then       -- 1
                        s := S_MATCH;
                    elsif symbol = "100" then
                        s := S_4;
                    else
                        s := S_IDLE;
                    end if;

                when S_MATCH =>
                    s := S_MATCH;

                when S_LOCKED =>
                    s := S_LOCKED;

            end case;
        end if;

        state_next <= s;
    end process;

    match_found <= match_reg;
    locked      <= lock_reg;

end architecture rtl;
