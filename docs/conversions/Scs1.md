# IMSAI's Self-Contained System: conversion log

`src/Retrocore.Machines.Imsai/Roms/Scs1.asm` and the files it includes are SCS-1, revision 2 of October 6, 1976: the
monitor, line editor and assembler that IMSAI published for the IMSAI 8080, in 4 KB at `$0000`. It was written in the
maintained style from the start. The document cited is SCS76, the listing in the *IMSAI 8080 User Manual*.

The manual is copyrighted by IMSAI, and no license to copy the program was found. The plan for the machine that the
owner had started on 2026-12-22 has the program as an SDK source.

## Sources

- The bytes are those of z80pack's `scs1.hex`, whose source is the manual's, made to assemble with an Intel cross
  assembler. The SDK's source builds it byte for byte.
- The comments are the SDK's own, worked out from the code.

## Decisions

- D1. The root has the restarts, the start and the monitor's loop, and includes the other parts in address order, but for
  the equates.
- D2. The names that the listing defines are kept with `Also:`, on locals too.
- D3. A fault is documented, not fixed: deleting lines up to the last one can leave the file's highest number wrong
  (`Delete`).

## Checks

- `ImsaiProgramSourceTests` pins the digest, compares the build with `scs1.hex` when `RETROCORE_IMSAI_ROMS` names a folder
  that has it, and checks that each historical name reaches its value.
- `ImsaiSoftwareTests` types commands, edits a file and assembles it, on the build where there is no copy.
