# Backlog: a BIOS of our own for the 286 clone

Status: **to consider, not agreed.** On 2026-12-31 Jeremy asked for [the 286 clone](../IbmPcAt.md#the-286-clone) first,
"then consider making our own BIOS. Our BIOS can be specific to and optimized for our emulator." Nothing here is built.
The clone starts on IBM's BIOS of November 15, 1985 with its check of the speed left out.

## Why

- **What IBM's lacks.** It dates from 1985, for one board. It has fixed disk types up to 117 MB, so no larger disk, and none
  whose cylinders and heads a user gives. It has no setup program in the ROM, and doesn't look for a disk in another order.
- **The time it takes to start.** Its tests of parts that can't fail here take 13 to 15 seconds of the machine's time, and
  more for each megabyte.
- **License.** The clone would run on code that is all ours, with nothing of IBM's but what the interface asks for.

## What it can leave out, and do for the emulator

It has one board to serve, with known chips, so it needs no detection of chipsets, and no tests but those that tell a
program what is there. Ideas, each to be decided:

- **Start at once:** set up the vectors, the chips and the BIOS's data, and start the disk. Checking no memory leaves
  its size to the battery's memory, which Retrocore writes.
- **Disks of any size** up to `INT 13h`'s limit, by an image's own cylinders and heads rather than a table of types.
- **Diskettes of 720 KB and 1.44 MB**, if the board gets those drives.
- **Services in the host.** A port could have the emulator do a transfer or a scroll in one step. It would be faster, but
  a program could tell, the debugger would have nothing to step through, and other emulators couldn't run the ROM. The
  recommendation is to leave these out at first, and to measure what they would gain.

## The size of it

An estimate, from the parts of IBM's BIOS as it is in this repository: 5,000 to 7,000 lines of assembly, most of it the
video, diskette, fixed disk and keyboard services. Cassette BASIC isn't part of it, so `INT 18h` would show a message.

## How it would be written

The interface is documented, so nobody writing it needs another BIOS's code:

- IBM's *Technical Reference* for the AT (in the plans repository's `RetroCore/assets/docs/ibmpc`) for the interrupts, the
  BIOS's data and the addresses that programs call. Its listing is IBM's code. Whoever writes this one works from the
  descriptions of the interface, not from the listing or from
  [the source here](../../src/Retrocore.Machines.Pc/Roms/AtBios/AtBios.asm).
- The chips' data sheets, and the *NEAT* data book for the board.
- SeaBIOS and Bochs's BIOS are LGPL, so they aren't read ([AGENTS.md](../../AGENTS.md)). They may be run, to compare.

The tests would be the ones that IBM's BIOS passes: PC DOS 3.30 from a diskette and a fixed disk, the services that the
SDK's `bios.inc` names, and a comparison of each service's results with IBM's BIOS on the same machine.

## Questions for Jeremy

1. Is this worth its size, or is IBM's BIOS enough?
2. Should it serve the clone only, or the AT too, as a choice?
3. Should it have services in the host?
