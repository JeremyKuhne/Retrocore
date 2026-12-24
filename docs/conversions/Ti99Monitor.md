# The TI-99/4A's and the TI-99/4's console GROM 0: naming log

`src/Retrocore.Machines.Ti99/Roms/Ti99Monitor.asm`: the first of the TI-99/4A's three console GROMs (`G$0000`-`G$17FF`),
in GPL. It assembles byte for byte to MAME's `ti99_4a` set's `994a_grom0.u500` (`Ti99RomSourceTests`). With the symbol
`QI` 1 it assembles to the 99/4QI's GROM 0, `994qi_grom0.u29` of MAME's `ti99_4qi` set, and with `TI99_4` 1 to the
TI-99/4's, `994_grom0.u500` of the `ti99_4` set, which has the Equation Calculator in `Ti994Calculator.asm`.

## Sources and citations

- **TIGPL**, the GPL Programmer's Guide ([Bibliography](../Bibliography.md)): the language, the header of a GROM and its
  lists (appendix H), the peripheral access block and what the cassette does for each operation (appendix I), and I/O's
  operations (appendix F).
- **TIEA81**, the Editor/Assembler manual: the routines that a program can call in this GROM (section 16.2.2), with
  their names, their arguments and the errors, and the scratchpad of 24.3.1.
- The TMS 9901's, the TMS 9918A's and the SN76489's documents, by way of the console's emulation, for the values sent to
  them.
- Our own reading of the code, for everything else. No published disassembly was used.

## How it was done

As the [console ROM's](Ti99Console.md): the GROM was disassembled from its entries, with each branch followed as far as
the condition that the instruction before it leaves allows, and read whole. A script wrote the source from that and from
the names and comments given by address. From here it is maintained by hand.

## Decisions

The IDs are TIMON.

- TIMON-1. The documented names are `Also:` names of the entries in the table at `G$0010`, and the routines behind them
  have descriptive names of ours.
- TIMON-2. A second `BR` after a `BR` that wasn't taken always goes, since a branch clears the condition. The source
  keeps the `BR` that the GROM has, and `B` is only where the GROM has that.
- TIMON-3. Scratchpad addresses have the names of the console ROM's source where the use is the same, and otherwise a
  name for each use: `$52` is the menu's place on the screen, the place in a device's name and the cassette's character
  offset.
- TIMON-4. `FMT`'s instructions are macros at the top of the source, since the assembler has only the `FMT` opcode.
- TIMON-5. The TMS 9900 code that turns around the bits of characters is in words with the instructions as comments,
  since it runs in the scratchpad and the source is GPL.
- TIMON-6. The coefficients of the functions' polynomials stay as bytes in TI's format, a digit in base 100 each.
- TIMON-7. The errors have the Editor/Assembler manual's meanings (section 18.2: 3 is an illegal operation, 6 a device
  error). The GPL guide's appendix I numbers them differently.
- TIMON-8. The 99/4QI's GROM differs from the 99/4A's in what is under `.if QI`, and every other difference is an
  address moved by it. Its menu doesn't look for programs in the cartridge's ROM. Power-up clears 22 bytes from
  `InterruptFlags` where the 99/4A's clears 8.
- TIMON-9. The TI-99/4's GROM differs from the 99/4A's in what is under `.if TI99_4`. Its power-up sets the
  interpreter's registers R14 and R15, which the 99/4A's console ROM does, and leaves the VDP's register 0 as the VDP's
  reset has it. Its menu takes programs only from GROM, and a digit from the keyboard or any handset, whose code for a
  digit is the number itself. It has no lower case, and six bytes for each small capital.
- TIMON-10. The Equation Calculator's place is GROM 0, but it is TI BASIC's program: its menu item is in GROM 1, and it
  uses TI BASIC's entries. The names it needs from there are in its file, with TI BASIC's names.

## Open questions

- What `Unused138E` and `Unused1784` in the TI-99/4's GROM are.
- What the bytes at `G$0045`-`G$0049` and `G$17FE`-`G$17FF` are. Nothing in the console's ROM or GROMs reads them.
