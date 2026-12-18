# The Adam's keyboard firmware: naming log

`src/Retrocore.Machines.Coleco/Roms/Keyboard.asm`: the program of the Coleco Adam keyboard's 6801, MAME's `adam_kb`
set's `keyboard.u2` (`$F800`-`$FFFF`), an MC6801 in its single chip mode. It assembles byte for byte to that ROM
(`ColecoRomSourceTests`). Like [SmartWriter's](SmartWriter.md), its labels are **named but not yet converted** to the
maintained style ([ConvertingSources.md](../ConvertingSources.md)). Coleco documented none of the firmware's names, so
they are the SDK's own; the routines, tables and variables have doc blocks. Converting it, with a rename table for the
owner to review, is a later step.

## Sources and citations

- **ADAMTRM**: what the firmware does, before the code was read: the keyboard 6801 scans a matrix of columns (its
  outputs) and rows (its inputs), debounces, buffers the characters, and answers the master's Reset and Send character
  (chapter 2, the keyboard); ADAMnet's messages, the type in the high nibble and the device's address in the low, and
  the XOR checksum of a data message (chapter 3); the keyboard's address, `KEYBOARD_ID`, from its listings; the 6801s'
  1 MHz clock and the network's 62.5 kilobaud; and the key codes of its keycode table, which the firmware's tables
  give, CONTROL's included.
- **MC6801RM**: the 6801's registers and their bits (`TCSR`, `TRCS`, `RMCR`, `TX`, `RX`, `OUTCMP`, `TIE`, `TDRE`...)
  by the names its listings use; `P2DATA`, which they don't use, follows `P2DDR`.
- **SDK**: every routine, label, table and variable name, made for this source in the style of EOS's and
  SmartWriter's sources.
- Checked, not used to name: the key places that CONTROL (`$48`), SHIFT (`$50`), LOCK (`$58`) and HOME (`$60`) have
  in the firmware match `AdamKey`'s matrix. No other firmware listing or emulator source was read.

## How it was done

1. **Finding the code.** The vectors and the Adam's tests, run with a scratch hook that recorded every address the
   keyboard's 6801 ran, gave the disassembler its entry points; what is left as data is the tables (the key codes,
   their offsets, the bit masks, the columns, the start-up values, HOME's and the arrows' combinations, the network's
   steps), the status message and the vectors.
2. **Naming.** Each routine, label, table and variable, read from its code and checked against ADAMTRM's description.
3. **Writing the source.** A script wrote the source from the disassembly, the names and the doc blocks; from here
   it is maintained by hand. Each step was assembled and compared with the ROM.

## Decisions

The IDs are KB.

- KB-1. The names are the SDK's, upper case with underscores as in EOS's and SmartWriter's sources, after what each
  routine does; an inner label usually adds a word to its routine's name (`DEBOUNCE_CONFIRM`), and otherwise says
  what happens there (`START_REPEAT`, `NET_LISTEN`). A scratch byte that several routines share is named for its
  main use (`SCAN_COLUMN`), and its doc block lists the others.
- KB-2. A message byte is written as its type and the keyboard's address (`COMMAND_STATUS | KEYBOARD_ID`), the
  types named after ADAMTRM's (CLR is `COMMAND_CLR`). The master also sends type 13, which ADAMTRM doesn't list and the
  keyboard refuses: it is `COMMAND_13`.
- KB-3. The key code tables are one line a matrix column, its eight rows' codes, with the characters as character
  literals and the rest (the smart keys, the editing keys, the arrows) as numbers, ADAMTRM's codes; each line's
  comment names its keys.
- KB-4. The tables of words are `.dbyt`, as the 6801 reads its words high byte first: the start-up table's addresses,
  the columns' data direction bits, the network's steps and the vectors.
- KB-5. The Adam runs the keyboard's dump, or without dumps (or with `roms: sdk`) this source's build (2026-12-18).
  The Adam's debug target loads only its Z80 sources (OS7, EOS, SmartWriter) for debugging, so the debugger doesn't
  show this one.
