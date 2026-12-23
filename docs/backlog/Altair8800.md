# Backlog: the MITS Altair 8800

Status: **built, but for the front panel's view.** The machine, its debugger, BASIC, tapes and disks are done
([Altair 8800](../Altair8800.md)). What is left is below.

## Next

**The front panel** as a view in the extension: its lights follow the address and data buses while the machine runs, and
its switches examine and deposit memory. `S100FrontPanel` already models the switches and lights. The [IMSAI's
plan](Imsai8080.md) shares the view.

## Later

- **CP/M's sources**, the BIOS and boot sector, as SDK sources or documented disassemblies. The BIOS and boot sources of
  CP/M 2.2b and Burcon's CP/M (`BIOS.ASM`, `BOOT.ASM`) were downloaded with the images. Burcon's are Mike Douglas's
  disassemblies of a memory dump, not Burcon's own source.
- **The 88-MDS Minidisk** (5.25-inch, 16 sectors of 137 bytes on 35 tracks), and the HDBL, MDBL and DBL 3.3 PROMs.
- **DBL and MBL in the maintained style.** Both sources predate [ConvertingSources.md](../ConvertingSources.md) and
  don't opt in to the strict style check.
- **A launch option to start at MBL.** `proms` fits MBL, but a launch starts at its program, at DBL's `$FF00` or at
  `$0000`, so to load a tape the program counter is set to `$FE00` in the debugger.
- **A drive picture.** The **Drives** view has no 8-inch drive image.

## Known gaps

- **Sector interrupts** are not modeled, as nothing here uses them.
- **The disk's timing** comes from the FDC+ firmware. MITS's 88-DCDD manual and its "New Controller Timing (1978)"
  notes, both scans, have not been checked against it line by line.
- **Index sync.** The FDC+ waits for the index pulse after a drive is selected before it shows sectors; here the sector
  position shows once the head is settled. Whether MITS's board waits too needs the 88-DCDD manual, a scan that has to
  be read rather than searched.
- **Trim erase and the head.** The FDC+ holds off a head unload until a write's trim erase ends; here the head unloads
  at once.
- **DBL's loader** runs from RAM at `$2C00`, which the PROM's source map does not cover, so stepping it shows
  disassembly.
- **The 88-SIO's status bits** other than 0, 4 and 7 read 0; the board's manual would settle them. Its output interrupt
  is not tested.
- **A missing PROM source.** A launch whose `sdkRoms` folder lacks `Dbl.asm` or `Mbl.asm`, when it fits that PROM, fails
  with a file-not-found error. Whether it should fall back to the SDK's copy is open.
- **Not booted:** Disk BASIC 4.0, 4.1, 300-5-C and 300-5-F, Altair DOS 1.0 with Fortran, the 24K CP/M 2.2b and Burcon's
  48K CP/M. Disk BASIC 5.0 and Altair DOS are checked only as far as `MEMORY SIZE?`.
- **SIMH for the disks.** No test compares a disk session with SIMH's `altairz80`, as the BASIC tests do; that was
  checked by hand.
- **The 1975 source listing** of BASIC on gatesnotes.com refuses automated downloads, so it has to be fetched by hand.
