# The first Atari STs' boot ROM: conversion log

`src/Retrocore.Machines.AtariST/Roms/BootRom.asm`: the 16K ROM of the first 520STs, MAME's `tos099.bin`
(`$FC0000`-`$FC3FFF`), which starts a disk that brings TOS. It assembles byte for byte to that ROM. No listing of it is
known, so most names are the SDK's own.

## Sources and citations

- **HITCHHIKER90**: the system's variables, the BIOS's and XBIOS's calls, the boot sector and the cartridge's header.
  The variables have its names (`SystemVariables.asm`), and the calls are named in the routines' comments.
- **GEMDOS90**: the disk's parameter block.
- **IKBD85**: the commands sent to the keyboard, and its reports.
- The chips' registers are those of the machine's documents ([AtariST.md](../AtariST.md#the-documents)), as the
  machine's own classes have them.
- The ROMs of TOS 1.00 to 2.06, for what this program shares with them, such as the two counts of vertical blanking
  interrupts (BOOT-5).
- No other listing, disassembly or emulator of the program was read.

## How it was done

1. **Finding the code.** Its start, vectors and tables gave the disassembler its entry points and data.
2. **Reading and naming.** Each routine, variable and picture, from the code. The pictures were drawn from their lists
   to see what they show.
3. **Writing the source.** A script wrote it from the disassembly, the names and the comments, a part at a time, and
   compared its assembly with the ROM after each. It is maintained by hand from here.
4. **Checking.** `StBootRomSourceTests` starts an ST with it, and starts a disk's boot sector from it.

## Decisions

- BOOT-1. One root, which has the overview, and fourteen files of its own: the equates, the RAM, and twelve in address
  order (start, calls, disks, floppies, title, pictures, shapes, drawing, blocks, pointer, keyboard, colors).
- BOOT-2. The calls' arguments and the drawing routines' parameters are structures, whose fields are displacements from
  the register that has their address, `Blit::TARGET - BLOCK` where that isn't their start.
- BOOT-3. The pictures are lists of commands, written with a macro for each command. Texts are given as text, with a
  character map for the order of the fonts' letters, which only have those that the texts use.
- BOOT-4. Faults are documented where they are, not fixed:
  - a bank of 2 MB counts as 1,920 KB (`SizeMemory`);
  - the bytes sent to the keyboard come from the wrong addresses, and do nothing (`StartKeyboard`);
  - the error handler's answer that asks for another try is cut to a word, and so never understood
    (`GetParameters`, `TransferSectors`);
  - writing to a disk always fails (`WriteFloppy`);
  - data that is wrong by its check bytes gives the general code for a read, and a byte that was lost the code for the
    check bytes (`SetFloppyError`);
  - `Floprd` needs its second argument, which HITCHHIKER90 calls unused: with 0 the machine restarts
    (`FloprdFrame::STATE`);
  - two lines of small print are drawn and covered at once (`HiddenText`).
- BOOT-5. `_vbclock` (`$462`) and `_frclock` (`$466`) are the other way round than in HITCHHIKER90's list of variables,
  though not in its chapter on the interrupt, here and in every TOS from 1.00 to 2.06: `$466` counts every vertical
  blanking interrupt, and `$462` those that `vblsem` lets through. `SystemVariables.asm` says so.

## Checks

- `StBootRomSourceTests` pins the digest, and compares the build with the dump when `RETROCORE_ATARIST_ROMS` names a
  folder that has it.
- `AtariStDocumentationIsCleanInTheEditor` runs the editor's lint on it.
