# The TI Extended BASIC cartridge: conversion log

Version 110 of TI Extended BASIC (PHM 3026), the cartridge for the TI-99/4A and the TI-99/4:

- `src/Retrocore.Machines.Ti99/Roms/Ti99ExtendedBasic.asm`: its four GROMs, of 6K each at `G$6000`, `G$8000`, `G$A000`
  and `G$C000`, in GPL.
- `Ti99ExtendedBasicRom.asm`: its 12K of ROM, the 4K at `$6000` and the two banks of 4K at `$7000`.
- `Ti99ExtendedBasicEquates.asm`: the variables, constants and tokens that both use.
- `Ti99ExtendedBasicUtilities.asm`: the TMS 9900 code that `CALL INIT` copies from the last GROM to the memory
  expansion.

They assemble byte for byte to the cartridge's chips (`Ti99RomSourceTests`): the ROM's two dumps of 8K, each with the 4K
that both banks have and one bank, and the GROMs' of 32K, with 6K in each 8K.

## Sources and citations

- *TI Extended BASIC*, the cartridge's manual, and its addendum ([38] of [the TI-99/4A's documents](../Ti99.md)): the
  statements, functions, subprograms, messages and error codes.
- **TIGPL**, the GPL Programmer's Guide ([Bibliography](../Bibliography.md)): the language, a GROM's header, the
  peripheral access block, and the scratchpad's and floating point's names.
- **TIEA81**, the Editor/Assembler manual: the errors' names and numbers, the utilities' (`VSBW`, `STRREF`, `LINK`), the
  names of the ROM's routines that `XMLLNK` reaches, and the format of the object files that `CALL LOAD` reads.
- Our sources of the console's ROM and GROMs ([`Ti99Console.asm`](Ti99Console.md), [`Ti99Monitor.asm`](Ti99Monitor.md)
  and [`Ti99Basic.asm`](Ti99Basic.md)), whose routines and variables the cartridge uses, and whose TI BASIC it is a
  later version of in part.
- Our own reading of the code, for everything else. No published disassembly or source listing was used.

## How it was done

The code was found from the headers, the tables of branches and of tokens, and the addresses each part goes to in the
others, and then read routine by routine. From here it is maintained by hand.

## Decisions

The IDs are TIXB.

- TIXB-1. The four GROMs are one source, since each calls the others. The 2K between one and the next, where a GROM has no memory, is
  zeros in the assembly.
- TIXB-2. The ROM is one image of 12K: the part both banks have, the first bank, and the second one, which
  `.logicalorg` puts at the first one's address. The debugger shows the source of the bank that is selected.
- TIXB-3. A GROM's table of branches, by which the others call it, is a procedure such as `CommandBranches` or
  `EditorBranches`. The labels of its branches start with `To`, but a branch that nothing needs, an
  endless loop in the cartridge, is named `Unused` with a number.
- TIXB-4. The routines of statements, functions and subprograms are named `Statement`, `Function` and `Call` with the
  word in BASIC, as in TI BASIC's source.
- TIXB-5. A scratchpad byte that routines use for different things has a name in each routine, as in the console's
  GROMs. Those with one use everywhere are in the equates' file, which the GROMs and the ROM share: `Scratchpad` is
  `$00` in GPL, where addresses are the scratchpad's, and `$8300` in the ROM.
- TIXB-6. The errors have TI's names as `Also:` names, from TIEA81.
- TIXB-7. A constant that the ROM takes from the bytes of another instruction, to save space, is written as that
  instruction's address, with its value in the comment.
- TIXB-8. The debugger finds the statements, the errors and the prompt by the names of the labels there, as for TI BASIC.

## What was found

- Three of the GROMs and all three parts of the ROM end with a cyclic redundancy check of the bytes before it: CCITT's
  polynomial, `$1021`, from `$FFFF` on. The second GROM has none, and nothing in the cartridge reads any of them.
- Code in the ROM that nothing reaches: the returns at `Unused3` and `Unused4`, and a test for an argument's
  opening parenthesis in `DoTask`.
