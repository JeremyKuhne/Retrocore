# MSX-DOS2 of the FS-A1ST: conversion log

`src/Retrocore.Machines.Msx/Roms/MsxDos2.asm`: the first 48K of the Panasonic FS-A1ST's disk ROM, at `$60000` in MAME's
`a1stfirm.rom`: the kernel of MSX-DOS 2.30, Disk BASIC 2.01 and the driver of the computer's floppy disk controller. The
last 16K of that ROM is MSX-DOS1, in the disk interfaces' source ([MsxDisk.md](MsxDisk.md)). The file includes `Dos2`,
with the kernel in `Dos2/Kernel`, and the parts of `Disk` that MSX-DOS1 has as well, and its header lists them with their
addresses. It assembles byte for byte to the three banks (`MsxDos2SourceTests`).

## Sources and citations

- **MSXDOS2F**, ASCII's MSX-DOS 2 Function Specification: the functions with their numbers, what each takes and gives,
  the file information block, and the errors.
- **MSXDOS2P**, ASCII's MSX-DOS 2 Program Interface Specification: how a program starts and ends, the memory mapper's
  routines with what they keep, and the environment's items.
- **MSX2TH**, the MSX2 Technical Handbook: the variables, the hooks and the functions of MSX-DOS1, Disk BASIC's
  statements, and the disk's formats.
- The SDK's own source of [the MSX's BIOS and BASIC](Msx.md), for what Disk BASIC calls there.
- Our own reading of the code, for everything else: the kernel's structure, its variables, most names and all the
  comments.
- Not used: any other disassembly of this ROM, and the source of any later version of MSX-DOS2.

## How it was done

The code was found from the ROM's header, the table of the kernel's functions, the tables of statements and hooks, and
what those call. Where MSX-DOS2 kept code of MSX-DOS1 the two were matched, and the names are the same. The rest was read
routine by routine. A script wrote the first text from the names and comments; from here all of it is maintained by hand.

The comments' `Keeps:` were checked in two ways. A script followed each routine's paths and listed those where a register
that it says it keeps could not be shown to be the same. And the machine ran the ROM with the debugger's `checkContracts`,
on programs that use the statements of Disk BASIC and that call the kernel's functions. Together they found ten that were
wrong.

## Decisions

The IDs are MSX-DOS2.

- MSX-DOS2-1. The three banks are one assembly, each of them assembled for `$4000`. The first bank's names are in no
  scope, the second's are in `SecondBank` and the third's in `KernelBank`. The debugger shows each bank's source only
  while that bank is in the page.
- MSX-DOS2-2. What the banks have in common is one file that they include: the header and the end in all three, and
  `Dos2/Memory.asm` in the first two.
- MSX-DOS2-3. The second bank ends with a copy of the first one's code from `$5CF4` on. It is the same files again, as
  the copy has the same addresses, and `BANK` leaves out what comes before its first byte.
- MSX-DOS2-4. The kernel runs in RAM at `$0000`, and its labels are addresses there. `KERNEL_IMAGE` is its place in the
  bank.
- MSX-DOS2-5. The names of functions and errors are in `Also:`, or are the documents' own with `DOS_` and `DOSERR_` in
  front.
- MSX-DOS2-6. An instruction that a program changes in RAM has a label. `ResidentAddresses` lists those that MSX-DOS2
  changes when it moves its code to the top of memory; where such an instruction had no other name, its label is `Moved`,
  with a number after the first.

## What was found

- **Leftovers.** The kernel's bank ends, from `$7F37` to `$7FB2`, with bytes of the first bank's end, and the second half
  of the second bank is the first bank's: as if the ROM was built in a buffer that wasn't cleared.
- **Code that nothing calls.** `GetSlotOfPage0`, `ShowError` at `$535D`, `WriteRamSecondary`, and in the kernel
  `RemoveAllItems`, which would give the environment's memory back, and `KeepForScreen`, which would print characters
  together: the kernel prints each at once.
- **Two slips.** `SelectRamCode` tests the interrupts' state the wrong way round, so it turns them on if they were off. And
  `PrepareTransfer` returns to a wrong address when a file is cut off that has fewer clusters than its
  new size needs.
- **The kernel's `RST $28`** jumps to `$C206`, where no part of the system has code.
- **MSX-DOS1's entries** are at their old addresses in the first bank, among bytes of `RET`, for programs that call the
  disk ROM itself. The header has a pointer at `$4038` to the text with the kernel's version.
- **A disk without the text `VOL_ID`** in its boot sector, and with an MSX-DOS1 boot sector, starts the computer in the
  fourth bank's MSX-DOS1, whose Disk BASIC says version 1.0.
