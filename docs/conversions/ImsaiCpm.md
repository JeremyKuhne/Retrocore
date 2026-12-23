# IMSAI's BOOT and BIOS for CP/M 1.31: conversion log

`src/Retrocore.Machines.Imsai/Roms/CpmBoot.asm` and `CpmBios.asm`, with `CpmEquates.asm`, are what IMSAI wrote to run
CP/M 1.31 on the IMSAI 8080 with a FIF: the loader in a disk's first two sectors, and the console's, printer's and disks'
routines. CP/M itself, which is Digital Research's, is not here. They were written in the maintained style from the
start. The document cited is IMSCPM, IMSAI's source.

The sources are copyright 1976 by IMSAI, and no license to copy them was found. IMSAI gave them to its customers on the
system disk and printed them in the *CP/M System Alteration Guide*, to be changed. The plan for the machine that the owner
had started on 2026-12-22 has them as SDK sources.

## Sources

- The bytes are those on the system tracks of IMSAI's disk, `imsai-cpm13.dsk` in z80pack, whose files BOOT.ASM and BIOS.ASM
  are the source.
- The comments are the SDK's own, worked out from the code, that source and the FIF's manual.

## Decisions

- D1. The BIOS is for 16 KB, as IMSAI's is. `MemoryEnd` moves it.
- D2. All the names of both files are kept with `Also:`, on locals too. Those of the disk command's parts, which are
  addresses in IMSAI's source, are offsets in `DiskCommand` here.
- D3. Faults and oddities are documented, not fixed:
  - an error that lasts always gives 2, not the kind of error, as the command that restores the drives has replaced it by
    then (`Disk::Run`);
  - a drive that isn't ready is waited for without end;
  - choosing a disk that isn't there is not refused (`Disk::Select`);
  - with the paper tape as the console, no key ever waits (`Console::CheckTape`), and with no console, one always does
    (`GiveEnd`);
  - BOOT tries a sector again for as long as it takes, with the error in the front panel's lights.

## Checks

- `ImsaiCpmSourceTests` pins both digests, compares the builds with the disk when `RETROCORE_IMSAI_DISKS` names a folder
  that has it, and checks that each historical name reaches its value.
- `ImsaiDiskSoftwareTests` boots that disk.
