# The Apple IIgs Monitor: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMonitor.asm` and its folder: `$F800`-`$FFFF` of ROM bank `$FF`, for
ROM 00, 01 and 03 (`ROM_VERSION`). It is written by the SDK from the ROMs' bytes; no Apple listing of it is known. Each
build is checked by `Apple2gsSourceTests` (SHA-256 of the 2 KB, and against the dumps when they are there).

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 3 and appendix C, for what the entries and commands
do; the IIe Monitor's source for what kept its place.

## Decisions

- G1. `Monitor/LowRes.asm` is byte-identical in the IIgs, so both Monitors include it. Its link to the disassembler
  names the IIe's module (`<Monitor:Disassembler::Decode>`), since the IIgs's disassembler is in the firmware.
- G2. Same job, same name: a routine that kept its job has the IIe Monitor's name, with that name's `Also:` citations,
  though its address or its code may differ, and IIGSFR87 when appendix C lists it. A name that only appendix C has
  cites it alone.
- G3. The numbers a routine passes to the firmware in Y are `FIRMWARE_*` constants in `FirmwareFunctions.asm`, each with
  what the function does. ROM 00 numbers a few of them differently.
- G4. The commands from `FindPattern` to `NativeMode` (`CallTool` in ROM 00) are each one `iny`, and fall through to the
  end: the count is the function's number less `$80`. `.assert`s tie the ends to their numbers.
- G5. Addresses outside the 2 KB are equates in `Apple2gsMonitor/Equates.asm`, by ROM, until those parts have sources.

## Found in the code

- Bytes that nothing reaches are kept as `; Unused.`, among them `$FFD0`'s `$EF` and the word at `$FFF6` that differs in
  each ROM, where the 65C816 has no vector.
- `$FC9C`, `$F88E` and, in ROM 01, `ToggleTextPage2Copy` skip an instruction by a branch opcode that is never taken,
  whose displacement is the instruction.
- The L command that the reference drops (`$FE5E`) runs the V command's function.
- `$FB21` (PREAD4), which the reference says checks that a paddle's timer has run out, waits until it runs instead. With
  a paddle connected and its timer run out, it never returns.
- `StoreInputCharacter` turns the Delete key into a backspace, but after Control-^ in 40 columns it keeps it, so that
  Delete gives back the firmware's own cursor.
