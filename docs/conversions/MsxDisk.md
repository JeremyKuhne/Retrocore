# The MSX's disk interfaces: conversion log

`src/Retrocore.Machines.Msx/Roms/DiskRom.asm`: the 16K ROM that an MSX has for its disk drives, at `$4000`, with MSX-DOS 1's
functions, Disk BASIC 1.0 and the driver of the maker's floppy disk controller. It includes the `Constants.asm`,
`WorkArea.asm` and `Basic/Tokens.asm` of [the BIOS and BASIC](Msx.md), `BiosCalls.asm`, and the modules in `Disk`, whose
addresses are in its header. It assembles byte for byte to each ROM (`MsxRomSourceTests`). `DRIVER` chooses the interface:

| `DRIVER` | Interface | MAME's dump | Controller |
| --- | --- | --- | --- |
| 0 (`DRIVER_FSCF351`) | National FS-CF351, a cartridge | `fscf351`'s `fs_cf351.rom` | FD1793, in `Disk/DriverFscf351.asm` |
| 1 (`DRIVER_NMS8250`) | Philips NMS 8250's own | `nms8250`'s `v1.08.ic117` | WD2793, in `Disk/DriverNms8250.asm` |
| 2 (`DRIVER_FSA1WX`) | Panasonic FS-A1WX's own | `fsa1wx`'s `a1wxdisk.rom` | TC8566AF, in `Disk/DriverTc8566.asm` |
| 3 (`DRIVER_FSA1ST`) | Panasonic FS-A1ST's own | `fsa1st`'s `a1stfirm.rom`, from `$6C000` | TC8566AF, in `Disk/DriverTc8566.asm` |

The FS-A1ST's disk ROM has four banks of 16K. This is the last of them; MSX-DOS2 is in the others, whose drivers are the
same source with `MSXDOS2` as 1.

## Sources and citations

- **MSXTDB**, the MSX Technical Data Book: nine of the driver's ten entries with what each takes and gives, the drive's table and
  the disks' parameters, and the entries of the ROM and the work area.
- **MSXDOS2F** and **MSXDOS2P**, MSX-DOS 2's Function Specification and Program Interface Specification: the functions'
  numbers and names, of which MSX-DOS 1 has those up to `$30`, and the errors' (`Disk/Functions.asm`).
- **MSX2TH**, the MSX2 Technical Handbook: the hooks and the functions again.
- The controllers' data sheets and the computers' service manuals, for the registers.
- Our own reading of the code, for everything else: the names of the other routines and labels, and all the comments.
- Not used: any other disassembly or source of an MSX's disk ROM.

## How it was done

The FS-A1WX's ROM was read first, from the entries and the hooks. A script wrote the first text from the names and comments.
The other three were then compared with it instruction by instruction: up to the driver, at `$7405`, only a few places
differ, which became `.if`s. The three drivers were read on their own. From here all of it is maintained by hand.

## Decisions

The IDs are MSXDISK. Those of [the BIOS and BASIC](Msx.md#decisions) hold here too.

- MSXDISK-1. The data book's names of the driver's routines, such as `DSKIO`, are those of the ROM's entries at fixed
  addresses (`TransferEntry`), where every interface has them. The routines behind them are named `Driver…` in every
  driver.
- MSXDISK-2. Where the drivers share data, it is a file of its own: `Disk/DriveTables.asm`, the disks' parameters, and
  `Disk/BootCode.asm`, the program in the boot sector of a disk that `CALL FORMAT` makes.
- MSXDISK-3. Code that is copied to RAM is assembled for where it runs, with `.logicalorg`, when it only runs there. The
  NMS 8250's driver copies its ordinary routines and changes their addresses, so those are assembled for the ROM, and the
  tables of changes are sums of labels.
- MSXDISK-4. BASIC's routines that the ROM calls by address are in the scope `Basic`, in `Disk/BasicCalls.asm`: they are at
  the same addresses in every MSX's BASIC, but this ROM's source doesn't include it.

## What was found

- **The four are one program in two states.** The FS-CF351's is older than the other three's, which repair it:
  - `Shorten`, which cuts a file off, marks the drive's table of clusters as unknown rather than changed, so the change can
    be lost.
  - A second try with the other copy of that table doesn't set the number of sectors again.
  - A line of 128 characters, not 127, starts the console's template over, and a template without a return at its end is
    dropped.
- The FS-A1WX's also enables interrupts at the start of its statements for `CALL` and of the routine for errors' texts,
  compares a `CALL` name in another way, and has a space more between the names that `FILES` shows.
- The FS-A1ST's reads the first drive's media descriptor from its table for the first read of the boot sector, in the place
  of the date's prompt for day, month and year, which a Japanese computer never shows.
- `Console.asm` has the names of the authors in a hidden message: a line of 127 characters, a line feed and a backspace show
  it.
- **The NMS 8250's driver can't tell a protected disk from none.** After a write that the controller refuses, it starts a
  read to see if there is a disk, but its first test is on the wrong side, so it always says write protected.
- The NMS 8250's driver, once it has written a track again after an error, goes on with the track's number in the place of
  the media descriptor.
- The FS-CF351's formats have double sides or 40 tracks too, though its drive has 80; the NMS 8250's has only the two of 80.
