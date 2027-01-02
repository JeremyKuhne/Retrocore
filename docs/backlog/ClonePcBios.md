# Backlog: a BIOS of our own for the 286 clone

Status: **the BIOS, the disk shortcut, disks of any size and 3½-inch diskettes are built** and [the 286 clone](../IbmPcAt.md#the-286-clone) has them. What is below under
[What is left](#what-is-left) isn't.

On 2026-12-31 Jeremy asked for the clone first, "then consider making our own BIOS. Our BIOS can be specific to and optimized
for our emulator", and then chose "Real BIOS plus an emulator shortcut": assembly that drives the real chips, and beside it
a small port that only Retrocore has, for such things as disk reads that take almost no time, which can be switched off. The
chips come first, and the shortcut is a step of its own.

## Why

- **The time it takes to start.** IBM's tests of parts that can't fail here take 13 to 15 seconds of the machine's time after
  Ctrl+Alt+Del, and 20 to 32 from power-on. Ours takes 0.6 to 2, most of it the display adapter's own ROM.
- **What IBM's lacks.** It dates from 1985, for one board, and counts loops for its waits.
- **License.** The clone runs on code that is all ours, with nothing of IBM's but what the interface asks for.

## How it was written

[`RetroBios.asm`](../../src/Retrocore.Machines.Pc/Roms/RetroBios/RetroBios.asm) and the files beside it come from
descriptions of the interface, so nobody writing it had another BIOS's code:

- IBM's *Personal System/2 and Personal Computer BIOS Interface Technical Reference*, April 1987, for the services, the data
  and the tables (in the plans repository's `RetroCore/assets/docs/ibmpc`).
- IBM's *Technical Reference* for the AT for the hardware, and the addresses that programs call. Its listing is IBM's code,
  and wasn't used, nor was [the source of it here](../../src/Retrocore.Machines.Pc/Roms/AtBios/AtBios.asm). Keep to that in
  later changes.
- The chips' data sheets.
- SeaBIOS and Bochs's BIOS are LGPL, so they aren't read ([AGENTS.md](../../AGENTS.md)).

IBM's BIOS of November 15, 1985 ran beside it, as a program whose answers to some 2,000 calls were compared.
`RetrocoresBiosAnswersAsIbms` keeps the main ones of those. PC DOS 3.30 starts from a diskette and a fixed disk, with a
CGA, an MDA, an EGA and a VGA, and formats a diskette. MS-DOS 5's Setup and Alley Cat start.

## Disks that IBM's doesn't know

IBM's BIOS has no 3½-inch drives, so `RetrocoresBiosKnowsSmallDrives` holds ours to the document, and PC DOS 3.30 formats
720 KB and 1.44 MB diskettes in them. PC DOS 4 starts from a 720 KB one.

[Fixed disks of any size](../IbmPcAt.md#disks) are of type 47. The board writes their shape in the battery's memory from `1Bh`, and the
BIOS makes the table that vectors `41h` and `46h` point to in bytes of its data area that IBM's document calls reserved, from `40:D0`. Both places
are a choice of ours, as clones differed. A disk of more than 16 heads goes by its sectors' numbers, which the adapter
takes only from a drive of this kind. PC DOS 4's FDISK and FORMAT made one of 600 MB, with 32 heads, a single
partition that it then started from.

## The shortcut

Port `E0h` doesn't move data, as first thought of. It takes the time out of the drives while the BIOS's calls last, so the
ROM has one way to read and write, by the chips, whether the shortcut is there or not. Nothing has to be settled for the
debugger, which shows each instruction, and a program that drives the controllers itself isn't touched.

## What is left

- **A choice of where to start from**: it looks at the diskette and then at the fixed disk, as IBM's does.
