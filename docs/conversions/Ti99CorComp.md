# CorComp's disk controllers' ROM: conversion log

`src/Retrocore.Machines.Ti99/Roms/Ti99CorComp.asm`, with the later version's routines for sectors in
`Ti99CorCompSectors.asm`, the earlier one's in `Ti99CorCompSectors1986.asm`, and TI's loader in `Ti99Utilities.asm`:
the 16K device service routine of CorComp's double-density disk controllers for the TI-99/4A, two banks at
`$4000`-`$5FFF`. `CORCOMP` 1989, the usual one, gives MAME's `ti99_ccdcc` set, `ccdcc_v89.u3` and then `ccdcc_v89.u4`,
and 1986 its `ti99_ccfdc` set, `ccfdc_v89mg.u1` and then `ccfdc_v89mg.u2`, both byte for byte (`Ti99RomSourceTests`).
The years are those of the dates in the ROMs: `231086` and `180986` in one, `170489MTR` in the other.

## Sources and citations

- **CC9900**, CorComp's manual ([Bibliography](../Bibliography.md)): the devices, the `CALL` statements and
  `DELETE "LD-CMDS"`. It says nothing of the hardware.
- **TIDISKSW** and **TIDISKGPL**, TI's specifications of its own controller's software, which this one's follows.
- **WD279X**, Western Digital's data sheet, for the controller's commands, and the card's emulation
  (`Ti99CorCompController`), whose CRU bits were read from this ROM.
- **TIEA81**, the Editor/Assembler manual: the peripheral access block, the loader and the utilities.
- Our own reading of the code for the rest. No published disassembly was used.

## How it was done

The first bank is TI's disk controller's code, nearly instruction for instruction, at other addresses. A script matched
it with [`Ti99Disk.asm`](Ti99Disk.md) and carried over the names, and the comments that hold here too; each routine that
differs was read and written anew. The second bank was read whole. The 1986 version was then compared with the 1989 one
in the same way. From here all of it is maintained by hand.

## Decisions

The IDs are TICC.

- TICC-1. The names are ours, or `Ti99Disk.asm`'s for the same code.
- TICC-2. The variables in the scratchpad have their addresses as names, where TI's source has offsets from R9: this
  code uses them both ways.
- TICC-3. The banks are one image, the first and then the second, which `.logicalorg` puts at the same addresses.
- TICC-4. The two versions share one source, with `.if` where they differ. Their routines for sectors have too little in
  common for that, so each has its own file.
- TICC-5. TI's loader for assembly programs and its utilities are also in Myarc's ROMs, so they are in
  `Ti99Utilities.asm`, which all three include.

## Where the versions differ

The later version corrects the check of a program's length when its last sector is full, a program of no bytes, a
name that goes at the end of a full index, statements in GROM below `$8000`, and the place of the loader's table of
names. But after a statement in GROM it goes on at an address whose low byte is left over from something else. The
earlier one has a line on the console's title screen.

## Open questions

- What the bytes are that nothing in the ROM reads, marked in the source, but for the dates.
