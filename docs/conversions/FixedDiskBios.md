# The IBM Fixed Disk Adapter's BIOS: conversion log

`src/Retrocore.Machines.Pc/Roms/FixedDisk/FixedDiskBios.asm`: the ROM of the hard disk controller that came in the
[PC XT](../IbmPc.md#the-pc-xt), which Xebec made for IBM: part 5000059, of August 16, 1982. It has the hard disk's services for
interrupt `$13`, and starts the system from a hard disk by interrupt `$19`. The file includes the variables, the ports and the
ROM's parts, one file each, and its header lists their addresses.

It assembles byte for byte to the ROM (`PcRomSourceTests`).

## Sources and citations

- **XTTR83**, IBM's *Technical Reference* for the XT, which lists this BIOS: the names, which are in `Also:`, and the
  adapter's ports, commands, errors and switches.
- PCTR83, for the PC BIOS's variables and the interrupts.
- Our own reading of the code, for everything else: how it works, all the comments and the SDK's names. The listing's
  comments aren't used, and the listing isn't in the repository.
- Not used: any disassembly of the ROM by others.

## How it was done

The ROM was read from its entries, routine by routine, beside the listing's names, and written with the SDK's names and
comments. It was assembled and compared with the ROM after each part, and then run: PC DOS 2.10's FDISK and FORMAT on
the 10 MB drive, and a start from the disk. It is maintained by hand.

## Decisions

The IDs are FDBIOS.

- FDBIOS-1. An address is the 8088's, with the card at `$C8000`, so an offset is written as an address less `ROM_BASE`.
- FDBIOS-2. The names are those of [the Western Digital card's](HardDiskBios.md) source where a thing is the same, so that the two
  can be read side by side. The code isn't: nothing is shared.
- FDBIOS-3. The drives' table is kept as rows of their fields, and says which switches choose them.

## What was found

Most of these are in the code as it is, and the comments at their places say so.

- Port `$322` has drive 0's switches in bits 2 and 3, and drive 1's in bits 0 and 1. Western Digital's BIOS has them the other
  way.
- The time limits for every drive are those of the table's first entry.
- It looks for the controller's request right after the sixth byte of a command, so a controller that has its answer ready at once
  would be taken for a fault.
- It waits 24.5 seconds after the power for the first drive to be ready, also when there is none. After Ctrl+Alt+Del it waits 2.
- The first byte of the diskette's table, `$CF`, is also the `IRET` after the interrupt that goes to BASIC.
