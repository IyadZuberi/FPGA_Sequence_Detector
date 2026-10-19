-- Clock_Divider: turns the 100 MHz board clock into a slow clock that suits button presses.
--
-- The output toggles every DIVISOR input cycles, so
--   f_out = f_in / (2 * DIVISOR)
-- With the 100 MHz clock of the Nexys Video and DIVISOR = 500_000 this gives 100 Hz
-- (a 10 ms period).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Clock_Divider is
    generic (
        DIVISOR : natural := 500000   -- input cycles per half period of the output (1 to 2**19)
    );
    port (
        clk_in  : in  std_logic;
        clk_out : out std_logic
    );
end entity Clock_Divider;

architecture rtl of Clock_Divider is
    signal counter : unsigned(18 downto 0) := (others => '0');
    signal clk_reg : std_logic := '0';
begin
    assert DIVISOR >= 1 and DIVISOR <= 2**19
        report "Clock_Divider: DIVISOR must be between 1 and 2**19" severity failure;

    process(clk_in)
    begin
        if rising_edge(clk_in) then
            if counter = DIVISOR - 1 then
                counter <= (others => '0');
                clk_reg <= not clk_reg;  -- toggle output
            else
                counter <= counter + 1;
            end if;
        end if;
    end process;

    clk_out <= clk_reg;
end architecture rtl;
