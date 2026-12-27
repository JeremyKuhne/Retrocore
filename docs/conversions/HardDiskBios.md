# The hard disk card's BIOS: conversion log

`src/Retrocore.Machines.Pc/Roms/HardDisk/HardDiskBios.asm`: the 8K ROM of Western Digital's hard disk controllers for the XT,
such as the WD1002S-WX2, which the [Tandy 1000](../Tandy1000.md#hard-disks) can have: the "IDE Superbios", revision 2.0, of June
28, 1989, MAME's `wdbios.rom`. It has the hard disk's services for interrupts `$13` and `$19`, and a program that formats a
drive. The file includes the variables, the ports and the ROM's parts, one file each, and its header lists their addresses.

It assembles byte for byte to the ROM (`PcRomSourceTests`).

## Sources and citations

There is no listing of this ROM, so nothing in it has an `Also:` name.

- The *WD1002S-WX2 Winchester Disk Controller OEM Manual* (Western Digital, July 1985), in the plans repository: the ports,
  the commands, the errors and the switches.
- PCTR83, for the PC BIOS's variables and the interrupts.
- Our own reading of the code, for everything else.
- Not used: any disassembly of the ROM by others.

## How it was done

A script disassembled the ROM from its entries. The code was then read routine by routine, and a second script wrote the
first text from the SDK's names and comments. From here all of it is maintained by hand. The debugger then ran a program
that calls every service on a disk that is there and one that isn't, and checked that the routines keep the registers that
their comments say.

## Decisions

The IDs are HDBIOS.

- HDBIOS-1. An address is the 8088's, with the card at `$C8000`, where the PC's BIOS looks first. The ROM also runs in other
  segments, as the second controller, so an offset is written as an address less `ROM_BASE`.
- HDBIOS-2. The drives' tables are kept as rows of their fields, and say which switches choose them.

## What was found

Most of these are in the code as it is, and the comments at their places say so.

- Port `$322` has drive 0's switches in bits 0 and 1, the reverse of the manual.
- The first table's drives have 782 cylinders with 27 sectors a track. Programs see them with other numbers, for tracks of 17.
- When an error's address is changed back to tracks of 17 sectors, the head's bits are added to those that are there, so the head can
  be wrong.
- The formatting program takes an interleave up to 26 for tracks of 27 sectors, though its text says 25.
- It clears the controller's sector buffer with a wrong segment, so the buffer gets the interrupt vectors.
- When a drive's own bad track can't be marked, the number of the error that it shows is 0.
- One of its additions takes a word that nothing sets.
- Some of its routines and texts are used by nothing: a mark of eight bytes, a line for one sector, the read of one and
  "too many errors".
