# The Altair 8800's boot PROMs: conversion log

`src/Retrocore.Machines.Altair/Roms/Dbl.asm` and `Mbl.asm`: MITS's disk boot loader 4.1 (DBL, `$FF00`) and multi-boot
loader (MBL, `$FE00`), 256 bytes each, which assemble byte-identically to the PROMs (SHA-256 `9BC8CF7E...6D7BD1` and
`041E7316...218B3B`). They were converted on 2026-12-25 from the SDK's own sources, which had the disassemblies' labels
in capitals or in other words. Documents cited: DBL41, Martin Eberhard's disassembly of DBL, and MBLGH, Geoff
Harrison's of MBL.

## Decisions

- D1. One file each. Each PROM is short, and a launch may take its source from a folder with only one of them
  (`sdkRoms`), so the ports that both use are defined in both, by the same names, rather than in an include.
- D2. All 13 of MBL's labels are kept with `Also:`, on locals too, and 47 of DBL's 67 names. The other 20 are equates
  for ports and bits that the loader doesn't use, and OFFSET, which `.logicalorg` replaces. `Dbl.asm`'s comment names
  them.
- D3. MBL's disassembly gives its ports and constants as numbers, so their names are the SDK's: the names `Dbl.asm` has
  where both use one. The two set up the 88-2SIO differently, dividing its clock by 1 in DBL and by 16 in MBL.
- D4. DBL's names for the loader have the addresses it runs at (`$2C00`), where the disassembly has the PROM's and
  takes OFFSET from each. RCODE, the loader in the PROM, is `LoaderImage`.
- D5. A sector is the structure `Sector`, of the 134 bytes that the loader reads of 137, and an entry of MBL's table is
  `TapeDevice`, made by the macro `DefineDevice`.
- D6. An error's code is loaded by two instructions, the first followed by `$01`, an LXI B that skips the second. The
  second starts a routine of its own (`MemoryError`, `DeviceError`), as it is jumped to, with an assertion that it
  follows.
- D7. Where the disassemblies' comments don't fit the code, the code is followed: DBL's sets the 88-4PIO's section B as
  outputs, not inputs, and MBL's 14 bytes under the top of RAM are not the stack's, which grows under the reading
  routine it builds, but unused.
- D8. What MBL's `$04` to port `$27` does is not known, nor for certain what the port is. The comments say what is
  likely, and that it isn't known.

## Checks

- `AltairDiskTests.PromSourcesMatchThePromDigests` pins the digests, `PromSourcesMatchTheDumps` compares with the dumps
  when they are there, and `ListingNamesKeepTheirValues` checks that each name reaches its listing's value.
- `DblsLoaderMapsToItsSourceInRam` checks the loader's lines in the debugger, `ATapeLoadsThroughMbl` loads a tape, and
  `BootsThroughDbl` boots four disks when their images are there.
- The editor's lint is clean (`AltairDocumentationIsCleanInTheEditor`, `EveryRepositorySourceIsCleanInTheEditor`), and
  the code uses the current names (`ConvertedSourcesUseCurrentNames`).
