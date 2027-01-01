# The IBM PC XT's BIOS of 1986 and its disk adapter's of 1985: conversion log

`src/Retrocore.Machines.Pc/Roms/XtBios/XtBios.asm`: the 64K of ROM of the last [PC XT](../IbmPc.md#the-pc-xt), the 5160 with
101 keys, in its two versions, MAME's `62x0854.u19` and `62x0851.u18` (January 10, 1986) and `68x4370.u19` and
`62x0890.u18` (May 9, 1986). `VERSION`, 1 or 2, says which one it assembles to; 2 is the usual one. Cassette BASIC in the
middle of it is [its own source](CassetteBasic.md)'s. The XT's two of 1982 are versions of [the PC's](PcBios.md).

`src/Retrocore.Machines.Pc/Roms/FixedDisk1985/FixedDiskBios1985.asm`: the ROM of IBM's Fixed Disk Adapter of October 28,
1985, for the 20 MB drive that this XT came with. [The one of 1982](FixedDiskBios.md) is another source.

Both assemble byte for byte to the ROMs (`PcRomSourceTests`).

## Sources and citations

- **PCAT86**, the PC AT's *Technical Reference* of March 1986, which lists its BIOS of November 15, 1985: the names of the
  services that the XT's shares with the AT's. **PCAT84** has the names that only its first version has.
- **XTTR83** and **PCTR83**, the manuals of 1983: the names in the startup and in the adapter's ROM, which these go back to.
- **XTTR86**, the manual of March 1986 for the PC XT and the Portable PC (6280089), which lists the BIOS of January 1986 and
  describes the 101-key keyboard. Most of its names are in the manuals above, which the sources cite for them, and
  the others are cited from it. The numbered labels inside a routine (`J…`, `K…`) are left out, as in the AT's source.
- **FDATR86**, the pages of March 17, 1986 on the 20 MB drive's adapter in *Options and Adapters*, which list this very ROM:
  the names that XTTR83's listing of 1982 doesn't have, and the ones it has at another place.
- Our own reading of the code, for everything else: how it works, all the comments and the SDK's names. The listings'
  comments aren't used, and the listings aren't in the repository.
- Not used: any disassembly of the ROMs by others.

## How it was done

A script disassembled the ROM of January and matched it with the SDK's sources of the PC AT's BIOS of 1985 and of the XT's
of 1982, routine by routine. What matched took their names and comments, for the 8088's instructions, and each was read again
for what differs here. The rest was read from its entries. May's version was compared with January's and joined to it. The
adapter's ROM was read beside the source of 1982. All of it was assembled and compared after each part, and run: Cassette
BASIC, 720K diskettes, and hard disks of 10 and 20 MB. It is maintained by hand.

## Decisions

The IDs are XTBIOS.

- XTBIOS-1. An address is the 8088's, with 20 bits, and an offset is written as an address less `ROM_BASE`.
- XTBIOS-2. The names are those of the PC AT's source where the service is the same, so that the two can be read side by side.
  The code isn't shared, as an 80286's shorter instructions are in nearly every routine of the AT's.
- XTBIOS-3. `BiosData.asm` is included last. A variable that is defined after its use gets a displacement of a word, which is
  what the ROMs have.
- XTBIOS-4. Some numbers stay numbers, with the constant's name beside them, since the assembler takes the short form of an
  instruction only for a number.
- XTBIOS-5. The adapter's ROM of 1985 includes the ports and commands of the one of 1982. Its command block is on the stack, so the
  offsets of that are its own.

## What was found

Most of these are in the code as it is, and the comments at their places say so.

- January's version has faults that May's corrects: a monochrome mode asked of a color adapter sets the wrong color mode, the
  service that reads a drive's kind has a wrong number of drives, a bit in the table of features is wrong, Pause pauses
  again while the machine is paused, and memory of which only the high byte of a word is bad is taken for good.
- The startup takes `$EA` for a 101-key keyboard's answer to its reset, while the keyboard's own manual says `$AA`, as of any other.
  The first `$E0` or `$E1`, which only such a keyboard sends, corrects that.
- On a fault of the display, January's puts the number for the factory in a wrong place, as the one of 1982 does. May's doesn't.
- Setting a medium of 18 sectors to format looks past the end of the table of media, so it fails.
- When the diskette controller doesn't take the first bytes of a move of the head, the track is on the stack where the
  address to go on at should be.
- The adapter's ROM waits for every drive as long as the table's first entry says, as in 1982. Here they are the shortest.
- The BIOS looks for the word that Ctrl+Alt+Del leaves, `$1234`, in memory each time, where the one of 1982 kept it in BP.
- The adapter's table has three drives of 20 MB: two with four heads, of 612 and 615 cylinders, of which the second is the
  XT's own, and one with eight. That one has just as many sectors as the drive of 612.
- The adapter's ROM starts a diskette's sector only when it looks like a program, and otherwise goes on to Cassette BASIC.
