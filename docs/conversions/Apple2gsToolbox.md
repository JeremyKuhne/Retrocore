# The Apple IIgs's Toolbox in bank $FE: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolbox.asm` and its folder: all of bank `$FE`. It has the Tool
Locator, QuickDraw II, the Desk Manager, the Event Manager and the Miscellaneous, Integer Math and Text tool sets, and
in ROMs 00 and 01 SANE. ROM 03 has more of the Toolbox in other banks, each part with a source of its own. The Scheduler
is in bank `$FF` in ROM 01, in `Apple2gsFunctions.asm`, and in ROM 00 here.

| Source | What it has | Bank | Addresses |
| --- | --- | --- | --- |
| `Apple2gsSane.asm` | SANE | `$FC` | `$1AE7`-`$4764` |
| `Apple2gsScheduler.asm` | The Scheduler, the system font and the patch for an old GS/OS | `$FC` | `$DBDF`-`$E700` |
| `Apple2gsToolCalls.asm` | QuickDraw II's function table and calls of the Miscellaneous Tools | `$FC` | `$FAEB`-`$FF81` |
| `Apple2gsToolLocator.asm` | The Tool Locator's newer calls and the ROM's resources | `$FD` | `$BFB5`-`$D8EF` |

The Memory Manager, the sound tools and the Apple Desktop Bus tools have sources of their own, and so have the tool sets
that only ROM 03 has ([Apple2gsToolSets.md](Apple2gsToolSets.md)). All are written by the SDK from the ROMs' bytes; no
Apple listing of them is known. `Apple2gsSourceTests` and `Apple2gsToolSetSourceTests` check them by SHA-256, and against
the dumps when they are there. `Apple2gsToolboxTests` calls functions of each set on the three ROMs.

Documents: the *Apple IIgs Toolbox Reference*, volumes 1 to 3, called the guide here, for the functions, their
parameters, errors and records; the *Apple Numerics Manual*, second edition (1988), for SANE.

## Decisions

- N1. `ROM_VERSION` chooses ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3). Where they differ in a few instructions,
  a file has both. A part that only ROM 03 has, or that it has written anew, is a file with `Rom03` in its name, or one
  for the fast fonts, and ROM 00's own parts are files with `Rom00`.
- N2. A function has the guide's name. Other routines have Retrocore's.
- N3. A function's parameters are constants of its procedure, as their offsets on the stack or in the direct page that
  it makes of its stack frame. In QuickDraw II, which has a direct page of its own, an operand adds the bytes that the
  code has pushed since: `lda NewPort + 2,s`.
- N4. The routines that copy and shift the words of an image have a place to start for each count of words. `.repeat`
  makes the code between them where it is the same.

## Found in the code

The ROMs in brackets are those seen to do it when the call was run, most of them in `Apple2gsToolboxTests`, and the
others do what the documents say. The rest is from reading ROM 01's code, and what the others do otherwise
is under [ROM 00](#rom-00) and [ROM 03](#rom-03).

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
  word on the stack in ROM 01 and has 8-bit registers in ROM 00, and the second has 8-bit index registers where it needs
  16-bit ones. `CtlTextDev` does the same for a device with BASIC's entries. ROM 03 gives the guide's `$0C01`, but its
  `CtlTextDev` leaves 2 of its 4 bytes on the stack.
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

- With a full queue `PostEvent` loses the oldest event (all).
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
- The rotation that `SetArcRot` sets is not used. In ROM 03 its bit 15 is for patterns of 16 pixels a line.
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

### ROM 00

- The drawing of ovals, arcs and rounded rectangles is not there. Their calls draw plain rectangles: `StdArc`'s vector
  has the rectangle's routine. Only an open region gets the oval's shape. `PaintArc` and the other calls for arcs do the
  same, `FillArc` takes its pattern's address for the rectangle's, and reads the angles there, and `FillRRect` draws the
  frame.
- `FillRect` and `FillPoly` take 4 bytes off the stack in place of 8 when QuickDraw II is not started. The functions
  that need it give `$0403` then.
- `ScrollRect` keeps no page of its own for its work. `SetSysFont` loses the direct page, and `TextBounds` reads the
  length and the text one byte too low.
- `CopyPixels` takes only two regions to clip with. With different modes it returns wrongly, and lines past a bank's end
  stay in the first bank.
- Images that cross the end of a bank are drawn wrongly.
- `MapRgn` of a region that is a rectangle uses the pointer of the region before, and writes to `$0100`-`$0105` of the
  program's data bank. `RectInRgn` takes its table of bits from the data bank and loses the column.
- The cursor's width in pixels is half of the right one with 640 pixels a line, and twice as much with 320, which counts
  for the box that shields it. The arrow takes any bit of the scan line's control byte for 640 pixels.
- A call of the Toolbox in emulation mode is refused, with the error `$FFFF`. `TLVersion` and `TLStatus` put their
  result one byte too low.
- `WriteBRam` and `ReadBRam` use the program's data bank in place of the one in the pointer. `GetAbsClamp` drops its
  results, and there is no `SysBeep`. The error for a wrong date or time is `$0001`.
- `GetNewID` goes on from the last ID, and `DeleteID` removes all that match.
- `PostEvent` with a kind that does not exist does not return to the program.
- `FixMul` takes its numbers without their signs, so a negative one gets a wrong high word. `FixRatio` with a negative
  result is 1 too high. The 18 functions after `FixMul` in the table give `$FFFF`. `SDivide` with the divisor 0 does not
  return to the program.
- `Munger` without new bytes leaves two addresses on the stack, and with an empty target it loses the size of the text.
  It compares what follows the byte when a target has only one.
- `InitTextDev` for the error output changes the hook of the normal output, and with a device that does not exist it
  runs into a brk. The text tools write to BASIC's devices by the slot, and not by the hook.
- SANE calls the address `$000018` itself for a halt, where the handler's address is, and not the handler. It does take
  the exceptions from what comes back in A.
- The Scheduler is here, `$C7B9`-`$C8F2`, with the version 1.0. A task that uses the busy word starts the queue again,
  and one that returns with 8-bit index registers runs into the middle of an instruction.
- The font has the version `$0100` of the record, the family 0 and no reach.
- `FramePoly` gives half of the polygon's handle as an error when there is none.
- `SANEStatus` gives the error `$FFFF`, and SANE's calls come back with the address of the caller's direct page in A.
- The shift of the pen's mask turns only its first two lines, and to the wrong side. It takes each pixel as two bits
  with 320 pixels a line too.
- The keyboard's interrupt does not turn that of vertical blanking on.
- `WriteString` and `TextWriteBlock` return without an error for an empty string.
- `WriteBParam` does not return to the program after an error of the read.
- Bold text loses the pixel right of the last one when that is in the next word.

### ROM 03

It corrects these of ROM 01's mistakes:

- `OpenRgn` with a region open gives `$0430`. `RectInRgn` tests its handle. An error in the region of a polygon or of two
  regions together comes back, and a polygon without points gives no error.
- `InsetRgn` gives the right end to spans that meet, and an arc with a negative angle has the right size.
- `Long2Dec` tests the whole quotient, and SANE's NaN codes are the manual's 20 and 21.
- `SysFailMgr` tests both words of the message's address. `TickCount` no longer writes to the caller's direct page.
- `WriteCString` takes an empty string without an error, and `InitTextDev` and `CtlTextDev` come back.

It has mistakes of its own, and some that the text above does not have:

- The table of IDs starts empty, but its count says where the last one is. So `GetNewID` puts the first ID in the word
  past the table, and the second has the same number and takes its place (tested).
- `LoadOneTool` and `LoadTools` compare the error, not the tool set's number, with 17, the System Loader's, before they
  load a set. `ResetTools` compares a set's number with a word from another place than the table's count.
- `StartUpTools` takes 1 from the word that starts a byte below the count of its pages, where the count is meant.
- `FramePoly` has lost its return, so it goes on and paints the polygon too.
- `PtInRgn` gives `$FFFF` for true, where ROM 01 gives 1.
- `SetFont` lacks the branch to its code for a fast font. In the fast fonts, the tests for characters of one width never
  apply, the ways to draw characters three words wide or more are never reached, `ClipText` writes to `$FF3000`, which
  is ROM, and a character without a width at the start of a byte would crash.
- `DeskBootInit` without memory stops the machine with the error `$0512`.
- `RemoveNDA` does not go on to the next place as it moves the entries behind the one that it removes, so with two or
  more of them the first comes twice and the last is lost. When the accessory is not in
  the list, the list stays locked, as it does after `GetNumNDAs`, `AddToRunQ` and `RemoveFromRunQ`.
- `SetMouse` puts its error `$1D01` in A, where its end takes X, so the program gets 3. `ServeMouse` loses the carry.
- A plain line of 82 words or more, with the modes copy and exclusive OR, has a word too many for each 80 that it draws
  in one go: first all of its last one, and in a line of 161 or more also words past the end.
- The fast fonts draw to a wrong address past the first 64 KB of an image, as the technical notes say.
- `TickCount` with a journal gives it an address for the count that is two bytes too low.
- `HomeMouse` exchanges the bytes of each limit, so that a limit of 1 moves the mouse to 256.
- `CallDriver` writes to `$FF0010`, which is ROM, and loses the driver's error.
- `TLMountVolume` without memory for the image under it closes its port and frees its block twice.
- `RestoreTextState` writes to `$C01E`, which can only be read. This only clears the keyboard's strobe.
- The ROM has texts that nothing uses: `Z_` in the text screen of `TLTextMountVolume`, and `Other` and a second `Size:`
  among its resources.

## Not checked

The tests call some functions of each set, not all of them. The Desk Manager's menu runs in the tests of the Control
Panel, and QuickDraw II's shapes and text in those of the system disks. No test calls SANE's elementary functions.
