# The Panasonics' Kanji and music ROMs: conversion log

Three ROMs that Panasonic's FS-A1WX (1988), an MSX2+, and FS-A1ST (1990), an MSX turbo R, add to an MSX's. The sources are
in `src/Retrocore.Machines.Msx/Roms/` beside [the BIOS's and BASIC's](Msx.md), and assemble byte for byte to the ROMs
(`MsxRomSourceTests`):

| Source | What | FS-A1WX's dump | FS-A1ST's |
| --- | --- | --- | --- |
| `KanjiDriver.asm`, `Kanji/` | The Kanji driver, 32K at `$4000`-`$BFFF`, slot 3-1 | `a1wxkdr.rom` | `a1stfirm.rom`, from `$74000` |
| `FmMusic.asm`, `Music/` | The FM BIOS and the FM music of BASIC, 16K at `$4000`-`$7FFF`, slot 0-2 | `a1wxmusp.rom` | `a1stfirm.rom`, from `$7C000` |
| `KanjiCharacters.asm`, `Characters/` | The shapes of 8,192 characters, 256K behind ports `$D8`-`$DB` | `a1wxkfn.rom` | `a1stkfn.rom`, the same |

`MODEL` chooses the version of the first two, 4 (`MODEL_FSA1WX`) or 5 (`MODEL_FSA1ST`). They share `Constants.asm`,
`WorkArea.asm`, `BiosCalls.asm` and `BasicCalls.asm`, and `Logo.asm`, which is in the FS-A1WX's Kanji driver and the
FS-A1ST's FM music.

## Sources and citations

- **MSXDP**, the MSX-Datapack: the statements of the Kanji driver and of the FM music, the Kanji driver's functions in the
  extended BIOS, the FM BIOS's entries, the data of its songs, and the turbo R's entries in the BIOS.
- **MSX2TH** and **MSXTDB**, for the BIOS, the work area and the hooks, and **MSXTRH** for the V9958's registers
  and the turbo R's entries in the BIOS.
- The character codes: JIS X 0208 and shift JIS.
- The YM2413's application manual, and the machines' service manuals for the ports and the slots.
- Our own reading of the code for everything else: nearly all of the names, and all of the comments.
- Not used: any other disassembly or source of an MSX's ROM.

## How it was done

A script followed the code from the headers, the tables of statements and hooks and the entries, and wrote a first text
from names and comments kept beside it. The FS-A1WX's was read first. The FS-A1ST's was then lined up with it, instruction
by instruction, and what differs went into `.if` blocks. The characters were drawn from the bits. From here all of it is
maintained by hand.

`ThePanasonicsRoutinesKeepWhatTheySay` runs a BASIC program with most of the statements while the debugger compares what
each routine keeps with its `Keeps:`.

## Decisions

The IDs are MSXP. [Msx.md](Msx.md#decisions)'s hold too.

- MSXP-1. Few documents name anything inside these ROMs, so the names are the SDK's. `Also:` has the documents' names for
  the BIOS, the work area and the FM BIOS.
- MSXP-2. BASIC's routines that these call by address are in the scope `Basic` of `BasicCalls.asm`, as the BIOS's entries
  are in `Bios`. They have the addresses of the SVI-728's BASIC, which every later MSX kept.
- MSXP-3. A character has eight lines of text, two rows of dots in each: `'` for the upper row, `.` for the lower and `:`
  for both, so that it looks as it does on the screen. Six characters are side by side.
- MSXP-4. `KanjiCharacters.asm` is assembled for the 8086, as the assembler has 64K of addresses for the Z80. It is data
  alone.
- MSXP-5. The dictionary is bytes, a line for each reading, with the reading in Roman letters in a comment.

## What was found

The Kanji driver:

- When CTRL+STOP ends the printing, the routine after it clears a bit through an `IX` that no longer points to the driver's
  work.
- `HalfKana`'s entry for vu is be's.
- With an MSX-JE, the full-width hiragana that already wait in the key buffer when it starts to take the keys become
  half-width katakana. One that has its sound mark in the same character, such as ga, loses it.
- In the conversion of Roman letters, a doubled consonant is converted, but the function says that not everything was; QA
  isn't converted; a text of 256 letters or more fails; and one that gives more than 128 characters overwrites its start.
- The sub ROM of the FS-A1WX calls the logo in slot 0, where BASIC is, and not in the Kanji driver's slot, so the logo there
  seems never to show.
- `CALL KANJI` needs its mode as a digit: a variable is a syntax error.

The FM music:

- After `MSTOP` the repeats of a song stay as they were, so `TSTBGM` still says that it plays.
- In a song's data, `$80` turns the sustain on and `$81` off: the MSX-Datapack has them the other way round.
- `CALL TEMPER`'s just temperaments go from the key of C down to C sharp: 11 is B's. The MSX-Datapack has 11 as C sharp's,
  and so on up to 21 as B's.
- `CALL VOICE(*)` goes wrong: the routine returns with the text's pointer on the stack, so the processor runs the program's
  text as code.
- `{` has a test for a tuplet that is still open, which never fails, as `LD` doesn't change the flags. A `{` in another is
  refused all the same, when the outer one's notes are counted.
- `@V` in an FM string writes the drums' volumes even without the rhythm.
- `X` must be the last command of a string.
- On the FS-A1ST, `CALL PAUSE`, `CALL PCMPLAY` and `CALL PCMREC` work before `CALL MUSIC`; the other statements don't. After
  the rate, `CALL PCMREC` takes the level that starts it, so `S` alone there is a variable: it is `,,,S`.
