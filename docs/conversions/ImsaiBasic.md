# IMSAI's BASICs: conversion log

`src/Retrocore.Machines.Imsai/Roms/Basic4K.asm` and `Basic8K.asm`, with the files that each includes, are IMSAI's two
BASICs for the IMSAI 8080. The 8K's is version 1.4 of May 19, 1977, and with its switch `LARGE` it is 9K BASIC. Both were
written in the maintained style from the start. The documents cited are IMSB4K and IMSB8K, IMSAI's sources of them.

The sources are copyrighted by IMSAI, and no license to copy them was found. The plan for the machine that the owner had
started on 2026-12-22 has them as SDK sources.

## Sources

- **4K BASIC's** bytes are those of z80pack's `basic4k.hex`. Udo Munk changed that copy in 2008 to use a terminal on the
  SIO 2 as 8K BASIC does. No copy without the change was found. IMSAI's source has no date.
- **8K BASIC's** bytes are those of z80pack's `basic8k.hex`, whose source was typed from IMSAI's manual.
- **9K BASIC's** bytes are what that source gives with `LARGE` on. No dump or tape of it was found.
- The comments are the SDK's own, worked out from the code.

## Decisions

- D1. Each root includes its parts in address order, after the equates.
- D2. The names that the sources define are kept with `Also:`, on locals too, but for those of D3.
- D3. IMSAI's 8K source has two more switches, `CPM` and `HUNTER`, for a version that CP/M loads and for a modified serial
  board. They are not carried, nor are the names that only they use: BOOT, BDOS, TBASE, CSTAT, DDT, INITC, BTSTAT, BTIN
  and BTOUT, and BAUD, BAUD1, BAUD2, BAUDS, SETIT, B110, B300, B1200, B2400 and B9600. Nor are
  UPARR and BACKSL, which z80pack's copy added for two characters, and ROMEN, the program's last byte, which nothing
  uses. Nor is 4K BASIC's ROMEN, the address after the program.
- D4. `LARGE` is 0 unless a build gives it.
- D5. Faults are documented, not fixed. In 4K BASIC:
  - a line put in at an address that ends in `$00` never ends the move that makes room for it;
  - `GOTO` can go to a later line with the same last two digits;
  - a `FOR` with I1 takes the place of a loop with I;
  - `==` is `>`, `END` goes on, `INT` drops the fraction, and a number from .01 to below .1 loses its sixth digit.
- D6. In 8K BASIC:
  - its correction of the first of those faults moves 256 bytes too few when the program goes on for 256 bytes or more, so
    that the line goes into the middle of others (`Commands::InsertLine`);
  - `RND` adds the wrong bytes of its three words (`Functions::Random`);
  - `NEXT I1` isn't found for a loop that isn't run;
  - the rest of the line after such a `FOR` is run;
  - a `NEXT` with a colon after it nearly always gives an SN error if its `FOR` ends its line (`Statements::Next`);
  - `INSTR` from a place after the text's end, other than 1, looks at what is after it in memory (`Texts::Find`);
  - the numbers from 16777216 to 16777219 are read as 0 to 3 (`Conversion::ReadDigits`);
  - `EXP` is wrong from 43 on (`Functions::Exponential`);
  - `INT(-.25)` is 0, and a relation is no value in an expression.

## Checks

- `ImsaiProgramSourceTests` pins the three digests, compares the builds with z80pack's copies when `RETROCORE_IMSAI_ROMS`
  names a folder that has them, checks that each historical name reaches its value, and runs programs that show the
  faults above.
- `ImsaiSoftwareTests` runs the BASICs, and saves and loads 9K BASIC's programs on the cassette.
