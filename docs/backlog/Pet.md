# Backlog: the Commodore PET

Status: **built.** The 2001 and the 4032, their tapes, the 4040 and 2040 drives, every ROM's source, the debugger, the
extension and the Desktop are done ([PET](../Pet.md)). What is left is below.

## Later

- The PETs with a 6545 CRTC: the later ("fat") 40-column board and the 80-column 8032.
- The CBM 8050 and 8250 drives (`.d80` and `.d82`).
- IEEE-488 printers and modems.
- The SuperPET, whose 6809 and Waterloo languages could build on [the 6809 core](../M6809.md).
- The Skip speed for a 2040, for a project's boot from its disk, and for tapes other than one plain program ([tape and
  disk speed](MediaSpeed.md)).
- Named escapes for PETSCII in listings, such as `{CLR}` for `{$93}`. `BasicText` would need the dialect.

## Known gaps

- On the Atari, a PIA flags an interrupt for a level that it drove on CA2 or CB2 itself, when the line goes back to being
  an input. The PET's PIAs, and the Apple-1's, CoCo's and OSI 400's, share the code but don't do it
  (`Pia6821.FlagsOwnC2Output`), as whether their chips do hasn't been checked.
- BASIC 1 is not tested with a disk drive. BASIC 2 is the first whose IEEE-488 routines work with
  disk drives.
- The debugger runs DOS 2.0's second revision in a 4040. `Cbm4040Roms` can load the first, but no launch option
  chooses it.
- The 3040, the 2040's European name, is not offered. MAME's `c3040` has the same ROMs, so it would only be a label.
