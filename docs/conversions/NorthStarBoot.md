# North Star's boot PROM: conversion log

`src/Retrocore.Machines.S100/Roms/NorthStarBoot.asm`: the 256-byte boot PROM of North Star's single density disk
controller, the MDS-A (`$E900`), which assembles byte-identically to the PROM (SHA-256
`A8567451...BA0A3D`). It was disassembled from the dump on 2026-12-26 and written in the style.

## Sources

- North Star's *MICRO-DISK System MDS-A* manual of 1977 (MDSA77 in the [bibliography](../Bibliography.md)): the
  card's commands and status, a sector's layout, and the steps of the "low-level function" that the PROM and the DOS
  share.
- North Star's *System Software Manual*, revision 2.1, of 1979: the PROM reads disk address 4 to `$2000`.
- The first sectors of North Star DOS 5.1 and of a CP/M 2.2 for the controller, for how the DOS's area starts, and for
  the registers that a call to `Transfer` takes: CP/M's calls read 4 sectors
  from sector 0 of track 0, and 5 from sector 5, which leaves out sector 4, the one the PROM read.

## Decisions

- D1. No listing of the PROM is known, so the names are the SDK's, with no `Also:`.
- D2. The source is with the controller, in `Retrocore.Machines.S100`, as it is the card's and not the Altair's. The
  SDK has it among the Altair's sources, the machine that takes the card.
- D3. The card's commands are named by address, one for each that the PROM reads, since a read of the address is the
  command.
- D4. `Transfer` reads through `ReadBody`, which is after `Seek`, `Finish` and 8 unused bytes. Each is a routine of its
  own, in the PROM's order.
- D5. The PROM puts the drive in C and copies it to E, where the command goes, as both are 1. An `.assert` says so.
- D6. The DOS manual's listing puts the DOS's entry for the PROM at `$200A` and OFTEN at `$2007`. Those are the double
  density DOS's. This PROM starts the DOS at `$2004`, and goes to `$2007` to compare sectors and to `$200A` to write
  them.

## Checks

- `NorthStarBootSourceTests` pins the digest, compares with the dump when it is there, boots a sector, reads from
  other tracks, and checks a wrong check character and what the DOS's routines are given.
- `NorthStarTests` boots North Star DOS and CP/M through it, when their disks are there.
