# The Enhanced Graphics Adapter's BIOS: conversion log

`src/Retrocore.Machines.Pc/Roms/Ega/EgaBios.asm`: the 16K BIOS on IBM's Enhanced Graphics Adapter, part 6277356, dated
September 13, 1984, MAME's `6277356.u44`. It includes the variables, the ports and the BIOS's parts, one file each, and its
header lists their addresses. It assembles byte for byte to the ROM (`PcRomSourceTests`).

The adapter inverts its ROM's address, so the dump of the chip has the bytes backwards. The source is in the order that the
processor sees, from `$C0000`.

## Sources and citations

- **EGATR84**, IBM's *Enhanced Graphics Adapter*, in volume 2 of its *Technical Reference Options and Adapters*, which lists
  this BIOS: the names of the routines, labels, variables and registers, which are in `Also:`, and the hardware.
- Our own reading of the code, for everything else: how it works, all the comments and the SDK's names. The listing's
  comments aren't used, and the listing isn't in the repository.
- Not used: any disassembly of the ROM by others.

## How it was done

A script disassembled the ROM and went through the listing's text, as it was read from the scan, beside it. The addresses
are the same everywhere, so each of the listing's labels has its place, and a misread character showed. The code was then
read routine by routine, and a second script wrote the first text from the SDK's names and comments. From here it is
maintained by hand.

## Decisions

The IDs are EGABIOS.

- EGABIOS-1. The names are the SDK's, after what each routine or variable does. The listing's are in `Also:`.
- EGABIOS-2. An address is the 8088's, with 20 bits. The BIOS runs with `CS` `$C000`, so an offset is written as an address
  less `EGA_BASE`.
- EGABIOS-3. The BIOS sets `DS` to 0, where the PC's sets it to `$0040`. So the variables that both use are here again, in
  `EgaData.asm`, as addresses from the start of memory.
- EGABIOS-4. The set of 8 lines isn't drawn again. Its first 128 characters are those of the PC's BIOS of October 1982
  (`Font.asm`), and the others are the CGA's usual ones (`ThickCharacters.asm`). Those of 14 lines are the EGA's own: 145
  differ from the monochrome adapter's.
- EGABIOS-5. In a few places a number stands where a constant would, with the constant in a comment: there the ROM has the
  short form of an instruction, which the SDK's assembler takes only for a number.

## What was found

These are in the code as it is, and the comments at their places say so.

- **The other display adapter is never tested.** The code that looks for one compares `AX` with `$007F`, but `AH` still has
  the port's high byte, 3, so the two are never the same. If it did find one, the test of its memory would never end: an
  instruction that the same test in the PC's BIOS has is missing.
- **A program's own font for text may get the wrong number of rows.** `INT $10` with `AH` 0 reads the rows from the font's
  segment, where its table's segment was meant.
- **`INT $10` with `AX` `$1001` puts the border's color in the wrong byte** of a program's copy of the palette, the one
  after its 17.
- **`INT $10` with `AX` `$1130` takes 6 and 7 in `BH`**, though its table ends at 5. They give a word of the code after the
  table as the address.
- **With an Enhanced Color Display, loading a font that sets the height of the rows takes the cursor away** in modes 0 to 3,
  when a character has more than 6 lines. The BIOS asks for the character's last two lines, and the service that sets the
  cursor moves them five lines down, as it does for a program that means a CGA's lines.
- The light pen is read wrong in modes 13 to 16 on any page but the first, which 15 and 16 have only with more than 64K:
  only half of the page's address is taken off.
- `INT $10` with `AH` 6 or 7, when it moves rows, leaves the mode register of the graphics controllers at `$10` in modes 13
  and 14, where the mode's own value is 0.
- When a new font for text sets the height of the rows in mode 7, the underline goes to a line below the character, so there
  is none.
- The mode's values have no byte for the sequencer's register 5, which there isn't, but the loop writes it.
