# The extension ROM of an MSX2 and later: conversion log

`src/Retrocore.Machines.Msx/Roms/ExtensionRom.asm`: the second ROM of the BIOS and BASIC, 16K at `$0000` in a slot of its own,
which came with the MSX2. It has the work of the V9938's screens, of the clock chip, and of the statements that the first
ROM has no room for. Documents call it the sub ROM, the expansion ROM or the extended ROM. It includes the `Constants.asm`,
`WorkArea.asm` and `Basic/Tokens.asm` of [the BIOS and BASIC](Msx.md), `BiosCalls.asm`, and the modules in `Extension`,
whose addresses are in its header. It assembles byte for byte to each ROM (`MsxRomSourceTests`). `MODEL` chooses the
computer, by the numbers that `Msx.asm` has:

| `MODEL` | Computer | MAME's dump |
| --- | --- | --- |
| 3 (`MODEL_NMS8250`) | Philips NMS 8250, an MSX2 | `nms8250`'s `d23128ec.ic118` |
| 4 (`MODEL_FSA1WX`) | Panasonic FS-A1WX, an MSX2+ | `fsa1wx`'s `a1wxext.rom` |
| 5 (`MODEL_FSA1ST`) | Panasonic FS-A1ST, an MSX turbo R | `fsa1st`'s `a1stfirm.rom`, from `$70000` |

## Sources and citations

- **MSX2TH**, the MSX2 Technical Handbook: the names of the ROM's entries, with what each takes and gives, the clock chip's
  memory, the video chip's commands and the work area.
- **MSXTRH**, the MSX turbo R Technical Handbook: the work area's names for the V9958's registers.
- **MSXDP3**, the MSX-Datapack's volume 3: the names of the BIOS's two entries for the reset's status, and the turbo R's system timer
  and slots.
- The data sheets of the V9938, the V9958 and the RP5C01, for the registers.
- **MSXDOS2F**, MSX-DOS 2's Function Specification: the functions that the FS-A1ST's `COPY` calls.
- Our own reading of the code, for everything else: the names of the other routines and labels, and all the comments.
- Not used: any other disassembly or source of an MSX's ROM.

## How it was done

The NMS 8250's ROM was read first, from the entries, the hooks and the tables of addresses. A script wrote the first text
from the names and comments. The FS-A1WX's was then compared with it instruction by instruction, and the FS-A1ST's with that.
What is the same became one text, and the rest `.if`s, or modules of their own. From here all of it is maintained by hand.

`MsxBasicDebuggingTests` runs a BASIC program with these statements on each computer, on the dumps, and the debugger checks
as each routine returns that it kept the registers that its `Keeps:` lists.

## Decisions

The IDs are MSXEXT. Those of [the BIOS and BASIC](Msx.md#decisions) hold here too.

- MSXEXT-1. The entries at fixed addresses are the scope `Extension`, and the routines behind them have the same names
  outside it. The first ROM's BIOS has some of the handbook's names too, such as `CHGMOD`, for the same work. Those are in
  the scope's text, not under `Also:`, where one name can have only one definition.
- MSXEXT-2. The routines of the first ROM that this one calls are in the scopes `Bios` and `Basic`, in `BiosCalls.asm` and
  `Extension/BasicCalls.asm`: this ROM's source doesn't include it.
- MSXEXT-3. The memory disk is two modules, `MemoryDisk.asm` and `MemoryDisk32.asm`, with the same names in them. Their
  layouts have nothing in common, though many of their routines do.
- MSXEXT-4. The logo that the NMS 8250 has in this ROM is `Logo.asm`. The other two keep theirs in other ROMs, and only
  the call of it is here.

## What was found

- **The FS-A1WX's is the NMS 8250's with much added.** It has the V9958's modes and scrolling, a second ROM of kanji, kana
  typed in Roman letters, and a memory disk of 32K, in the RAM behind the ROMs, where the NMS 8250's takes the memory mapper's
  segments. The logo's picture is gone from this ROM.
- The FS-A1ST's differs from the FS-A1WX's in what the R800 needs: its timed waits, but for the pause after the logo, come from the system timer,
  it copies this ROM and the Kanji driver to the last two segments of the RAM, `$FE` and `$FF`, and `COPY` with files uses
  MSX-DOS2's handles where there is MSX-DOS2. It has no light pen.
- An MSX2's `FillBox` has no return, and goes on into the routine after it, `FindColorLeft`: a search that nothing asked
  for. The later two return.
- `COPY` from the screen to an array doesn't notice a number of pixels above 65,535, so its check of the array's room can
  pass one that is too small.
- The NMS 8250's `COPY` from an array or a file gives the first pixel on screen 6 the third's color. The later two repair it.
- The NMS 8250's memory disk has a file whose size is a multiple of 256 end after the first byte of its last block, and
  one of 256 bytes at once. The later two's compares the whole size.
- `COPY` to an array refuses one that is just large enough: it needs a byte more.
- `PUT SPRITE` reads as many bytes of the table of places as there are sprites left, though each has four.
- On screen 10 a byte's high half is a pixel's brightness, or with bit 3 set its color, and its low three bits are a part
  of the hue that four pixels share, so the chip's search for a whole byte can't find a color. The later two read the line
  into RAM to look there.
- To show their logo, the two put a jump in the hook of the interrupt that can't be masked, and call that interrupt's
  routine in the first ROM, which calls the hook: a way to reach code in RAM with that ROM in page 0.
