-- Self-checking testbench for the whole design (button inputs in, LED outputs checked).
--
-- The slow clock is sped up with the CLK_DIVISOR and BLINK_TICKS generics so that a full set
-- of scenarios runs in a fraction of a second. Every check is an assertion; the run ends
-- with an error if any of them failed.

library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity tb_sequence_detector is
end entity tb_sequence_detector;

architecture sim of tb_sequence_detector is

    constant CLK_PERIOD  : time    := 10 ns;
    constant CLK_DIVISOR : natural := 2;                      -- slow clock = 4 clocks = 40 ns
    constant SLOW        : time    := 2 * CLK_DIVISOR * CLK_PERIOD;
    constant BLINK_TICKS : natural := 3;

    constant LEDS_OFF    : std_logic_vector(7 downto 0) := "00000000";
    constant LEDS_ON     : std_logic_vector(7 downto 0) := "11111111";
    constant LEDS_LOCKED : std_logic_vector(7 downto 0) := "10101010";

    signal clk  : std_logic := '0';
    signal btnc : std_logic := '0';
    signal btnu : std_logic := '0';
    signal btnd : std_logic := '0';
    signal btnl : std_logic := '0';
    signal btnr : std_logic := '0';
    signal led  : std_logic_vector(7 downto 0);

    signal finished : boolean := false;

begin

    clk <= not clk after CLK_PERIOD / 2 when not finished;

    dut : entity work.Sequence_Detector
        generic map (CLK_DIVISOR => CLK_DIVISOR, BLINK_TICKS => BLINK_TICKS)
        port map (clk => clk, btnc => btnc, btnd => btnd, btnl => btnl, btnr => btnr,
                  btnu => btnu, led => led);

    stimulus : process

        variable failures : natural := 0;
        variable checks   : natural := 0;

        procedure check(condition : boolean; message : string) is
        begin
            checks := checks + 1;
            if not condition then
                failures := failures + 1;
                report "FAIL: " & message severity error;
            end if;
        end procedure;

        procedure wait_slow(n : natural) is
        begin
            wait for n * SLOW;
        end procedure;

        -- Press one button for `hold` slow-clock periods, optionally with contact bounce
        -- (short glitches, shorter than one slow-clock period) at both edges, then release.
        procedure press(which : character; hold : natural := 3; bounce : boolean := false) is
            procedure drive(v : std_logic) is
            begin
                case which is
                    when 'C'    => btnc <= v;
                    when '1'    => btnu <= v;
                    when '2'    => btnd <= v;
                    when '3'    => btnl <= v;
                    when '4'    => btnr <= v;
                    when others => null;
                end case;
            end procedure;
        begin
            if bounce then
                for i in 1 to 2 loop
                    drive('1'); wait for CLK_PERIOD;
                    drive('0'); wait for CLK_PERIOD;
                end loop;
            end if;
            drive('1');
            wait for hold * SLOW;
            if bounce then
                for i in 1 to 2 loop
                    drive('0'); wait for CLK_PERIOD;
                    drive('1'); wait for CLK_PERIOD;
                end loop;
            end if;
            drive('0');
            wait_slow(3);                       -- gap between presses
        end procedure;

        -- Enter a string of symbols, for example "42231".
        procedure enter(symbols : string; hold : natural := 3; bounce : boolean := false) is
        begin
            for i in symbols'range loop
                press(symbols(i), hold, bounce);
            end loop;
            wait_slow(4);                       -- let the last symbol reach the outputs
        end procedure;

        procedure initialise is
        begin
            press('C');
            wait_slow(4);
        end procedure;

        -- LEDs must stay at `expected` for the next `cycles` slow-clock periods.
        procedure expect_steady(expected : std_logic_vector(7 downto 0); cycles : natural;
                                message : string) is
        begin
            for i in 1 to cycles loop
                check(led = expected, message);
                wait_slow(1);
            end loop;
        end procedure;

        -- LEDs must flash: both all-on and all-off seen, nothing else, over a few blink periods.
        procedure expect_flashing(message : string) is
            variable saw_on, saw_off, saw_other : boolean := false;
        begin
            for i in 1 to 6 * BLINK_TICKS loop
                if led = LEDS_ON then
                    saw_on := true;
                elsif led = LEDS_OFF then
                    saw_off := true;
                else
                    saw_other := true;
                end if;
                wait_slow(1);
            end loop;
            check(saw_on and saw_off and not saw_other, message);
        end procedure;

        procedure expect_locked(message : string) is
        begin
            expect_steady(LEDS_LOCKED, 6, message);
        end procedure;

        procedure expect_idle(message : string) is
        begin
            expect_steady(LEDS_OFF, 6, message);
        end procedure;

    begin
        wait_slow(5);

        -- 1. Power up: nothing lit, and pressing nothing changes nothing
        expect_idle("LEDs are off after power-up");

        -- 2. The sequence right after initialisation
        initialise;
        enter("42231");
        expect_flashing("4 2 2 3 1 makes the LEDs flash");

        -- 3. Once matched, further presses do not stop the flashing or cause a lock
        enter("1111111111");
        expect_flashing("further symbols after a match are ignored");

        -- 4. Initialise clears the match
        initialise;
        expect_idle("initialise clears the match");

        -- 5. The example from the requirements: the sequence completes exactly on the tenth symbol
        enter("2412342231");
        expect_flashing("2 4 1 2 3 4 2 2 3 1 matches on the tenth symbol");

        -- 6. Ten wrong symbols lock the system with the fixed pattern
        initialise;
        enter("1111111111");
        expect_locked("ten wrong symbols lock the LEDs at 10101010");

        -- 7. While locked, even the right sequence does nothing
        enter("42231");
        expect_locked("a locked system ignores new symbols");

        -- 8. Initialise unlocks, and the system works again
        initialise;
        expect_idle("initialise clears the lock");
        enter("42231");
        expect_flashing("sequence is found again after unlocking");

        -- 9. Nine wrong symbols do not lock yet
        initialise;
        enter("111111111");
        expect_idle("nine symbols do not lock");
        enter("3");
        expect_locked("the tenth wrong symbol locks");

        -- 10. A near miss: sequence ends one symbol too late
        initialise;
        enter("1111142231");
        expect_flashing("sequence ending on symbol ten still matches");
        initialise;
        enter("1111114223");
        enter("2");
        expect_locked("4 2 2 3 then 2 on the tenth symbol locks");

        -- 11. Overlapping starts: a repeated 4 must not lose the match
        initialise;
        enter("442231");
        expect_flashing("4 4 2 2 3 1 matches");
        initialise;
        enter("4442231");
        expect_flashing("4 4 4 2 2 3 1 matches");
        initialise;
        enter("42422231");
        expect_idle("4 2 4 2 2 2 3 1 does not match");     -- 4 2 2 2 breaks the sequence
        initialise;
        enter("424223" & "1");
        expect_flashing("4 2 4 2 2 3 1 matches");

        -- 12. A wrong sequence that looks close never matches and locks on the tenth symbol
        initialise;
        enter("422322231");
        expect_idle("nine symbols of 4 2 2 3 2 2 2 3 1 do not lock");
        enter("1");
        expect_locked("4 2 2 3 2 2 2 3 1 1 never matches and locks");

        -- 13. Initialise in the middle of a sequence restarts the count and the sequence
        initialise;
        enter("422");
        initialise;
        enter("31");
        expect_idle("3 1 after a mid-sequence initialise is not a match");
        enter("42231");
        expect_flashing("a full sequence after the mid-sequence initialise matches");

        -- 14. One press is one symbol, however long the button is held
        initialise;
        press('4', 30);
        press('2', 1);
        press('2', 12);
        press('3', 2);
        press('1', 40);
        wait_slow(4);
        expect_flashing("long and short presses each count as one symbol");

        -- 15. Contact bounce at both edges of each press counts once
        initialise;
        enter("42231", 3, true);
        expect_flashing("bouncing buttons still register one symbol per press");

        -- 16. Bounce must not create extra symbols that cause an early lock
        initialise;
        enter("111111111", 3, true);
        expect_idle("nine bouncing presses are nine symbols, not more");
        enter("1", 3, true);
        expect_locked("the tenth bouncing press locks");

        -- Summary
        report integer'image(checks) & " checks, " & integer'image(failures) & " failures";
        finished <= true;
        if failures = 0 then
            report "ALL TESTS PASSED";
            finish;
        else
            report "TESTS FAILED" severity failure;
        end if;
        wait;
    end process;

end architecture sim;
