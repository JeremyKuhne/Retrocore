# ColecoVision

[`ColecoVisionMachine`](../src/Retrocore.Machines.Coleco/ColecoVisionMachine.cs) runs the Z80, OS7, video, sound and
two controllers. Its cartridge is at `$8000-$FFFF`. Standard ROMs up to 32 KB, MegaCart banked ROMs and X-in-1
multicarts are ROM-only: they can be inserted, replaced or ejected in VS Code's Drives view, and in Desktop's Machine pane while the machine is off.
A change says **reset to start**; it does not reset silently or write the image back.

A launch's `cartridge` can be one `.col`, `.rom` or `.bin` file, or an ordered list of files put together as MAME's
software list splits them. A split-file mount is launch-only: the slot says so and offers no live Insert or Eject.
Restart with another launch configuration to change it. A single-file mount keeps its path and hash for stale-target
checks; a failed candidate leaves the old cartridge in place.

A debugger program loaded at `$8000` is an in-memory overlay, distinct from an image. Replacing or ejecting it asks to
discard that overlay for its mount generation. It is never described as a saved image. The existing debugger refusal
to load a program over a bank-switching cartridge remains.

The shared [cartridge contract](CartridgeSlots.md) describes the DAP fields and reset policy. The
[Coleco Adam](ColecoAdam.md) plays the same cartridges. [The backlog](backlog/ColecoAdam.md) has what is left of both.

## The machine

- **The Z80** runs at 3.579545 MHz. The VDP's interrupt is its NMI. Each opcode fetch gets one wait clock, and an output
  to the sound chip lasts 32 T-states in all, both as MAME has them. The ADAM Technical Reference Manual describes WAIT
  stretching opcode fetches; the schematics were not read. The NMI's and INT's responses get no wait.
- **Memory:** OS7 at `$0000`, 1 KB of RAM at `$6000`, mirrored to `$7FFF`, and the cartridge at `$8000`. OS7 comes
  from [the ROM library](Roms.md): from your own places, or the SDK's build of
  [`Os7.asm`](../src/Retrocore.Machines.Coleco/Roms/Os7.asm), or by
  [the older rule](ColecoAdam.md) from MAME's `coleco` dump (`colecop` for PAL). Where the source isn't there, the debugger uses
  [its symbol file](ColecoAdam.md#roms-with-symbols-and-no-source).
- **The VDP** is a TMS9928A, or a TMS9929A with `video` `pal`. It draws a line at a time, as MAME's does, with MAME's
  mixes of the undocumented modes. A program that writes to it too fast loses nothing, as in MAME, where a real chip
  would.
- **Color TV** (`"screen": "tv"`), without `video` `pal`, is a television's picture instead of **Color**'s sharp one:
  colors run into their neighbors, and fine detail has false colors. A line of the VDP's is 228 cycles of the color
  subcarrier (342 dots of 1½ to a cycle, as the TMS9918A data manual's table 3-3 and section 3.6 have it), so the false
  colors stand still. Three dots are two cycles, so a pattern that repeats every three has the strongest. Which colors they
  are is assumed, a subcarrier that peaks at a line's first dot, as no document found gives it. The strength is the TMS9918A's,
  whose burst the manual gives as 0.40 of black to white, the standard size. There is no **Color composite**, as no pattern
  that repeats every cycle can be drawn. The picture hasn't been checked against a real set. The [Adam](ColecoAdam.md), the
  [TI-99/4A](Ti99.md) and the [MSX](Msx.md) have the same choice.
- **The sound chip** is an SN76489A, which `Sn76489` serves as it is: the A has the same noise two shifts later after
  each restart, and the opposite output polarity.
- **Bank-switched cartridges** are picked by size. Over 32 KB is a MegaCart (16 KB banks, the last fixed at `$8000`, a
  read of `$FFC0`-`$FFFF` choosing the bank at `$C000`), and 1 or 2 MB an X-in-1 (32 KB games, the last at reset). The
  debugger's reads don't switch banks.
- **The Super Game Module** (`superGameModule`) adds an AY-3-8910 on ports `$50`-`$52`, 24 KB of RAM over
  `$2000`-`$7FFF` by port `$53` and 8 KB over OS7 by port `$7F`.
- **The controllers** have their keypads, joysticks, the Super Action Controller's four buttons and the spinners. The
  Roller Controller's ball (`rollerController`) is port 1's spinner for X and port 2's for Y. A spinner pulses every
  `500 / |speed|` ms, in MAME's dial units, and holds INT for 11 µs.

## How it is checked

`ColecoVisionOracleTests` match MAME 0.289 instruction for instruction, with T-states and registers, through OS7's first
half second and Frogger's first second, and dot for dot on OS7's and Smurf Rescue's screens ten seconds in and an
X-in-1's menu; the PAL machine is checked against `colecop`. MAME's screen runs at 5,369,317 Hz, the VDP's clock halved
in whole hertz, so its frames drift against the Z80 and after 79 frames it takes an NMI one `HALT` later.
