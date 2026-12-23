# SOLOS, the Sol-20's ROM: conversion log

`src/Retrocore.Machines.Sol/Roms/Solos.asm` and the eight `Solos*.asm` files it includes: SOLOS 1.3 of March 27, 1977,
the 2 KB ROM of Processor Technology's Sol-20 and Sol-10, which assembles byte-identically to the dump MAME marks good
(SHA-256 `8C7583B5...927D6`). It was written in the maintained style from the start, from the ROM's bytes and the
published listing. Documents cited: SOLSM78, the Sol Systems Manual's listing, and SOLOSUM77, the SOLOS/CUTER User's
Manual.

SOLOS is copyright 1977 by Software Technology Corporation. No grant of a license was found, and the User's Manual says
that it gives none. The owner decided on 2026-12-22 that the source may be carried
([ConvertingSources.md](../ConvertingSources.md)).

## Sources

- The manual prints the whole assembly listing with its symbol table, as a scan. The names come from it, and the bytes
  from the dump, since the scan's text is not good enough to take digits from. The comments are the SDK's own, worked
  out from the code.
- The User's Manual documents the entry points, the pseudo ports, the commands, the escape sequences and the tape
  header, by names that are mostly the listing's.
- Other people's rewrites of SOLOS exist, without a license that was found. They were not read.

## Decisions

- D1. One root, `Solos.asm`, with the program's description, the entry points and the simple drivers, and eight files:
  the equates, the display, the start and the command loop with its tables, the commands for memory, for the tape and
  for settings, the files read by the byte, and the tape's blocks. All but the equates are in address order.
- D2. The documented entry points stay at the top level, each with an assertion of its address, and named for what a
  program gets (`CharacterOut`, `ReadTapeBlock`). The drivers but the display's, their two tables and the equates
  are there too, and the rest is in four scopes: `Display`, `Commands`, `Files` and `Tape`. Where the ROM puts a scope's
  code or table among another's, the scope is continued there.
- D3. All 277 names in the listing's symbol table that name something of SOLOS's own are kept with `Also:`, on locals
  too. The other seven are not: BLANK, CR, ESC, LF and SPACE are `ascii.inc`'s, and CX and SOK are never used. The
  root's comment names them.
- D4. The tape header and the file control block are structures, `TapeHeader` and `FileControl`. The User's Manual calls
  the header's first field NAME, but the listing has a routine of that name, so the manual's is in prose.
- D5. The listing names the port `$FA` twice, for the machine's status and for the tape's control, and the source keeps
  both, as `SystemStatus` and `TapeControl`.
- D6. The listing calls the tape's check byte a CRC. It isn't one, so the source calls it a checksum.
- D7. Faults and oddities are documented, not fixed:
  - opening a tape file that is open already loses the return address (`Files::Open`);
  - a custom command's removal takes those after it, as the manual says, and nothing stops a seventh, or ends the table
    after a sixth (`Commands::Custom`, `CustomCommands`);
  - a custom command of one letter isn't found again by CUST, which then writes over it a byte in, and can't
    be run (`Commands::Find`);
  - the characters from `;` to `@` count as hexadecimal digits (`Commands::ParseNumber`);
  - MODE while CATALOG prints a header leaves the recorder running (`Commands::PrintByte`);
  - an error in a checksum's own byte, or MODE pressed while waiting for it, is lost (`Tape::ReadChecked`);
  - a tape block over 256 bytes, read as a file, runs past the buffer (`Files::ReadByte`);
  - closing a file that was opened but not used writes an end of file block (`Files::Close`).
- D8. The last byte, `$FA` at `$C7FF`, comes after the listing's end, and nothing uses it.

## Checks

- `SolosRomSourceTests.SourceMatchesTheRom` pins the digest, and `SourceComparesWithTheDump` compares byte for byte when
  `RETROCORE_SOL_ROMS` names a folder with `solos.bin`.
- `ListingNamesKeepTheirValues` has the listing's symbol table, and checks that each name reaches its value.
- The other tests in that class run the ROM on the 8080 core with a simple keyboard, display memory and tape: the start,
  DUMP, ENTR, SET, SAVE, GET, XEQ and CUST, files by the byte, the escape sequences, the registers the console keeps,
  and most of D7's oddities. There is no Sol machine yet to run it in the debugger.
- The editor's lint is clean (`SolDocumentationIsCleanInTheEditor`, `EveryRepositorySourceIsCleanInTheEditor`), and the
  code uses the current names (`ConvertedSourcesUseCurrentNames`).
