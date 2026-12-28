# The VGA card's BIOS: conversion log

`src/Retrocore.Machines.Pc/Roms/Vga/VgaBios.asm`: the 24K BIOS on IBM's Personal System/2 Display Adapter, its VGA on a
card, part 8222554, dated October 27, 1986, MAME's `ibm-vga.bin`. It includes the variables, the ports and the BIOS's parts,
one file each, and its header lists their addresses. It assembles byte for byte to the ROM (`PcRomSourceTests`).

## Sources and citations

- **The ROM**, which IBM published no listing of. The names of its routines and tables are the SDK's.
- **EGATR84**, IBM's *Enhanced Graphics Adapter*, by way of [the source of the EGA's BIOS](EgaBios.md): the variables, the
  ports and the registers that both adapters have also have the names from there, in `Also:`.
- **IBM's *PS/2 and PC BIOS Interface Technical Reference*** and ***Hardware Interface Technical Reference***, for what the
  services, their tables and the registers are.
- Not used: any disassembly of the ROM by others.

MAME marks its dump as bad, without a reason. It is good as far as can be told: its 24K, as its header has them, have the
right checksum, a copy from the VGA Museum has the same bytes, the part number in it is on the chip in a photograph of the
card, and reading all of its code found no damaged byte.

## How it was done

A script followed the code from the ROM's entries and its tables of addresses, which gave the code, 10,837 bytes, and the
data. It then looked for the EGA's instructions in it: about a quarter of the VGA's are the same ones in the same order, and
those started with the names and comments from the EGA's source. The code was read routine by routine, and a second script
wrote the first text. The comments from the EGA were then checked against the VGA's code, which often does something else
nearby, and the debugger ran every service in each mode that a program can use with its check that a routine keeps what
its comment says. From here the source is maintained by hand.

## Decisions

The IDs are VGABIOS.

- VGABIOS-1. The names are the SDK's, after what each routine or variable does.
- VGABIOS-2. An address is the 8088's, with 20 bits. The BIOS runs with `CS` `$C000`, so an offset is written as an address
  less `VGA_BASE`.
- VGABIOS-3. The BIOS sets `DS` to 0, as the EGA's does. The variables are in `VgaData.asm`, as addresses from the start of
  memory, for a source that doesn't depend on the EGA's.
- VGABIOS-4. The characters of 8 and of 14 lines are the same as the EGA's, with those of 14 lines for 9 dots, so they aren't drawn again:
  `VgaFonts.asm` includes the same files, and `WideCharacters.asm` was taken out of `EgaFonts.asm` for that. Those of 16
  lines are the VGA's own.
- VGABIOS-5. In a few places a number stands where a constant would, with the constant in a comment: there the ROM has the
  short form of an instruction, which the SDK's assembler takes only for a number.

## What was found

These are in the code as it is, and the comments at their places say so.

- **`INT $10` with `AH` `$1C` loses the color page**, the attribute controller's register 20. It is saved at byte 65 of the
  colors' part, and then the 256 colors are saved over it. Putting the part back doesn't write the register either, but only
  its number, in a way that leaves the picture off.
- **It says that nothing was done, `AL` 0, unless the colors are one of the parts**, though it saves or puts back the others.
- **Putting back the variables and the colors together takes the CRT controller's port from the wrong segment**, the one of
  what was saved.
- **Putting back the bytes that the graphics controller had from the planes gives each to the wrong plane.** The masks are 0,
  1, 2 and 4 where 1, 2, 4 and 8 would be right.
- **`INT $10` with `AX` `$1001` puts the border's color in the wrong byte** of a program's copy of the palette, the one
  after its 17, as the EGA's does.
- **A string for a page that isn't shown scrolls the page that is**, in the text modes, when it goes past the last row.
  Only the modes with planes scroll the string's own page.
- After a test of the other adapter's memory that failed, the test of its signals reads port 2, as the sound for the error
  leaves `DX` at 0.
- When the VGA changes its ports, bits of the table that the switches come from go into the feature connector's inputs.
- The ROM has values for mode 8, 640 by 400 dots in 16 colors, and a program can set it. IBM's documents don't have it. Modes
  11 and 12 are the two that the startup tests the card in. Mode 10 has the EGA's values for modes that
  don't exist, but for one byte, and the values for modes 15 and 16 of an EGA with 64K have no use.
- Two bytes at `$C0711` are a jump to the next address that nothing runs.
