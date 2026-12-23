# The Apple IIgs 80-column firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFirmware.asm` and its folder: `$C300`-`$C3FF` and `$C800`-`$CFFF` of
ROM bank `$FF`, for ROM 00, 01 and 03 (`ROM_VERSION`). It is written by the SDK from the ROMs' bytes, starting from the
SDK's source of the enhanced IIe's firmware; no Apple listing of the IIgs's is known. Each build is checked by
`Apple2gsSourceTests` (SHA-256 of the two parts, and against the dumps when they are there).

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapters 3 and 4, for what the firmware does; the *Apple IIGS
Toolbox Reference* for the Event Manager's calls; IIETRM85's listing, through the IIe's source, for what kept its place.

## Decisions

- F1. Same job, same name: a routine or label that kept its job has the IIe source's name, with that name's `Also:`
  citations, though its address or its code may differ. The IIe's names with no known
  source (`UNKN`) are left out here.
- F2. The equates of page zero that both IIgs sources need are in `Apple2gsMonitor.asm`'s root, because the IIe's
  `FirmwareEquates.asm`, which this source includes, has them too. The rest is in `Apple2gsMonitor/Equates.asm`, which
  both include.
- F3. Most of the functions that the Monitor calls through `CallFirmware` are lower in the bank, where only ROM 01's
  first part has a source ([its log](Apple2gsFunctions.md)), so a comment that says what one does with a routine says
  so without a link. Six are routines here:
  `CharacterIo::Output`, `CursorLeft`, `CursorToLineEnd` and, while the firmware is on for BASIC, `Control::ScrollUp`,
  `Control::ClearToEndOfLine` and `Control::ClearToEndOfWindow`.

## Found in the code

- `CopyMonitorToRam` tests and writes page zero's `$06` where the IIe's tests and writes `ModelId` (`$FBB3`): the same
  instructions with a page zero address. So `PR#3` with the language card's RAM switched in copies the Monitor there
  unless `$06` holds 6, changes `$06`, and always leaves the RAM enabled for writing.
- `WaitWithCursor` keeps its flags for its caller in the byte of the stack it pushed for them, because the speed
  register's bits have to be put back after they are set.
- `Screen::ReadAtCursor` falls into `ReadCharacter` by the opcode of a page zero `lda`, whose address is
  `ReadCharacter`'s first instruction.
- ROM 03 differs from the others in 16 bytes, all addresses in bank `$E1`: the firmware's state there is one byte higher
  (15 of them), and the cursor's flash rate one byte lower.
