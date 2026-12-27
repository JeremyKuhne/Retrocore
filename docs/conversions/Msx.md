# The MSX's BIOS and BASIC: conversion log

`src/Retrocore.Machines.Msx/Roms/Msx.asm`: the 32K ROM of an MSX, the BIOS and Microsoft's MSX BASIC, first that of the
Spectravideo SVI-728, MAME's `728bios.rom`, with BASIC 1.0. It includes `Constants.asm`, `WorkArea.asm`, the BIOS in `Bios` (`$0000`-`$268B`) and BASIC in
`Basic` (`$268C`-`$7FFF`), and its header lists their addresses. It assembles byte for byte to the ROM
(`MsxRomSourceTests`). `MODEL` chooses the computer:

| `MODEL` | Computer | MAME's dump | What differs |
| --- | --- | --- | --- |
| 0 (`MODEL_SVI728`) | Spectravideo SVI-728 | `728bios.rom` | |
| 1 (`MODEL_CX5MU`) | Yamaha CX5MU, NTSC | `ym2301-23907.tmm23256p-2011` | The keypad's keys, 16 bytes |
| 2 (`MODEL_CX5M`) | Yamaha CX5M, PAL | `yis503f.rom` | Those; the £ on the keyboard, in `PRINT USING` and in what it prints; the version's bytes; the time of a note for 50 interrupts a second; and 37 characters to a line of screen 0 |
| 3 (`MODEL_NMS8250`) | Philips NMS 8250, an MSX2 | `d23c256eac.ic119` | BASIC 2.1: most of the BIOS from `$01B6` to `$1BBE`, whose table of entries goes on to `$017F`; the calls to the extension ROM; and in BASIC the statements for the new screens, the clock and the RAM disk |
| 4 (`MODEL_FSA1WX`) | Panasonic FS-A1WX, an MSX2+ | `a1wxbios.rom` | BASIC 3.0: those; the Japanese keyboard and font; and 42 other places, such as `SCREEN` to 12 and `SET SCROLL` |
| 5 (`MODEL_FSA1ST`) | Panasonic FS-A1ST, an MSX turbo R | `a1stfirm.rom`, from `$50000` | BASIC 4.0: those, and 23 more places: the change of processor, PCM sound and the PAUSE key, and errors for the cassette, which it doesn't have |

## Sources and citations

- **MSXTDB**, the MSX Technical Data Book: the BIOS's entries with what each takes and gives, the listing of the work
  area with its first values, the hooks with the routine that calls each, the tokens, the tape's and the files'
  formats, and the registers of the disk's and the slots' hardware.
- **MSX2TH**, the MSX2 Technical Handbook: the same entries and work area again, in clearer type, and the Math-Pack: the
  entries of the math package, with their addresses, and what they take and give.
- **MSXTRH**, the MSX turbo R Technical Handbook: the entries of the MSX2+ and the turbo R, the PCM sound's ports and
  data, and what the old entries do on a machine with no cassette.
- **GWBAS**, GW-BASIC's source: Microsoft's names for the routines BASIC shares with it. They were matched through the
  SDK's own source of [MBASIC](Mbasic.md), an earlier BASIC for the same processor with much of the same code, whose log
  says how each was found.
- **The SVI-728's service manual**, for the ports and the slots.
- Our own reading of the code, for everything else: the names of the other routines and labels, and all the comments.
- Not used: any other disassembly or source of an MSX's ROM.

## How it was done

The code was found from the BIOS's table, BASIC's tables of statements and functions, the interpreter's jumps and what
those call. MBASIC's source gave the matching parts of BASIC their structure and Microsoft's names, whose comments were
then checked against this ROM's code and rewritten where it differs. The rest was read routine by routine. A script
wrote the first text from the names and comments; from here all of it is maintained by hand.

The three later ROMs were aligned with the first by their code, which left the parts that differ. Those were disassembled
again, read, and written into the sources, in a `.if` where they are small and in modules of their own where they are not,
which `Msx.asm`'s header lists.

## Decisions

The IDs are MSX.

- MSX-1. The names are the SDK's, after what each routine or variable does. The documented ones are in `Also:`, by the
  book that has them.
- MSX-2. The BIOS's entries are in the scope `Bios`, and the routines they jump to have the same name outside it
  (but for the start and the interrupt at `$0066`, `Start` and `NonMaskableInterrupt`):
  `Bios::WriteVdp` is the entry at `$0047`, `WriteVdp` the routine. The old name is the entry's. BASIC calls the BIOS
  through the entries, as the ROM does.
- MSX-3. A name with a period, as the hooks' have, is written with an underscore: `H_CHPU` is the books' `H.CHPU`.
- MSX-4. The restarts that BASIC uses for its most frequent calls stay `RST` with the address, and a comment names the
  routine: `RST $10` is `GetNextCharacter`. The byte that follows `RST $08` is the character it checks for.
- MSX-5. The trick of hiding instructions in the operand of another (`$01` for `LD BC,nn`, `$3E` for `LD A,n`) is a
  `.byte` with a comment that says what it skips.
- MSX-6. The five event traps of `ON KEY`, `ON STOP`, `ON SPRITE`, `ON STRIG` and `ON INTERVAL` are called traps, as
  GW-BASIC does.
- MSX-7. The work area's first values are data in `Basic/Start.asm`, with the three slot routines among them as the
  instructions they are. The variables themselves have addresses in `WorkArea.asm`.
- MSX-8. The font is drawn in rows of `#` and `.`, as the SDK's others are.

## What was found

- **BASE sets the wrong mode up.** After `BASE(n)=` for the screen that shows, `SetScreenAgain` calls the BIOS for the mode
  after it: on `SCREEN 1` for mode 2, and on `SCREEN 2` for mode 3. The SVI-728's ROM jumps to `$007E` and `$0081` where
  `$007B` and `$007E` were meant.
- An error while the cassette's header is written goes unnoticed: `StartCassetteWrite` doesn't look at what the BIOS
  returns.
- `RND`'s constants are `.14389820420821`, `.21132486540519` and, for the first number, `.40649651372358`.
- The last 66 bytes, from `$7FBE`, are zeros that nothing uses.
- The handbook's work area gives three addresses wrong, by a digit or two: `TEMPPT` is at `$F678`, `MUSICF` at `$FB3F` and
  `H.FILE` at `$FE7B`, as the data book has them.
