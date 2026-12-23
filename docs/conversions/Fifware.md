# The FIF's firmware: conversion log

`src/Retrocore.Machines.Imsai/Roms/Fifware.asm` and the six `Fifware*.asm` files it includes: Rev. 3 of the firmware of
IMSAI's FIF floppy system, of October 26, 1976, two 1 KB EPROMs on the IFM board for the board's own 8080. It was
written in the maintained style from the start, from the published listing. The document cited is FDS77, IMSAI's *Floppy
Disk System* manual, which prints the listing after page 4-15.

The manual is copyright 1976 and 1977 by IMSAI Manufacturing Corporation, and no license to copy the program was found.
The plan for the machine that the owner had started on 2026-12-22 has the firmware as an SDK source.

## Sources

- **The second EPROM** (`$0400`-`$07FF`) has a dump, and the source builds it byte for byte.
- **The first EPROM** has no known dump. A copy of IMSAI's own source, `fifware.asm`, is in deramp.com's archive of
  S-100 documents. Its second half builds the dump exactly, and each address and opcode that it gives for the first half
  was compared with the listing's scan: they agree but for `$02CD`, where the copy has `ANA 3` and the listing `$A0`,
  `ANA B`. The bytes here are the listing's. Running it is the other check: five CP/M and IMDOS disks boot and work.
- The comments are the SDK's own, worked out from the code, the manual's text and the boards' schematics.

## Decisions

- D1. One root, `Fifware.asm`, with the start, the boot's code, the scan loop and the byte commands, and six files: the
  equates, the command strings, the drives, the CRC and what ends a command, the sectors, and the formatting. All but
  the equates are in address order.
- D2. All the names the listing defines are kept with `Also:`, on locals too, but for RAM, an address for debugging that
  the code doesn't use. The root's comment names it.
- D3. The entries before the error routine, which the listing reaches as `AERX-1` to `AERX-7`, are labels of a routine
  of their own, `FailAdding`, named for what they add to the error's code.
- D4. Unreached bytes to the end of the EPROMs' 2 KB are `$FF`, as in the dump.
- D5. Faults and oddities are documented, not fixed:
  - the manual says both that the drives come up write enabled and that they come up protected: this firmware lets them be
    written (`$0096`-`$00A1`);
  - the manual has command 11 delete a sector as 5 does, but the check of the string stops at 10 (`RunString`);
  - the manual says READ ALL gives each byte and then its clocks, but the clocks come first (`READ_RAW`);
  - the jump for stepping in lands a byte into a store, whose operand runs as two harmless instructions (`Seek`);
  - a head that never finds track 0 is stepped out forever, as the wait clears the count of steps
    (`Drives::StepOut`);
  - after an ID field that fails its check, every later try of the command fails too, but for luck, as the call that counts the try
    overwrites the CRC on the stack (`FindSector`);
  - once an ID field with another track's number has made it test the drive again, a drive that stops being ready no
    longer ends the command (`Interrupt`).

## Checks

- `ImsaiFirmwareSourceTests.SourceMatchesTheEproms` pins the digest, `SourceComparesWithTheDump` compares the second
  EPROM when `RETROCORE_IMSAI_ROMS` names a folder with `fif-rev3-0400.bin`, and `ListingNamesKeepTheirValues` checks
  that each of the listing's 102 names reaches its value.
- `ImsaiFloppyTests` runs every command and most of the errors on the machine, and `ImsaiDiskSoftwareTests` CP/M and
  IMDOS.
- The editor's lint is clean (`ImsaiDocumentationIsCleanInTheEditor`, `EveryRepositorySourceIsCleanInTheEditor`), and
  the code uses the current names (`ConvertedSourcesUseCurrentNames`).
