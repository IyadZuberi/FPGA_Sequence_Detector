# Design notes

## State machine
The detector is a Moore-style machine: the LEDs depend only on the registered `match_found` and `locked` flags, never directly on a button, so they cannot glitch when a button bounces.

```mermaid
stateDiagram-v2
    [*] --> S_IDLE
    S_IDLE --> S_4: 4
    S_4 --> S_42: 2
    S_4 --> S_4: 4
    S_42 --> S_422: 2
    S_422 --> S_4223: 3
    S_4223 --> S_MATCH: 1
    S_IDLE --> S_IDLE: other
    S_4 --> S_IDLE: other
    S_42 --> S_IDLE: other
    S_422 --> S_IDLE: other
    S_4223 --> S_IDLE: other
    S_MATCH --> S_MATCH: any
    S_LOCKED --> S_LOCKED: any
```

Any symbol that does not continue the sequence goes back to `S_IDLE`, except a `4`, which is also the first symbol of the sequence and goes to `S_4`. Because 4 is the only symbol that can start the sequence, this is enough to find it anywhere in the ten symbols, including after a false start such as `4 2 4 2 2 3 1`.

A separate counter counts valid symbols up to ten. If the tenth symbol arrives and the next state is not `S_MATCH`, `locked` is set. If the tenth symbol completes the sequence, the match wins, so `2 4 1 2 3 4 2 2 3 1` flashes the LEDs rather than locking.

`match_found` and `locked` are held in registers. Once either is set the machine stays in `S_MATCH` or `S_LOCKED` until the initialisation pulse clears both flags and the counter.

## Signals

| Block | Clock | Notes |
|---|---|---|
| Clock_Divider | 100 MHz | 19-bit counter, toggles the output every `DIVISOR` = 500 000 cycles, so 100 MHz / (2 x 500 000) = 100 Hz |
| Debouncer | 100 Hz | `btn_curr` and `btn_prev` registers; pulse = `btn_curr and not btn_prev` |
| Sequence_FSM | 100 Hz | state, symbol counter, match and lock flags |
| LED blink | 100 Hz | counts 50 slow cycles per toggle (0.5 s), so the LEDs flash at 1 Hz |

Symbol codes (3 bits): up = `001` (1), down = `010` (2), left = `011` (3), right = `100` (4). The centre button never forms a symbol; it only initialises.

## Why these choices
- **Sampling debouncer.** A common approach is to accept a button only after it has stayed pressed for a set number of cycles. Sampling at 100 Hz does the same job with very little logic: bounce lasts a few milliseconds, well under the 10 ms sampling period, so it never produces extra pulses. One module handles all five buttons.
- **Edge detection.** The FSM sees one pulse per press, not a level, so holding a button cannot count as several symbols and there is no timing the user has to hit.
- **Slow clock for the user logic.** The FSM and LED logic run at 100 Hz so a symbol, a lock and the flashing all happen at human speed, and the testbenches can speed the whole design up by changing one generic.
- **100 Hz, not 10 Hz.** A 10 Hz slow clock was tried first: the LEDs were easy to follow but presses were sometimes missed and the response felt sluggish. 100 Hz samples fast enough to catch every press, and a separate counter divides it down to a 1 Hz flash.
- **One module, one job.** Timing, input conditioning, decision and display are separate entities, which is what made it possible to test the divider and debouncer on their own.

## Verification
### Simulation in Vivado
The design was simulated in Vivado before it was programmed. Each run starts with the centre button, then enters symbols.

| Case | Result |
|---|---|
| `4 2 2 3 1` right after initialise | `match_found` goes high after the fifth symbol and the LEDs flash |
| `1 3 1 4 2 4 2 2 3 1` (sequence ends on the tenth symbol) | the match wins over the lock: `match_found` high, `locked` low |
| Ten wrong symbols | `locked` goes high on the tenth and `led` is `aa` |
| Lock, initialise, then `4 2 2 3 1` | `led` returns to `00` after initialise, then the match is found |

![Sequence completing on the tenth symbol](images/vivado_sim_tenth.png)

![Lock, initialise, then a correct sequence](images/vivado_sim_recovery.png)

### Self-checking testbenches
Both testbenches in `sim/` are self-checking and exit with an error if any check fails. The tests were checked by breaking the design on purpose (wrong lock count, a symbol not checked, a repeated 4 sent to the wrong state, the debouncer's edge detection removed) and confirming that the run fails each time. These plots come from the main testbench; its slow clock is much faster than the board's so a whole attempt fits on screen.

![Testbench: matching 4 2 2 3 1](images/wave_match.png)

![Testbench: locking after ten symbols](images/wave_lock.png)

### Implementation
Synthesised and implemented in Vivado 2018.2 for the XC7A200T-1 with the 100 MHz clock constraint: 42 LUTs, 46 flip-flops and 5.786 ns of setup slack.

### Power
Vivado estimated 0.136 W on-chip: 0.134 W (99%) is device static power and 0.001 W (1%) is dynamic. Of the dynamic part the clock network takes 73%, signals 10%, logic 9% and I/O 8%. The design is only 46 flip-flops with a clock network that toggles at 100 MHz, so the clock dominates and everything else is tiny. The junction temperature is 25.4 °C with 59.6 °C of thermal margin. The confidence level is reported as low because no switching-activity file was given, so Vivado assumed default switching activity.

### On the board
Programmed onto the Nexys Video and exercised with the buttons. The match flashing and the `10101010` lock pattern are shown in the photos in the README.

## Ideas for taking it further
- Add a second flip-flop on each button input so the asynchronous button signal is fully synchronised before it is sampled.
- Replace the generated 100 Hz clock with a clock-enable pulse on the 100 MHz clock so the whole design is in one clock domain.
- Make the sequence and the symbol limit generics, so one design can detect different codes.
