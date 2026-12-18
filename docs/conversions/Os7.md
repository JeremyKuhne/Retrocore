# OS7: naming log

`src/Retrocore.Machines.Coleco/Roms/Os7.asm`: OS7, the ColecoVision's 8K ROM, which the Coleco Adam also has. It
assembles byte for byte to MAME's `coleco` set's `313_10031-4005_73108a.u2` and the `adam` set's `os7.u2`, which are
the same chip, and with `PAL` set to 1 to the `colecop` set's PAL chip (OS7-7; `ColecoRomSourceTests`). Its labels
are **named but not yet converted** to the maintained style, as [MBASIC's](Mbasic.md) and [the Model
100's](Model100.md) first were ([ConvertingSources.md](../ConvertingSources.md)): each documented name is Coleco's
own, not a current name with Coleco's in `Also:`. The ROM is named and documented throughout; converting it to the
maintained style, with a rename table for the owner to review, is a later step.

## Sources and citations

- **CVPG**: Coleco's ColecoVision Programmers' Manual, revision 5 (1982), which archive.org calls the Programmer's
  Guide ([Bibliography](../Bibliography.md)). Appendix E lists the jump table's entries at `$1F61`; Appendix F,
  "OS Symbols", the addresses of the entries, of routines such as `DECLSN` and `ENLRG`, of the variables and of
  the cartridge header's fields; Table 10-1 OS7's RAM, the debounce bytes' names among it; and Figure 10-3 the
  cartridge's ROM map. Only the names and addresses come into the source, with facts about the routines'
  parameters, never the manual's text. Its OCR misreads some digits and letters (`FILL_URAM` for `FILL_VRAM`); each
  address was read against the code.
- **SDK**: names made for this source where the manual has none, in Coleco's style (upper case with underscores):
  the routines behind the jump table that Appendix F doesn't name, OS7's internal routines and tables, the font and
  the title screen's logo.
- Not used: archive.org's `coleco-adam-technical-manual-eos6-os7`, which holds Coleco's OS7 listing. The plan
  ([ColecoAdam.md](../backlog/ColecoAdam.md), phase 7) writes the SDK's own sources and doesn't follow it.

## How it was done

1. **Tracing the code.** The SDK's disassembler, with hints, traced from the restarts, the jump table, the
   cartridge vectors OS7 calls through and the Pascal entries' descriptors (each P entry calls `GET_PARAMETERS` with
   a descriptor in BC: a count, then a size per parameter, which is data, not code). The trace reached every
   instruction; what is left as data is the font, the logo, the text, the descriptors, the tables and the `$FF`
   filler.
2. **Naming.** Coleco's names first: the jump table's entries, the variables and the header's fields. Then each
   routine, table and label, read from its code.
3. **Writing the source.** A script wrote the source from the trace, the names and the doc blocks; from here it is
   maintained by hand. Each step was assembled and compared with the ROM.

## Decisions

The IDs are OS7.

- OS7-1. A jump table entry keeps Coleco's name on its `JP` at `$1F61` onward, so a cartridge's call names the entry
  it uses. The routine the entry jumps to keeps Coleco's name where Appendix F gives it one (`ENLRG`, ENLARGE's
  code); otherwise it is `DO_` and the entry's name (`DO_PLAY_SONGS`).
- OS7-2. A Pascal entry's descriptor is written `.word count, sizes`, with `BY_REFERENCE` ($FFFE) for a parameter
  passed as its address, so it reads as `GET_PARAMETERS` reads it.
- OS7-3. `CTRL_PORT_PTR` and `DATA_PORT_PTR`, which Appendix F lists, are the operand bytes of `READ_VRAM`'s
  `OUT [VDP_CONTROL],A` and `LD C,VDP_DATA`, the video display processor's port numbers; the manual gives only
  their addresses. They are written `CTRL_PORT_PTR = * - 1` after the instruction.
- OS7-4. VRAM addresses OS7 loads as immediates stay numbers, not labels, even where one equals a ROM label's
  address: they are video RAM, a different space.
- OS7-5. The font is one `.byte` line per character, each with a comment saying which; the logo's patterns and its
  name table are labelled tables.
- OS7-6. Table 10-1 names each controller's ten debounce bytes from `DBNCE_BUFF` with the same names for both
  players (`FIRE_OLD` at $73D7 for player 0 and at $73E1 for player 1). They are offsets from a player's first
  byte (`FIRE_OLD = 0` to `KBD_STATE = 9`), which the debounce routines use with IY.
- OS7-7. The SDK builds the ColecoVision's OS7 from this source when no folder of dumps is named and the
  cache has none, as for the other machines with ROM sources, or with `roms: sdk`. The PAL chip (`colecop`'s
  `r72114a_8317.u2`) differs from the NTSC one in 49 bytes, so the source has a `PAL` switch (0 or 1) that the PAL
  machine sets: `AMERICA` holds 50 (frames a second) for 60, `TITLE_DELAY` loads $0600 for $1700, and the unused
  gaps hold the PAL chip's bytes for $FF, written as data.
