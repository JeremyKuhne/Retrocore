# The Super Serial Card's firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/SuperSerial/SuperSerialCard.asm` and the eight files it includes: the 2 KB ROM of
Apple's Super Serial Card, 341-0065-A, which assembles byte-identically to its dump (SHA-256 `4FA1323B...E2AA`). It was
written in the maintained style from the start, from the listing in Apple's manual. Document cited: SSCM81.

## Sources

- **SSCM81**, Apple's *Super Serial Card Installation and Operating Manual*, has the whole firmware as a listing in its
  appendix A, with Apple's names and comments, and the ports, switches and screen holes in chapter 4 and the same
  appendix. Every name in the listing for something the source defines is that definition's `Also:`.
- **The ROM dump** (`341-0065-A.bin`). It has $C2 at $CEFF, where the listing ends with 0; the firmware never reads it.

## Decisions

- S1. **One root in address order**: the shared pages from $C800 in files by subject (setting up and Pascal, BASIC,
  terminal mode, the line, the screen, the commands), then the card's own page, assembled at $C700 with `.logicalorg`,
  its place in the ROM. The debugger moves that page's source to the slot the card is in.
- S2. **The entries Pascal 1.0 calls by address**, $C800, $C84D and $C9AA among them, are `.assert`ed where they stand, as
  are the page's identification bytes and Pascal 1.1's table.
- S3. **The screen holes** are equates less $C0, as the code indexes them with X = $Cn. One that means something else in
  communications mode (`ScreenEntry`, `HeldCharacter`) or in P8A emulation (`SentCount`) has a second name, as the listing has in its comments.
- S4. **Page zero** keeps the Monitor's names underneath: each of the five bytes it borrows is an equate of the Monitor's
  variable, with the card's use of it.
- S5. **The switches' bits** are read as 0 for on, as the hardware gives them, so each constant says what the switch being
  off means.
