-- Self-checking tests for the clock divider and the debouncer on their own.

library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity tb_units is
end entity tb_units;

architecture sim of tb_units is

    constant CLK_PERIOD : time    := 10 ns;
    constant DIVISOR    : natural := 5;

    signal clk       : std_logic := '0';
    signal slow_clk  : std_logic;
    signal btn       : std_logic_vector(1 downto 0) := "00";
    signal pulse     : std_logic_vector(1 downto 0);
    signal pulse_cnt : natural range 0 to 1000 := 0;
    signal pulse1    : natural range 0 to 1000 := 0;
    signal done      : boolean := false;

begin

    clk <= not clk after CLK_PERIOD / 2 when not done;

    divider : entity work.Clock_Divider
        generic map (DIVISOR => DIVISOR)
        port map (clk_in => clk, clk_out => slow_clk);

    debounce : entity work.Debouncer
        generic map (WIDTH => 2)
        port map (clk => slow_clk, btn_in => btn, btn_pulse => pulse);

    count_pulses : process(slow_clk)
    begin
        if falling_edge(slow_clk) then
            if pulse(0) = '1' then pulse_cnt <= pulse_cnt + 1; end if;
            if pulse(1) = '1' then pulse1    <= pulse1 + 1;    end if;
        end if;
    end process;

    test : process
        variable failures : natural := 0;
        variable t0, t1, t2 : time;

        procedure check(condition : boolean; message : string) is
        begin
            if not condition then
                failures := failures + 1;
                report "FAIL: " & message severity error;
            end if;
        end procedure;
    begin
        -- Clock divider: the output period is 2 * DIVISOR input periods
        wait until rising_edge(slow_clk);
        t0 := now;
        wait until rising_edge(slow_clk);
        t1 := now;
        wait until rising_edge(slow_clk);
        t2 := now;
        check(t1 - t0 = 2 * DIVISOR * CLK_PERIOD, "slow clock period is 2 * DIVISOR input clocks");
        check(t2 - t1 = 2 * DIVISOR * CLK_PERIOD, "slow clock period is stable");

        -- Debouncer: a long press gives exactly one pulse
        wait until falling_edge(slow_clk);
        btn(0) <= '1';
        for i in 1 to 20 loop wait until falling_edge(slow_clk); end loop;
        btn(0) <= '0';
        for i in 1 to 4 loop wait until falling_edge(slow_clk); end loop;
        check(pulse_cnt = 1, "a long press gives one pulse");

        -- A press lasting a single slow-clock period gives one pulse
        btn(0) <= '1';
        wait until falling_edge(slow_clk);
        btn(0) <= '0';
        for i in 1 to 4 loop wait until falling_edge(slow_clk); end loop;
        check(pulse_cnt = 2, "a one-period press gives one pulse");

        -- A glitch that never spans a sampling edge is not seen
        wait until falling_edge(slow_clk);
        wait for CLK_PERIOD;
        btn(0) <= '1';
        wait for CLK_PERIOD;
        btn(0) <= '0';
        for i in 1 to 4 loop wait until falling_edge(slow_clk); end loop;
        check(pulse_cnt = 2, "a glitch between samples gives no pulse");

        -- Buttons are independent
        btn <= "10";
        for i in 1 to 3 loop wait until falling_edge(slow_clk); end loop;
        btn <= "00";
        for i in 1 to 4 loop wait until falling_edge(slow_clk); end loop;
        check(pulse1 = 1 and pulse_cnt = 2, "each button has its own pulse");

        done <= true;
        if failures = 0 then
            report "ALL TESTS PASSED";
            finish;
        else
            report "TESTS FAILED" severity failure;
        end if;
        wait;
    end process;

end architecture sim;
