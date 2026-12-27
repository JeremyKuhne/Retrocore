; retrocore: style=strict

;; THE MSX'S DISK INTERFACE ($4000-$7FFF): MSX-DOS 1 AND DISK BASIC
;;
;; The 16K ROM that an MSX with a disk drive has at $4000 of a slot. ASCII and Microsoft gave each maker the same
;; program, with MSX-DOS's functions, Disk BASIC and the start of both, and the maker added a driver for its own floppy
;; disk controller. This file assembles all of it from the modules below, in the order of their addresses.
;;
;; `DRIVER` chooses the interface:
;;
;; - 0, <DRIVER_FSCF351>: National's FS-CF351, a cartridge.
;; - 1, <DRIVER_NMS8250>: the one in the Philips NMS 8250, an MSX2.
;; - 2, <DRIVER_FSA1WX>: the one in the Panasonic FS-A1WX, an MSX2+.
;; - 3, <DRIVER_FSA1ST>: the one in the Panasonic FS-A1ST, an MSX turbo R, whose ROM of 64K has this in its last bank.
;;   The other banks have MSX-DOS2, whose source is `MsxDos2.asm`.
;;
;; The shared program is nearly the same in all four. The versions differ in a few repairs, which are under `.if`.
;;
;; How the parts work together:
;;
;; - The computer's start finds <DiskHeader> and calls <StartInterface>. The first interface's ROM sets up the work area
;;   below $F380 (<DriveTables>), changes BASIC's hooks, and starts MSX-DOS from the disk, or else Disk BASIC.
;; - A program calls <FunctionsJump> with a function's number in C, one of the `DOS_` names. The functions follow CP/M,
;;   with a file's place and name in a <ControlBlock>, and the disk has the <DirectoryEntry> and the file allocation
;;   table of MS-DOS.
;; - BASIC's statements for files reach Disk BASIC through the hooks.
;; - All reads and writes go through the ten entries of a driver, the first of them <DriverTransfer>, in the slot that
;;   the drive's interface has.
;;
;; The modules:
;;
;; - `Constants.asm`, `WorkArea.asm`, `Basic/Tokens.asm` and `BiosCalls.asm`: the computer's constants, variables,
;;   hooks, and entries, as `Msx.asm` has them.
;; - `Disk/Constants.asm`, `WorkArea.asm`, `BasicCalls.asm` and `Functions.asm`: the disk's, and the functions' numbers.
;; - `Disk/Entries.asm` ($4000), `Clock.asm` ($40B8): the entries, and the clock chip that gives the date.
;; - `Disk/Directory.asm` ($41F4), `Sectors.asm`, `Records.asm` ($4775), `Transfer.asm`, `Clusters.asm` ($4E48),
;;   `Search.asm`, `Console.asm` ($50E0), `Date.asm` and `Calls.asm` ($5604): MSX-DOS's functions.
;; - `Disk/Start.asm` ($576F), `Slots.asm` ($5F95), `Format.asm` ($60B0) and `RamCode.asm` ($62E8): the start, the calls
;;   of the drivers, and what runs in RAM.
;; - `Disk/Statements.asm` ($6576), `BasicFiles.asm`, `BinaryFiles.asm`, `BasicRecords.asm` ($6BDA),
;;   `FileStatements.asm` ($6E70) and `BasicErrors.asm` ($7196): Disk BASIC.
;; - `Disk/RamData.asm` ($7397): what the start copies to RAM.
;; - `Disk/DriverFscf351.asm`, `DriverNms8250.asm` or `DriverTc8566.asm` ($7405): the driver, with `DriveTables.asm` and
;;   `BootCode.asm`, which all three use.
;;
;; The addresses are the FS-A1WX's; some are a few bytes off in the others.
;;
;; The names of the entries, the work area and the driver's calls are in the MSX Technical Data Book (MSXTDB). The names
;; here are ours, and say what each does; the old ones are under `Also:`.

.ifndef DRIVER
DRIVER = 0
.endif

; `Disk/DriverTc8566.asm` serves MSX-DOS2 too, where this is 1.
MSXDOS2 = 0

; The SVI-728's, for what `Constants.asm` needs of it: this ROM uses none of the names that a computer changes.
MODEL = 0

.cpu Z80
.org $4000

.include "Constants.asm"
.include "WorkArea.asm"
.include "Basic/Tokens.asm"
.include "BiosCalls.asm"
.include "Disk/Constants.asm"
.include "Disk/WorkArea.asm"
.include "Disk/BasicCalls.asm"
.include "Disk/Functions.asm"
.assert DRIVER >= DRIVER_FSCF351 && DRIVER <= DRIVER_FSA1ST, "DRIVER is 0 to 3, for the DRIVER_ names."
.include "Disk/Entries.asm"
.include "Disk/Clock.asm"
.include "Disk/Directory.asm"
.include "Disk/Sectors.asm"
.include "Disk/Records.asm"
.include "Disk/Transfer.asm"
.include "Disk/Clusters.asm"
.include "Disk/Search.asm"
.include "Disk/Console.asm"
.include "Disk/Date.asm"
.include "Disk/Calls.asm"
.include "Disk/Start.asm"
.include "Disk/Slots.asm"
.include "Disk/Format.asm"
.include "Disk/RamCode.asm"
.include "Disk/Statements.asm"
.include "Disk/BasicFiles.asm"
.include "Disk/BinaryFiles.asm"
.include "Disk/BasicRecords.asm"
.include "Disk/FileStatements.asm"
.include "Disk/BasicErrors.asm"
.include "Disk/RamData.asm"

.if DRIVER = DRIVER_FSCF351
.include "Disk/DriverFscf351.asm"
.elseif DRIVER = DRIVER_NMS8250
.include "Disk/DriverNms8250.asm"
.else
.include "Disk/DriverTc8566.asm"
.endif

.if DRIVER = DRIVER_FSA1ST

;; The register that chooses the ROM's bank.
RomBank = $7FF0

    .res $7FD0 - *, $00

;; Selects a bank of the ROM for page 1, and stays there: every bank has this at the same address.
;; In: A = the bank
.proc SelectRomBank
    LD [RomBank],A
    RET
.endproc

;; The interrupt's entry, which every bank has at the same address too.
.proc InterruptEntry
    JP DriverInterrupt
.endproc

.endif

    ; The rest is empty, and the end is the controller's registers.
    .res $8000 - *, $FF
