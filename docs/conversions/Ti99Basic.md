# The TI-99/4A's and the TI-99/4's console GROMs 1 and 2, TI BASIC: naming log

`src/Retrocore.Machines.Ti99/Roms/Ti99Basic.asm`: the second and third of the TI-99/4A's three console GROMs
(`G$2000`-`G$37FF` and `G$4000`-`G$57FF`), in GPL. They assemble byte for byte to MAME's `ti99_4a` set's
`994a_grom1.u501` and `994a_grom2.u502` (`Ti99RomSourceTests`), and with the symbol `TI99_4` 1 to the TI-99/4's,
`994_grom1.u501` and `994_grom2.u502` of the `ti99_4` set.

## Sources and citations

- **TIGPL**, the GPL Programmer's Guide ([Bibliography](../Bibliography.md)): the language, a GROM's header, the
  peripheral access block, and the scratchpad's and floating point's names.
- **TIEA81**, the Editor/Assembler manual: the scratchpad (24.3.1), and the peripheral access block's flags and errors.
- [`Ti99Console.asm`](../../src/Retrocore.Machines.Ti99/Roms/Ti99Console.asm), our source of the console ROM, which has
  the rest of TI BASIC: what it asks of these GROMs, its tables of statements and values, and the layout of symbols
  and of the value stack.
- Our own reading of the code, for everything else. No published disassembly was used.

## How it was done

As the [console GROM 0's](Ti99Monitor.md). The entries were the header's, those in the tables, and the addresses that
the console ROM and GROM 0 go to. From here it is maintained by hand.

## Decisions

The IDs are TIBAS.

- TIBAS-1. The two GROMs are one source, since each calls the other. The 2K between them, where a GROM has no memory,
  is zeros in the assembly.
- TIBAS-2. Each GROM has tables of branches at fixed addresses, by which the other one calls it. They are the
  procedures `BasicEntries`, `EditorEntries`, `FileEntries` and `ProgramEntries`, and a label in them has a name of its
  own that is short, with a link to the routine.
- TIBAS-3. The routines of statements are named `Statement`, `Function`, `Value` or `Call` and the word in BASIC, so
  that `Print` or `Clear` alone isn't a name that others' sources would see.
- TIBAS-4. The tokens that the console ROM's source names have its names, and the others follow their pattern.
- TIBAS-5. A scratchpad byte that routines use for different things has a name in each routine, as in GROM 0
  (TIMON-3). Only those with one use everywhere are at the top of the source.
- TIBAS-6. The messages are written with the macro `messagetext`, which adds the length and the screen's offset of
  `$60`.
- TIBAS-7. The TI-99/4's TI BASIC is the same program two years earlier, with `.if TI99_4` where it differs. What a user
  sees of that: no small letters, no keys that repeat, no warning after an `OLD` that failed, and a value stack that
  starts lower. Where the 99/4 has different instructions for the same work, the source has both.
- TIBAS-8. The Equation Calculator runs on TI BASIC's routines, which look at `CalculatorRuns` where they do something
  else for it.

## Open questions

- What the bytes at `Unused2FAB`, and in the TI-99/4A's at `Unused37B0`, `Unused37FA`, `Unused4D86` and `Unused57EE` and
  in the TI-99/4's at `Unused55C5`, are, which aren't zeros. Nothing in the console's ROM or GROMs reads them.
