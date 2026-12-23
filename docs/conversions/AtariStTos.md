# TOS 1.04: conversion log

`src/Retrocore.Machines.AtariST/Roms/Tos.asm` and the `Tos.*.asm` it includes: the operating system of the ST, the Mega
ST and the STacy from 1989, MAME's `tos104.bin` (`$FC0000`-`$FEFFFF`), 192 KB. The source has its first 41,618 bytes so
far, up to `$FCA292`, the BIOS with the XBIOS, and GEMDOS. It assembles byte for byte to them.

| Module | What it has | Addresses |
| --- | --- | --- |
| `Tos.Start.asm` | The start: the hardware, the memory's size, the system's variables, starting from a disk | `$FC0000` to `$FC0689` |
| `Tos.Calls.asm` | The two traps, the interrupts of the picture, the simple calls, what a crash does, and the AUTO folder | `$FC068A` to `$FC0EEF` |
| `Tos.Floppies.asm` | The floppy driver | `$FC0EF0` to `$FC16B9` |
| `Tos.Disks.asm` | The BIOS's disk calls | `$FC16BA` to `$FC1F4B` |
| `Tos.Clock.asm` | The clock chip | `$FC1F4C` to `$FC215B` |
| `Tos.Printing.asm` | `Prtblk`, which prints the screen | `$FC215C` to `$FC315D` |
| `Tos.Ports.asm` | The printer, the serial port, the MIDI port, the MFP, and the keyboard's line with its reports and its clock | `$FC315E` to `$FC3C6F` |
| `Tos.Keys.asm` | The keys, the mouse's settings, the sound and the system timer | `$FC3C70` to `$FC432D` |
| `Tos.Console.asm` | GEMDOS's character devices | `$FC432E` to `$FC4BBD` |
| `Tos.Clusters.asm` | Disks, sector buffers, the file allocation table and transfers | `$FC4BBE` to `$FC5C7D` |
| `Tos.Directories.asm` | Directories and paths | `$FC5C7E` to `$FC6A49` |
| `Tos.Files.asm` | Files and handles | `$FC6A4A` to `$FC7CA7` |
| `Tos.Names.asm` | Names of files | `$FC7CA8` to `$FC809D` |
| `Tos.Programs.asm` | Starting and ending programs | `$FC809E` to `$FC8917` |
| `Tos.Blocks.asm` | The memory for programs, and GEMDOS's own | `$FC8918` to `$FC91AF` |
| `Tos.Gemdos.asm` | GEMDOS's trap, start and time | `$FC91B0` to `$FCA291` |
| `Tos.Equates.asm`, `Tos.Types.asm`, `Tos.Memory.asm` | The constants, the layouts of the records and the variables | |
| `Tos.Later.asm` | The names of what is still to come, for the parts that use it | |

`Hardware.asm` has the chips' registers, what the processor needs, and the values that the boot ROM's source and this one
share. What is to come: the VDI up to `$FD3B33`, the AES and the Desktop up to `$FE81FD`, and the data after that, some of
which belongs to the first two parts: the printers' codes, the keyboard's tables, and GEMDOS's tables and texts.

## Sources and citations

- **HITCHHIKER90**: the system's variables, the BIOS's and XBIOS's calls, the serial port's and the keyboard's records,
  the lists of the memory for programs and of the sector buffers, the boot sector and the cartridge's header.
- **GEMDOS90**: GEMDOS's calls, a program's base page and file, the disk's parameter block.
- **IKBD85**: the commands sent to the keyboard, and its reports.
- The chips' registers are those of the plan's documents ([AtariST.md](../backlog/AtariST.md)), as the machine's own
  classes have them.
- No listing or disassembly of TOS by anyone else was read, and none of the sources that Digital Research's successors published, nor
  EmuTOS's or another emulator's. The names without a document are the SDK's own.

## How it was done

1. **Finding the code.** Its start, vectors and tables gave the disassembler its entry points and data. The C compiler's
   code was read as statements, which a script wrote from the disassembly.
2. **Reading and naming.** Each routine, local variable, record and constant, from the code.
3. **Writing the source.** A script wrote it from the disassembly, the names and the comments, and compared its assembly
   with the ROM. It is maintained by hand from here.
4. **Checking.** `StTosSourceTests` pins the digest, compares the build with the dump when `RETROCORE_ATARIST_ROMS` names
   a folder that has it, and sees that the debugger shows the source. `AtariStDocumentationIsCleanInTheEditor` runs the
   editor's lint on it.

## Decisions

- TOS-1. The ROM is TOS 1.04, which runs on the ST, the Mega ST and the STacy, and in its American edition. The British
  one differs in one byte of this part.
- TOS-2. The C's routines have an `.enum Frame` each, with their arguments and local variables as displacements from A6.
  `UNUSED` is room that the compiler reserved. The room for the last argument of the calls is part of it.
- TOS-3. GEMDOS's own records, for disks, directories, open files and handles, have no names in a document, but the
  layouts (`Tos.Types.asm`) say what their fields hold.
- TOS-4. Faults are documented where they are, not fixed.
