# The VIO-C's firmware and characters: conversion log

`src/Retrocore.Machines.Imsai/Roms/Viorom.asm` and the eight files it includes are the 2 KB of firmware on IMSAI's VIO-C
video board, SMP/80.0 of June 1, 1977: a terminal and a system monitor. `VioCharacters.asm` is the board's 3 KB character
generator. Both were written in the maintained style from the start. The documents cited are VIOFM77, IMSAI's source of
the firmware, and VIOD77, the manual of the VIO-D, a later board of the same design.

No license to copy either was found. [The plan](../backlog/Imsai8080.md) that the owner had started lists the firmware
among its SDK sources (decision 7 and phase 8).

## Sources

- **The firmware's** bytes are those of IMSAI's own assembly of its source, `VIOFM1.HEX`, in deramp.com's archive of S-100
  documents, which the source builds byte for byte. z80pack carries a copy of the source with
  some names changed, which assembles to the same bytes; the names here are IMSAI's. The comments are the SDK's own, worked out from the code.
- **The characters** were transcribed from the pictures in the manual's appendix 1, which IMSAI's CHARGEN program printed
  from the chips. The addresses are those of the manual's tables III-2 and III-3 and of CHARGEN, whose listing is there too.
  No dump of a chip was found to compare.

## Decisions

- D1. The firmware's root, `Viorom.asm`, has the entries that programs call, and includes the equates, the terminal, its
  control codes, its tables, the monitor, its commands, its cassette commands, and its console, in address order.
- D2. All 195 names that IMSAI's symbol table gives are kept with `Also:`, on locals too.
- D3. The unused bytes after the monitor's console are 0, as in IMSAI's assembly.
- D4. Faults and oddities are documented, not fixed:
  - the monitor's H command, which loads Intel hex, takes the sum of a record's bytes for each byte, and overwrites its
    count, so it can't load a tape (`Commands::LoadHex`);
  - L and X with addresses can't load a file that has no header, as they read the type of its first record twice
    (`Tape::Load`);
  - the monitor's T command doesn't test the byte at the end address, and with one address goes on from there until a
    byte fails or a key is pressed (`Commands::Test`);
  - a single digit typed for the monitor's E command joins the old byte's low digit instead of replacing it
    (`Commands::Enter`);
  - a G where the H command wants a digit reads the cassette instead of stopping (`Commands::ReadHexByte`);
  - ESC = typed at the monitor's prompt puts the cursor outside the screen (`Commands::EscapeSequence`);
  - a program's own table of escape sequences is searched for the character that has just come, not for the one after the
    ESC, which names the sequence (`Terminal::Escape`);
  - after a return to the top, the cursor can land on a protected character (`Controls::Forward`);
  - in the text modes, the cursor can't be seen on a character that is reversed already.
- D5. The manual's figure III-22, an example of how to program a character, draws the 7 with its slant a row higher
  than appendix 1's picture does. The picture is the one here, as it was printed from the chips.
- D6. Six scanned characters were checked by eye where the page is marked or faint. The block and the line graphics are
  each checked to be the sum of the characters for their single bits.

## Checks

- `ImsaiVioSourceTests` pins both digests, compares the firmware with `viofm1.hex` when `RETROCORE_IMSAI_ROMS` names a
  folder that has it, checks that each historical name reaches its value, and checks the graphics.
- `ImsaiVioTests` runs the terminal's codes and the monitor's commands on the machine, the H command's fault included, and
  CP/M 2.2 and IMDOS on the screen.
- The editor's lint is clean (`ImsaiDocumentationIsCleanInTheEditor`, `EveryRepositorySourceIsCleanInTheEditor`), and the
  code uses the current names (`ConvertedSourcesUseCurrentNames`).
