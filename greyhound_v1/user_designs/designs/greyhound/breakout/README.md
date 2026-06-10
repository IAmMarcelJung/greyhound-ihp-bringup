# Breakout

Autonomous Breakout demo with optional paddle control via two buttons.
Ported from [fpga4fun.com](https://www.fpga4fun.com/breakout.html).

## Build

```
make
```

Outputs `breakout.hex` / `breakout.bit`.

## Upload

Copy `breakout.bit` to the board and run `upload_bitstream("bitstreams/breakout.bit")` from the MicroPython REPL.

## Button wiring

| Function    | PCF name  | Pad      | Shared header pin  |
|-------------|-----------|----------|--------------------|
| Left        | `gpio[0]` | X0Y14/B  | 7-seg connector seg A |
| Right       | `gpio[1]` | X0Y14/A  | 7-seg connector seg B |

Buttons are **active-low**: connect each pad to GND via a momentary switch.
The paddle starts centred and moves 4 px per ~20 ms tick while a button is held.

Without buttons the ball bounces autonomously (paddle is off-screen until first button press resets its position to centre).

## Files

| File | Purpose |
|------|---------|
| `breakout.v` | FABulous top: clocks, reset, button input, paddle logic |
| `breakout_videogen.v` | VGA timing, ball/paddle physics |
| `breakout_playfield.v` | Brick wall via `IHP_SRAM_1024x32` |
| `debouncer.sv` | Parameterised stable-count debouncer |
| `../tiny_shader/synchronizer.sv` | Shared 2-FF metastability synchroniser |
