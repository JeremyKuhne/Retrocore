# The Apple IIgs's Toolbox in bank $FE: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolbox.asm` and its folder: all of ROM 01's bank `$FE`. It has the
Tool Locator, QuickDraw II, the Desk Manager, the Event Manager and the Miscellaneous, Integer Math, SANE and Text tool
sets. The Memory Manager, the sound tools and the Apple Desktop Bus tools are in bank `$FF`. It is written by the SDK
from the ROM's bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the dump
when it is there. `Apple2gsToolboxTests` calls functions of each set on the three ROMs.

Documents: the *Apple IIgs Toolbox Reference*, volumes 1 to 3, called the guide here, for the functions, their
parameters, errors and records; the *Apple Numerics Manual*, second edition (1988), for SANE.

## Decisions

- N1. ROM 01 only, as `Apple2gsAdb.asm`. The root refuses the other ROMs, which have other revisions of the code.
- N2. A function has the guide's name. Other routines have Retrocore's.
- N3. A function's parameters are constants of its procedure, as their offsets on the stack or in the direct page that
  it makes of its stack frame. In QuickDraw II, which has a direct page of its own, an operand adds the bytes that the
  code has pushed since: `lda NewPort + 2,s`.
- N4. The routines that copy and shift the words of an image have a place to start for each count of words. `.repeat`
  makes the code between them where it is the same.

## Found in the code

The ROMs in brackets are those seen to do it when the call was run, most of them in `Apple2gsToolboxTests`, and the
others do what the documents say. The rest is from reading ROM 01's code.

The Tool Locator:

- The errors of `GetFuncPtr` for a tool set or a function that is not there are `$0011` and `$0012`, the first in
  `SetWAP` too, where the guide has `$0001` and `$0002` (ROMs 00 and 01). ROM 03 gives `$0111` and `$0112`. `GetTSPtr`
  and `GetWAP` do not check the number and give what is past the table (all).
- `SetTSPtr`, when it has made the tables larger, copies function pointers from past the end of the old one.
- The user's table has the count 1 at the start, not 0. Without the memory for a table, `TLBootInit` gives what is in X
  as the error, not the Memory Manager's.

The Text tools:

- An empty string gives the call's number as an error, such as `$1C0C`: `WriteString` and `TextWriteBlock` in ROMs 01
  and 03, and `WriteCString` in ROM 01.
- `InitTextDev` and `CtlTextDev` with a device that does not exist do not return (ROMs 00 and 01): the first leaves a
  word on the stack, and the second has 8-bit index registers where it needs 16-bit ones. `CtlTextDev` does the same for
  a device with BASIC's entries. ROM 03 gives the guide's `$0C01`, but its `CtlTextDev` leaves 2 of its 4 bytes on the
  stack.
- `TextReadBlock` with the count 0 reads 65,536 characters.
- `PutCharacter` and `GetCharacter`, which all the reading and writing goes through, lose the carry of the device's
  driver, so its errors do not reach the program.
- `InitTextDev` for a program's routine as the error output puts 0 in the hook of the normal output.
- `WriteLine` adds a line feed only for a device with Pascal's entries.

The Integer Math tools:

- `Long2Dec` ends its digits when a quotient on the way is a multiple of `$01000000`: 167,772,160 gives `0` (ROMs 00 and
  01).
- `FixRatio` with the divisor 0 gives the high word `$7FFF` for either sign and does not set the low word (all).
- `Int2Hex` and `Long2Hex` take the low byte of the text's length (all).
- `Dec2Int` and `Dec2Long` take a text of spaces alone without an error.

The Miscellaneous tools:

- `UnPackBytes` checks the room for a packet of four bytes that repeat as if it were half as long, so it writes past the
  end of the caller's buffer, and its count becomes negative (all).
- `PackBytes` finds no four bytes that repeat while 32,776 bytes or more are left. The size 0 counts as 65,536, so it
  packs memory until the room is full (all).
- `Munger` leaves the result as the caller pushed it after a replacement. It changes the word with the pad character.
  Without new bytes it moves the pointer by their size, where the guide has the size of the bytes that it found (all).
  With an odd count of pad characters, the first at the end of a bank, it raises the wrong byte of the address.
- `SetHeartBeat` gives `$0005` for a damaged list, without the tool set's number (all). `DelHeartBeat` gives `$0305`.
- `GetNewID` in ROM 00 goes on from the last ID that it made, with that one's own bits (ROM 00).
- `GetNewID` with one ID in the table does not compare it, so it can give the same one again.
- `MTBootInit` without memory for its table calls `SysFailMgr` with the error 0 and a message at `$000025`.
- `WriteBRam` returns without an error whatever the clock says.
- `WriteTimeHex` checks the day only.
- `SysFailMgr` looks at the low word of the message's address twice, so a message at the start of a bank counts as none.
- `IntSource` with 0 turns the interrupt of vertical blanking on as well (ROMs 01 and 03).
- `GetAddr` has the numbers 0 to 4, which the guide calls reserved.

The Desk Manager:

- `InstallCDA` uses eight bytes of the caller's direct page, from `$3C` on (ROMs 00 and 01). It takes 13 accessories,
  with the ROM's Alternate Display Mode, and for one more gives the call's number `$0F05` as the error, where its code
  has `$0501` (ROMs 00 and 01).
- `ShowAccessories`, when the system is busy, ends with `plb` where it needs `plp`.
- `RestAll` puts the text pages back with the data bank `$E1` where the code needs `$E0`, so the kept bytes of the
  mouse's slot in the screen's holes are lost.
- After an accessory has run, `ChooseCDA` returns with the data bank `$E0`.

The Event Manager:

- With a full queue `PostEvent` loses the oldest event (all). ROM 00 does not check the kind of the event (ROM 00).
- `TickCount` with a journal writes four bytes to the caller's direct page, from `$14` on.

SANE:

- The scanners and the formatter have the opwords 0 for a Pascal string, 1 for the way to a string and 2 for a C string.
  The manual's Table D-24 has 2, 3 and 4, which all read a C string here, and says that the high byte is ignored, which
  it is not (all).
- The NaN of a comp's NaN has the code 22, where the manual has 20 (ROMs 00 and 01). A decimal record for a NaN with the
  code 0 makes one with 23, where the manual has 21.
- A comes back with the word at `$38` of the caller's direct page, not 0 (ROMs 01 and 03). Carry is clear.
- The end of an operation does not use what the halt handler returns in A, as the manual has it, but the word with the
  pending exceptions. The exceptions that `FSETXCP` makes are not there, so with a halt they are lost.
- The scanner of a C string adds an index over 255 to the address without a carry into the bank.

QuickDraw II:

- `OpenRgn` with a region open gives `$4031`, where the guide has `$0430`, and `CloseRgn` without one gives no error of
  its own, where the guide has `$0431` (ROMs 00 and 01).
- `OpenPort` without memory for its regions leaves bytes on the stack, so it does not come back. The first region stays
  behind when there is no room for the second.
- `Random` loses a carry into the high word of its seed, which is then 65,536 too low (all).
- `QDStartUp` clears two of its three pages. ROM 03's calls the operating system at `$E100A8`, so it needs one.
- `GetAddress` does not check its number (all), nor `GetPixel` the place. The calls that map a point or a rectangle
  divide by the source's size without a check, and an empty source stretches by the size of the target (all).
- The calls for pictures do nothing: their vectors wait for tool set 18, the auxiliary part of QuickDraw II.
- Function `$93` moves the cursor. The guide does not have it.
- The rotation that `SetArcRot` sets is not used.
- An arc with a negative angle gets the angle's size less its start in place of the size.
- `FrameRgn` with a region open adds the points of another region, one that an earlier call left.
- `InsetRgn` with a negative distance gives the wrong end to two spans of a line that meet.
- An error in the making of a region does not come back when it is for the points of a rectangle or of two regions, or
  for the region of a polygon. `RectInRgn` gives what is in X as the error when it cannot dispose of its memory.
- `PaintPoly` and the others that fill a polygon give half of its handle as the error for one without points.
- Nothing calls the routine that finds the angle of a slope, `SlopeToAngle`. It has two mistakes: it shifts the slope's
  high word to test its sign and does not shift it back, and the test of the low word in its negation is the wrong way
  about.
- The error paths `SizeRegionC`, and those at `$60DA` in `InsetRgn` and at `$6330` in `MapRgn`, are never reached.

## Not checked

The tests call some functions of each set, not all of them. The Desk Manager's menu runs in the tests of the Control
Panel, and QuickDraw II's shapes and text in those of the system disks. No test calls SANE's elementary functions.
