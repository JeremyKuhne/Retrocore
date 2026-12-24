# The TI-99/4A's and the TI-99/4's console ROM: naming log

`src/Retrocore.Machines.Ti99/Roms/Ti99Console.asm`: the TI-99/4A's 8K console ROM (`$0000`-`$1FFF`). It assembles byte
for byte to MAME's `ti99_4a` set's `994a_rom_hb.u610` and `994a_rom_lb.u611`, a byte of each in turn
(`Ti99RomSourceTests`). With the symbol `TI99_4` 1 it assembles to the TI-99/4's ROM, `994_rom_hb.u610` and
`994_rom_lb.u611` of the `ti99_4` set, with `Ti994Keyboard.asm` for its keyboard. It has been in the maintained style
([AssemblyStyle.md](../AssemblyStyle.md)) since its first version.

## Sources and citations

- **TIEA81**, the Editor/Assembler manual ([Bibliography](../Bibliography.md)): the ROM's routines of section
  16.2.3, the memory, the ports and the keyboard scan of 16.3 to 16.5, the names 24.4.8 lists, and the scratchpad of
  24.3.1.
- **TIGPL**, the GPL Programmer's Guide: what each GPL instruction does, the names of the instructions, and the
  floating-point routines of appendix K with their XML numbers.
- Our own reading of the code, for everything else. TI never published a listing. *TI Intern* and others' commented
  disassemblies were not used ([the machine's guide](../Ti99.md#the-roms)).
- The console GROMs' contents, for the tables the ROM reads there: the keyboards', and TI BASIC's tokens.

## How it was done

1. **Reading the code.** The ROM was disassembled from its vectors, its dispatch tables and its calls, and read
   whole against the GPL guide.
2. **Writing the source.** A script wrote the source from the disassembly and the names, comments and expressions
   given by address, so each step could be assembled and compared with the ROM. From here it is maintained by hand.

## Decisions

The IDs are TI99.

- TI99-1. A documented name is an `Also:` name, and the definition has a descriptive one. Names that are known only
  from other disassemblies aren't given.
- TI99-2. The code saves space by using the words of its own instructions as constants: `coc @Eight, R14` is a
  constant, but `coc @LoadStart, R9` tests the bit that is `li R0`'s opcode. Such an operand is the label of the
  instruction and an offset, and a comment on the line gives the value.
- TI99-3. A table that is indexed from a value above 0 is written as its label less the offset, as in
  `@OneOperandTable - $80(R8)`.
- TI99-4. TI BASIC's scratchpad variables have no documented names, and theirs are ours, from what the code does.
  Their comments start with "TI BASIC:".
- TI99-5. `FloatSign`, `FloatExponent`, `StringPointer` and `NameLength` are second names of scratchpad bytes that
  another routine uses for something else; each routine uses the name of its own use.
- TI99-6. Words are `.dbyt`, since `.word` is little-endian in every dialect of the assembler. `RT` and `NOP`, which
  TI's assembler has as pseudo-instructions, are `b *R11` and a macro.
- TI99-7. The data words after a call, which the called routine reads or returns past, stay in the calling routine.
  Some have a second use as a constant, and then a label.
- TI99-8. The card at CRU `$1B00`, where XOP 0 and the opcodes GPL doesn't have go, is the debugger's: TI's training
  manual for the expansion system lists the address as "99/4 Debugger" (section 1, the CRU map).
- TI99-9. The TI-99/4's ROM has most of the 99/4A's routines, with `.if TI99_4` where they differ, and a routine that is
  in another place in it is there twice. Its keyboard scan shares nothing with the 99/4A's and has a file of its own.
  Constants made of an instruction's bytes come from other instructions in it.
- TI99-10. The TI-99/4 takes keys and joysticks from four remote handsets, which the GPL guide's appendix D describes,
  and whose bytes at `$83C2` the Editor/Assembler manual's 24.3.1 lists. The names around them are ours, from the code:
  the interrupt 12, which has nothing on it in the 99/4A, says that one sends, and twelve bits come four at a time through the
  keyboard's rows.
- TI99-11. GPL's `IO` that reads the CRU doesn't work on the TI-99/4: its routine makes the opcode of `MPY` where the
  99/4A's makes `STCR`'s (`ReadCru`).

## Open questions

- What the word `$001F` at `Unused0454` in the TI-99/4's ROM is. Nothing in the ROM reads it.

- What the TI-99/4A's last two words (`$2A61`, `$A38A`) are. Nothing in the ROM reads them. They match no sum of the
  ROM's words or of either chip's bytes, nor any of the common 16-bit CRCs.
