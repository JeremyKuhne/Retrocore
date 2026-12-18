# EOS: naming log

`src/Retrocore.Machines.Coleco/Roms/Eos.asm`: EOS 6, the Coleco Adam's Elementary Operating System, the first half of
MAME's `adam` set's `eos 6 rev 57 08dd.u22` (the chip's second half is SmartWriter's last 8K). SmartWriter's boot
code copies it to RAM at `$E000` and starts it at `$FC30`, so the source assembles at `$E000`; it assembles byte for
byte to the chip's first 8K (`ColecoRomSourceTests`). Like [OS7's](Os7.md), its labels are **named but not yet
converted** to the maintained style ([ConvertingSources.md](../ConvertingSources.md)): each documented name is
Coleco's own. The whole of it is named and documented; converting it, with a rename table for the owner to review,
is a later step.

## Sources and citations

- **ADAMTRM**: Coleco's ADAM Technical Reference Manual, preliminary release (1984), as archive.org's OCR text of it
  ([Bibliography](../Bibliography.md)). Section 4.1.7 lists EOS's entry points and their addresses, section 4.1.8 the
  error codes, and the EOS symbol table the RAM's names. Only names and addresses come into the source, with facts
  about the routines read from their code. The copy is poor: the names are partly in
  Cyrillic letters and the addresses misread, so each was read against the code (see EOS-2).
- **SDK**: names made for this source where the manual has none, in Coleco's style (upper case with underscores):
  the routines' internal labels, the console's control actions, the directory template's entries and the RAM the
  manual doesn't name.
- **CVPG**: `CTRL_PORT_PTR` and `DATA_PORT_PTR`, OS7's operand bytes that `PORT_COLLECTION` reads ([Os7.md](Os7.md),
  OS7-3).
- Not used: archive.org's `coleco-adam-technical-manual-eos6-os7`, which holds Coleco's EOS listing. The plan
  ([ColecoAdam.md](../backlog/ColecoAdam.md), phase 7) writes the SDK's own sources and doesn't follow it.

## How it was done

1. **Tracing the code.** The SDK's disassembler, with hints, traced from the jump table's 101 entries at `$FC30`,
   the console's control actions (a table of addresses at `$F81A`) and the special effects' return address. Three
   pieces no entry reaches were added by hand: `RD_CH_DEV`, a copy of `START_PR_CH`, and an end of `READ_FILE`. What
   is left as data is the tables, the directory template, the RAM images of the vectors, memory maps and ports, and
   the `$FF` filler.
2. **Naming.** The manual's names first: the entries and the variables. Then each routine, table and label, read
   from its code.
3. **Writing the source.** A script wrote the source from the trace, the names and the doc blocks; from here it is
   maintained by hand. Each step was assembled and compared with the chip.

## Decisions

The IDs are EOS.

- EOS-1. A jump table entry keeps the manual's name, with its underscore (`_OPEN_FILE`), on its `JP`. The routine it
  jumps to has the name without the underscore (`OPEN_FILE`), or, for the entries with no underscore (the video,
  controller, sound, memory and arithmetic ones, most of them OS7's routines adapted), `DO_` and the name
  (`DO_WRITE_VRAM`, `DO_DECLSN`), as OS7's source names an entry's code. (In OS7's own source, `DECLSN` to `ADD816`
  have no jump table entry, so the routine itself has the name.) `CYA` and the other entries EOS lacks go to
  `NO_SUCH_ENTRY`.
- EOS-1a. The manual's tables cut names at 15 characters, an entry's underscore included (`_START_RD_1_BLO`,
  `RD_TAPE_RET_CO`, `WR_SPR_ATTRIBUT`, `PERSONAL_DEBOUN`, `PTR_TO_LST_OF_S`); the source writes them whole
  (`_START_RD_1_BLOCK`, `PTR_TO_LST_OF_SND_ADDRS` as OS7's). `_RD_DEV_DEP_STAT` is completed the same way.
- EOS-2. Where the code shows the manual's pairing of name and address wrong, the name follows the code, and the
  entry's doc block says what the manual has: `$FCE1` deletes a file and `$FCED` trims one, and `$FCD8` sets the
  date and `$FCDB` gets it (the manual pairs both the other way). The names at `$FC3C` (`_DLY_AFT_HRD_RES`) and
  `$FC75` (`_RD_RET_CODE`, whose place in the manual's alphabetical list fits it) are readings of a poor copy, and
  their doc blocks say so.
- EOS-3. EOS's variables above its code (`$FD60` up) are equates; the chip holds `$FF` there, which the source
  writes as `.res`. The vectors, memory maps and ports below `$FC30` are in the chip, so they are labelled data.
- EOS-4. The variables the manual names keep its names, even where they read oddly (`LINEBUFFER_`, `FILE_NUMBR`).
  Where two names share an address, as `EOS_STACK` and `SPIN_SW0_CT` at `$FE58`, both are equates and each
  instruction uses the one it means; two labelled data names (`SWITCH_TABLE` and `MEM_CNFG00`, `PORT_TABLE` and
  `MEM_SWITCH_PORT`) are both labels. A byte within a named variable is written as an offset from it
  (`CURSOR + 1`, `NEW_HOLE_START + 2`).
- EOS-5. Offsets into the FCBs, directory entries, PCB and DCBs stay numbers (`[IX+$18]`), as in OS7's source; the
  doc blocks give what the routines read and write. Error codes stay numbers too, and the source's header lists
  them.
- EOS-6. Without dumps (or with `roms: sdk`) the Adam runs this source's build, with SmartWriter's and the 6801s'
  builds (2026-12-18; at first SmartWriter had no source, so the Adam needed its dumps). When the EOS chip the Adam
  runs is the one the source assembles to, the debugger shows EOS's source for each statement whose bytes RAM holds
  at its address (not only when all of EOS is there). ([SmartWriter.md](SmartWriter.md)'s SW-7 says the same of
  SmartWriter.)
