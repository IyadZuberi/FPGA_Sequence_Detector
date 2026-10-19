-- Sequence_Detector: top level for the Nexys Video board.
--
-- Five push buttons are the only inputs:
--   BTNC  initialise (clears a match or a lock and starts a new attempt)
--   BTNU  symbol 1     BTND  symbol 2     BTNL  symbol 3     BTNR  symbol 4
-- The sequence 4 2 2 3 1 has to appear within the first ten symbols after initialisation.
--   match -> all eight LEDs flash at about 1 Hz
--   lock  -> the LEDs show the fixed pattern 10101010 until BTNC is pressed
--   else  -> LEDs off
--
-- Everything except the clock divider runs on the 100 Hz slow clock.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Sequence_Detector is
    generic (
        -- Defaults are the values used on the board. The testbenches override them so that
        -- the whole design can be simulated in a short time.
        CLK_DIVISOR : natural := 500000;  -- 100 MHz / (2 * 500_000) = 100 Hz slow clock
        BLINK_TICKS : natural := 50       -- slow-clock cycles per LED toggle: 50 * 10 ms = 0.5 s
    );
    port (
        clk  : in  std_logic;
        btnc : in  std_logic;  -- centre: init
        btnd : in  std_logic;  -- down: symbol 2
        btnl : in  std_logic;  -- left: symbol 3
        btnr : in  std_logic;  -- right: symbol 4
        btnu : in  std_logic;  -- up: symbol 1
        led  : out std_logic_vector(7 downto 0)
    );
end entity Sequence_Detector;

architecture rtl of Sequence_Detector is

    --------------------------------------------------------------------
    -- Component declarations
    --------------------------------------------------------------------
    component Clock_Divider is
        generic (
            DIVISOR : natural := 500000
        );
        port (
            clk_in  : in  std_logic;
            clk_out : out std_logic
        );
    end component;

    component Debouncer is
        generic (
            WIDTH : natural := 5
        );
        port (
            clk       : in  std_logic;
            btn_in    : in  std_logic_vector(WIDTH-1 downto 0);
            btn_pulse : out std_logic_vector(WIDTH-1 downto 0)
        );
    end component;

    component Sequence_FSM is
        port (
            clk          : in  std_logic;
            reset        : in  std_logic;
            symbol_valid : in  std_logic;
            symbol       : in  std_logic_vector(2 downto 0);
            match_found  : out std_logic;
            locked       : out std_logic
        );
    end component;

    --------------------------------------------------------------------
    -- Internal signals
    --------------------------------------------------------------------
    signal slow_clk   : std_logic;

    -- Button vectors: 0=C, 1=U, 2=D, 3=L, 4=R
    signal btn_raw    : std_logic_vector(4 downto 0);
    signal btn_pulse  : std_logic_vector(4 downto 0);

    signal init_pulse : std_logic;
    signal u_pulse    : std_logic;
    signal d_pulse    : std_logic;
    signal l_pulse    : std_logic;
    signal r_pulse    : std_logic;

    -- Symbol encoding
    signal symbol       : std_logic_vector(2 downto 0) := (others => '0');
    signal symbol_valid : std_logic := '0';

    -- FSM outputs
    signal match_found  : std_logic;
    signal locked       : std_logic;

    -- LED blink: toggles every BLINK_TICKS slow-clock cycles while a match is shown
    signal blink        : std_logic := '0';
    signal blink_count  : integer range 0 to BLINK_TICKS-1 := 0;

    signal led_reg      : std_logic_vector(7 downto 0) := (others => '0');

begin

    --------------------------------------------------------------------
    -- Clock divider
    --------------------------------------------------------------------
    u_clkdiv : Clock_Divider
        generic map (
            DIVISOR => CLK_DIVISOR
        )
        port map (
            clk_in  => clk,
            clk_out => slow_clk
        );

    --------------------------------------------------------------------
    -- Bundle buttons into a vector
    --------------------------------------------------------------------
    btn_raw(0) <= btnc;
    btn_raw(1) <= btnu;
    btn_raw(2) <= btnd;
    btn_raw(3) <= btnl;
    btn_raw(4) <= btnr;

    --------------------------------------------------------------------
    -- Debouncer: one module for all 5 buttons
    --------------------------------------------------------------------
    u_debounce : Debouncer
        generic map (
            WIDTH => 5
        )
        port map (
            clk       => slow_clk,
            btn_in    => btn_raw,
            btn_pulse => btn_pulse
        );

    init_pulse <= btn_pulse(0);
    u_pulse    <= btn_pulse(1);
    d_pulse    <= btn_pulse(2);
    l_pulse    <= btn_pulse(3);
    r_pulse    <= btn_pulse(4);

    --------------------------------------------------------------------
    -- Symbol encoder: U=1, D=2, L=3, R=4
    --------------------------------------------------------------------
    symbol_valid <= '1' when (u_pulse = '1' or d_pulse = '1' or
                              l_pulse = '1' or r_pulse = '1') else '0';

    symbol <= "001" when u_pulse = '1' else -- 1
              "010" when d_pulse = '1' else -- 2
              "011" when l_pulse = '1' else -- 3
              "100" when r_pulse = '1' else -- 4
              "000";

    --------------------------------------------------------------------
    -- FSM instance
    --------------------------------------------------------------------
    u_fsm : Sequence_FSM
        port map (
            clk          => slow_clk,
            reset        => init_pulse,
            symbol_valid => symbol_valid,
            symbol       => symbol,
            match_found  => match_found,
            locked       => locked
        );

    --------------------------------------------------------------------
    -- Blink logic: only runs while a match is shown (not for a lock)
    --------------------------------------------------------------------
    process(slow_clk)
    begin
        if rising_edge(slow_clk) then
            if (match_found = '1') and (locked = '0') then
                if blink_count = BLINK_TICKS - 1 then
                    blink_count <= 0;
                    blink       <= not blink;
                else
                    blink_count <= blink_count + 1;
                end if;
            else
                blink_count <= 0;
                blink       <= '0';
            end if;
        end if;
    end process;

    --------------------------------------------------------------------
    -- LED output patterns
    --------------------------------------------------------------------
    process(match_found, locked, blink)
    begin
        if locked = '1' then
            led_reg <= "10101010";              -- locked: on, off, on, off, ...

        elsif match_found = '1' then
            if blink = '1' then                 -- match: all LEDs flash
                led_reg <= (others => '1');
            else
                led_reg <= (others => '0');
            end if;

        else
            led_reg <= (others => '0');         -- otherwise all LEDs off
        end if;
    end process;

    led <= led_reg;

end architecture rtl;
