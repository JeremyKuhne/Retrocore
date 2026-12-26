# The Apple IIc's firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2cFirmware.asm` and its folder: the firmware of the first Apple IIc ROM,
`$C100`-`$CFFF`. It is written by the SDK from the ROM's bytes, with the names of Apple's own listing (IICREF84, the
listing in the *Apple IIc Reference Manual*, volume 2), which each name's `Also:` line gives. `SystemSourceTests` checks
it by SHA-256, and against the dump when it is there. The Monitor of the same ROM is
[`Monitor.asm`](Monitor.md) with `MONITOR` 3.

## Decisions

- N1. `ROM_VERSION` is the byte at `$FBBF`, as in the Monitor. Only `$FF`, the first ROM's, is written, and the source
  refuses the others.
- N2. The files follow the ROM's addresses, so a scope that Apple put in several places, such as `Serial`, is continued
  from file to file.
- N3. What the Monitor and the firmware both use is in `Apple2cMemory.asm`. The Monitor's equates for the firmware's
  entries take their documentation from here (`Inherit:`), and the firmware's equates for the Monitor's take theirs from
  the Monitor, where the IIe's has the same routine.
- N4. The serial routines have the port in X as the high byte of its ROM page, `$C1` or `$C2`, so the equates of the
  screen holes are `$C0` lower than the holes. The chips' registers have Y, `$A0` or `$B0`, and are `$A0` lower.
- N5. Two routines of the listing are named for what else they do: `Scroll::Overflow` is an `rts` whose opcode sets the
  overflow flag for `bit`, and `Serial::ChipIndex` is two bytes of an instruction in `Serial::ServicePort`.

## Found in the code

- The ROM has `$34` at `$C84C` and `$C9A9`, two bytes between routines that nothing reaches. The listing has `$00` there.
  The byte at `$CFFF` is `$67`, which nothing reads either.
- Two paths are joined in many places by the opcode of a branch that is never taken, or of an `ldy`, whose operand is the
  other path's first instruction.
- `EscapeControls` is 9 bytes long, and goes on in the first 11 of `ControlCharacters`. Control-D and Control-E are there
  without bit 7, so only an escape sequence turns the control characters off and on: a program can't print them.
- What the reset with both Apple keys runs in this ROM, `SelfTest`, tests nothing: it writes to memory under each setting of
  the switches, for ever. It never turns on writes to the language card's RAM, as it writes the switches where only reads
  do that.
- `IN#5` gives a program's `INPUT` the names of three people as if they were typed, kept as codes in `Names::NameCodes`.
- The entries at `$C500` and `$C700` start with `$FF`, which does nothing on the 65C02 that the ROM was written for. On
  Rockwell's, which Retrocore's IIc has, it is a `bbs7` that takes the next two bytes as its operands, so `IN#5` and
  `PR#7` don't work in the emulator yet.
- The serial ports' status for Pascal looks at whether the other end is ready, but by a mistake in the test that never
  changes the answer.
- `SwitchRomIn` does not see whether the language card's RAM could be written, so `RestoreLanguageCard` leaves writes on.
- In the video firmware's status for Pascal, the screen is always ready.
