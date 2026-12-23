# The Apple IIgs firmware's functions: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFunctions.asm` and its folder: `$9F88`-`$AACF` of ROM 01's bank
`$FF`, the first part of what the Monitor and the 80-column firmware have `CallFirmware` do. It is written by the SDK from
the ROM's bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the dump when it
is there.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 3 for what the commands do and appendix D for the
vectors in bank `$E1`; the *Apple IIGS Toolbox Reference* for the Toolbox's calls; the *Apple IIGS Hardware Reference*
for the registers.

## Decisions

- N1. ROM 01 only. ROM 00 and ROM 03 have this code at other addresses and with other functions, so each would need its
  own conditions in most routines; the root refuses them.
- N2. The source assembles in bank `$00`, as the Monitor's does, so that the editor assembles it as it is. The addresses
  that need their bank add `FIRMWARE_BANK`, and the debugger maps the module in bank `$FF` alone.
- N3. A name for code or memory outside the source is an equate in `Equates.asm`: with `Inherit:` for what the Monitor's
  and the 80-column firmware's sources document, and with its address and what this code does with it for the rest.
  Those become labels as the source grows.
- N4. `CallCharacterOut`, `CallScreenOut` and `CallResetScreen` keep the names that the Monitor's source gives them. The
  Monitor's equates of them moved to `Apple2gsMonitor/FunctionEntries.asm`, which this source leaves out.

## Found in the code

- `ShowFatalError` prints its caller's message with the carry clear and its own with it set, as IIGSFR87 says of the
  vector at `$E1001C`.
- Control-N with both Apple keys down at **Check startup device!** shows the names of the people who made the machine.
- `SetTime` sets the clock with the last six numbers when seven are typed, and leaves the first on the stack.
- `=T` writes the time's text over the registers that a BRK saved, the stack pointer among them, so `R` after it starts
  the program with a wrong stack.
- `Go` runs a program that returns with `rts` over a stub on its stack: `clc`, `xce` and a `jml` to `ProgramReturn`.
- `PowerUp` starts the Toolbox again, without end, for as long as it reports an error.
