-- Debouncer: turns each push button into a clean one-clock pulse.
--
-- Every button is sampled once per (slow) clock, so contact bounce that is shorter than
-- the sampling period is never seen. A pulse is produced only on the 0 -> 1 transition
-- between two successive samples, so one physical press gives exactly one pulse however
-- long the button is held.

library ieee;
use ieee.std_logic_1164.all;

entity Debouncer is
    generic (
        WIDTH : natural := 5   -- number of buttons
    );
    port (
        clk       : in  std_logic;  -- the slow clock
        btn_in    : in  std_logic_vector(WIDTH-1 downto 0);
        btn_pulse : out std_logic_vector(WIDTH-1 downto 0)
    );
end entity Debouncer;

architecture rtl of Debouncer is
    signal btn_prev : std_logic_vector(WIDTH-1 downto 0) := (others => '0');
    signal btn_curr : std_logic_vector(WIDTH-1 downto 0) := (others => '0');
begin

    -- sample the buttons and remember the previous sample
    process(clk)
    begin
        if rising_edge(clk) then
            btn_prev <= btn_curr;
            btn_curr <= btn_in;
        end if;
    end process;

    -- one-clock pulse on the rising edge of each button
    btn_pulse <= btn_curr and (not btn_prev);

end architecture rtl;
