# SmartWriter: naming log

`src/Retrocore.Machines.Coleco/Roms/SmartWriter.asm`: SmartWriter, the Coleco Adam's built-in word processor and
its boot code, revision 57: MAME's `adam` set's `alf @1 rev 57 e3d5.u8`, `alf @2 rev 57 ae6a.u20` and
`alf @3 rev 57 8534.u21` (`$0000`-`$5FFF`), then the second half of `eos 6 rev 57 08dd.u22` (`$6000`-`$7FFF`), the
lower 32K at power-on. It assembles byte for byte to those 32K (`ColecoRomSourceTests`). Like [OS7's](Os7.md) and
[EOS's](Eos.md), its labels are **named but not yet converted** to the maintained style
([ConvertingSources.md](../ConvertingSources.md)). Coleco documented none of SmartWriter's names, so every name is
the SDK's own; the routines and the main variables have doc blocks. Converting it, with a rename table for the owner
to review, is a later step.

## Sources and citations

- **SDK**: every routine, label, table, text and variable name, made for this source in Coleco's style (upper case
  with underscores), as EOS's source names what the manual leaves out.
- **ADAMTRM**: the key codes the key table and the handlers test (its keyboard code table: `$80` HOME, `$81`-`$86`
  the smart keys, `$90`-`$97` WILD CARD to DELETE, `$A0`-`$A3` the arrows, `$AC`-`$AF` HOME with an arrow), and the
  names of EOS's entries and variables, which SmartWriter calls and reads by EOS's source's names.
- Not used: archive.org's `coleco-adam-technical-manual-eos6-os7` and any listing of SmartWriter; the plan
  ([ColecoAdam.md](../backlog/ColecoAdam.md), phase 7) writes the SDK's own sources.

## How it was done

1. **Finding the code.** SmartWriter runs from a key table (`WP_KEY_TABLE`) and from addresses its routines push, so
   tracing from its entry points reaches only part of it. A scratch test ran the Adam's SmartWriter through typing,
   each smart key and menu and random walks of keys, recording every address the Z80 ran in SmartWriter's ROMs;
   those, the key table's handlers and a few pieces read by hand were the disassembler's entry points. What is
   left as data is the font, the tables, the texts, the draw lists and the `$FF` filler.
2. **Naming.** Each routine, label, text and variable, read from its code; the texts are named after what they say
   (`TEXT_GETTING_FILE`).
3. **Writing the source.** A script wrote the source from the trace, the names and the doc blocks; from here it is
   maintained by hand. Each step was assembled and compared with the ROMs.

## Decisions

The IDs are SW.

- SW-1. The names are the SDK's, in Coleco's style, after what each routine does: a routine's inner labels add a
  word to its name (`KEY_HOME_UP_FIND`). A key's handler is named after the key (`KEY_HOME_UP` for HOME + up arrow,
  `TOGGLE_HI_LITE` for the HI-LITE smart key); a smart key's label and heading are drawn by `LABEL_I` to `LABEL_VI`
  and `HEADING_I` to `HEADING_VI`, after the keys' Roman numerals.
- SW-2. SmartWriter's calls of EOS use the jump table's names from EOS's source (`_PR_CH`, `_READ_FILE`), and its reads
  of EOS's RAM the variables' names (`CUR_BANK`, `MEM_SWITCH_PORT`), as equates for only those it uses. Where it reads
  a byte within one, it is an offset (`VDP_MODE_WORD + 1`, register 1). The two words before SmartWriter's start,
  which EOS's source names `WP_START` and `WP_ASCII_TABLE`, are labels with those names.
- SW-3. The code SmartWriter copies elsewhere and runs there is assembled where it runs, with `.logicalorg`: the
  boot code at `$80AE` (`LOAD_EOS`, copied with the first page to `$8000`), the memory expander's setup at `$9E2A`
  (`INSTALL_LOW_RAM`), the routines it puts at `$0066` of each RAM bank (`LOW_RAM_NMI`, `LOW_RAM_LDIR`), and the
  paging routines at `$A7C3` (`BLOCK_TO_BUFFER`, `BUFFER_TO_BLOCK`). The copies' lengths stay numbers, with a
  comment where a copy takes more than the routines.
- SW-4. `$8000` is both POLLER's controller buffer (`CONTROLLER_1_JOYSTICK`) and where `BOOT` looks for an
  expansion ROM's signature; each instruction uses the name it means (`EXPANSION_ROM`, `EXPANSION_ROM_START`). A
  number that only looks like an address (a video RAM address, a count, the `$55AA` of the expander's test) stays a
  number.
- SW-5. A label or heading's text follows its `CALL` as a word (`CALL LABEL_V` / `.word TEXT_MOVE`), which the
  routine reads from its return address. Texts are `.byte` strings ending in `ETX`, with `$0D` for a line break;
  TEXT_REPLACE_WITH, which SHOW_REPLACE_PROMPT copies by its length, has none.
- SW-6. SmartWriter's variables in RAM are equates, named after what they hold; where a routine uses a place within
  one, it is an offset from it (`WORKSPACE + $48`, a row on). The cells' flags, the paging blocks' states and the
  print codes (`$13` and `$14` start and end hi-lite) stay numbers, as in OS7's and EOS's sources; the doc blocks
  say what they mean.
- SW-7. Without dumps (or with `roms: sdk`), the Adam builds every chip from the SDK's sources (2026-12-18). When its
  ROMs hold the SmartWriter the source assembles to, the debugger shows SmartWriter's source for each statement whose
  bytes memory holds at its address, the copied code in RAM included.
