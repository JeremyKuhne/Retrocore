# The Amstrad CPC's ROMs: conversion log

`src/Retrocore.Machines.Cpc/Roms/Firmware/Firmware.asm`: the firmware of the Amstrad CPC 464, 664 and 6128, the lower
16K ROM, which is the first half of MAME's `cpc464.rom`, `cpc664.rom` and `cpc6128.rom`. It includes the constants, the
variables and the firmware's packs, one file each. `MODEL` is 464, 664 or 6128, and each build is byte for byte that
computer's ROM (`CpcRomSourceTests`).

`src/Retrocore.Machines.Cpc/Roms/Basic/Basic.asm`: Locomotive BASIC, the upper 16K ROM and the second half of the same
files. It is version 1.0 for the 464 and 1.1 for the 664 and 6128, with the same `MODEL`.

The disk ROM AMSDOS isn't written yet.

The copyright is Amstrad's and Locomotive Software's. Amstrad's Cliff Lawson wrote in 1999 that emulators may carry the
CPC's ROMs, with the copyright messages as they are, and asked for this note: Amstrad have kindly given their permission
for the redistribution of their copyrighted material but retain that copyright. For the parts that are Locomotive
Software's he said to ask them. The owner's decision to have sources for all ROMs is in
[ConvertingSources.md](../ConvertingSources.md).

## Sources and citations

- **SOFT968**, Amstrad's *CPC 464/664/6128 Firmware* manual: the names of the entries of the firmware jump block, the
  indirections, the high kernel and the restarts, which are in `Also:`, and what each entry takes and gives.
- **SOFT157**, Amstrad's *Amstrad BASIC: The Complete Technical Specification*: what BASIC 1.0's statements, functions
  and errors do. It has nothing on how the ROM does them.
- *The Anatomy of the CPC's*, for facts: where some of the firmware's variables are.
- Our own reading of the code, for everything else: how it works, all the comments and the names.
- Not used: any disassembly of the ROMs that is online.

## How it was done

A script followed the 6128's code from the restarts, the interrupt, the jump blocks and the tables, and read the numbers
that follow a call in the arithmetic. The other two ROMs were aligned with it, routine by routine: the 664's is nearly
the 6128's, moved by some bytes, while the 464's has routines and whole parts of its own. The code was then read routine
by routine, and a script wrote the first text from the names and comments, with `.if` where the models differ. From here
all of it is maintained by hand.

Another script followed every path through each routine, calls included, in all three builds, and compared the registers
that come back with those that `Keeps:` names.

BASIC was done in the same way, with the tables of statements, functions, operators and keywords as the starts of its
code. The debugger then checked the contracts of its routines while programs ran on the 464 and 6128.

## Decisions

The IDs are CPC.

- CPC-1. One source has the three models. What only one or two have is in `.if MODEL`, with a routine's comment inside when
  it is different.
- CPC-2. The names are the SDK's, after what each routine or variable does. The manual's are in `Also:`, with `_` for the
  space in a name such as `TXT OUTPUT`.
- CPC-3. Each pack is a scope, and so are its variables. The variables that the models share keep their order
  within a pack, and most have the same distance from its start. The others have an address for each model.
- CPC-4. A jump in the RAM that the firmware goes through is named after what it does, with `Jump` at the end.
- CPC-5. The high kernel is assembled where it is in the ROM, for the addresses at which it runs in the RAM. The debugger
  shows it there.
- CPC-6. A number in the arithmetic is five bytes with its value after it.
- CPC-7. The font is drawn in rows of `#` and `.`, as the SDK's others are.

- CPC-8. BASIC's variables are all in `WorkArea.asm`, in the scopes of the modules that use them.
- CPC-9. A token is named after its keyword, in `Token`, and a function after its own, in `Function`.
- CPC-10. The bytes that nothing uses, at the ends of BASIC 1.1's parts, are written as they are in the ROM.

## What was found

These are in the code as it is, and the comments at their places say so. In the firmware:

- **The 464's `LargestWithSign` has no `RET`** and goes on into `Compare`. A result that is too large can so leave the
  carry set for a negative number, as if it were right. The 664 and 6128 have it corrected.
- **The 464's `SignOfInteger` looks only at the low byte** of a positive number, so that 256 gives 0.
- **On a 464 a negative number to the power 1 loses its sign**: the sign is put back in the wrong place.
- **A sound without a volume envelope starts with twice its volume on a 464**, modulo 16.
- **The key that changes between inserting and overwriting ends the editing** on a 664, and on a 464 if the line is empty:
  its routine leaves the carry as `Obey` had it by chance. The 6128 has an `OR A` more.
- **An express asynchronous event runs only once on a 464**: when the interrupt calls it, its kick isn't taken off its
  count. The 664 and 6128 do that.
- **Control code $13 with the cursor in the screen's top row** clears the window's columns down the whole screen.
- A late bit in a tape's leader or trailer isn't noticed when it is written.
- The 464 and 664 have a text, "Copyright", that nothing prints.

In BASIC:

- **BASIC 1.0's table of the items of PRINT has one entry less than its count.** The search reads the first bytes of the
  next routine as the fifth, which would match only token $CD.
- **A jump in BASIC 1.1's search for a FOR goes to the next instruction**, so the frame of a WHILE is compared as well.
  Its address never is that of a variable. BASIC 1.0 leaves these frames out.
- The 6128's BASIC says that it is 1.1, as the 664's does, but its ROM's header has version 1.2.
- **KEY on a 464 checks its key code against the wrong limit.** It puts 32 in A, but the routine takes the limit in B,
  which still has the high byte of KEY's own address, $D4.
- **SGN gives 0 on a 464 for the integers 256, 512 and so on**, as it uses the firmware's `SignOfInteger`.
- BASIC 1.0 has two routines and a few bytes at its end that nothing uses.
