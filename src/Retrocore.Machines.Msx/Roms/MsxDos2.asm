; retrocore: style=strict

;; MSX-DOS2 IN THE PANASONIC FS-A1ST'S DISK ROM (three banks at $4000-$7FFF)
;;
;; The first 48K of the 64K disk ROM of the Panasonic FS-A1ST (1990), an MSX turbo R: MSX-DOS 2.30's kernel, version 2
;; of Disk BASIC, and the driver of its floppy disk controller. ASCII wrote MSX-DOS2. The last 16K of the ROM is
;; MSX-DOS1, which the computer uses with a disk of that version; it has its own source.
;;
;; The ROM shows one bank of 16K at a time in page 1, $4000 to $7FFF, and <BankRegister> chooses it. <SelectBank>, at
;; the same address in every bank, goes from one to another. This file has them in order, each of them assembled for
;; $4000:
;;
;; - The first bank starts the ROM (<StartDisk>) and has Disk BASIC. It is there while BASIC runs. A function goes
;;   through <BdosEntry> to the kernel, and then may call the drivers of the disks, which are at fixed entries from
;;   <TransferEntry> on. The entries of MSX-DOS1's functions are here too, for programs that call the ROM itself.
;; - The second bank sets the memory up, once, and has the code that it puts at the top of RAM, <SelectDiskRomCode> and
;;   what follows, which changes slots and segments. It also has the texts of the errors. Its second half is a copy of
;;   the first bank's, and nothing uses it.
;; - The third bank has the kernel, which starts by being copied to a segment of RAM. It works there at $0000, in page
;;   0, with its variables in another segment, in page 2.
;; `DRIVER` and `MSXDOS2` choose the parts of the shared sources in `Disk` that this ROM has. `MODEL` is only for the
;; constants that the BIOS's source needs.
;; that the BIOS's source needs.
;;
;; The modules:
;;
;; - `Constants.asm`, `BiosCalls.asm`, `WorkArea.asm` and `Basic/Tokens.asm`: the ports, the BIOS's calls, the variables
;;   and hooks of the MSX, and BASIC's codes. `Disk/Constants.asm`, `Disk/Functions.asm` and `Disk/BasicCalls.asm`: what
;;   MSX-DOS1 has as well.
;; - `Dos2/WorkArea.asm`, `Dos2/KernelWork.asm` and `Dos2/Constants.asm`: the variables, functions and errors of
;;   MSX-DOS2.
;; - In all banks, `Dos2/BankHeader.asm` ($4000) and `Dos2/BankTail.asm` ($7FD0).
;; - The first bank: `Dos2/Entries.asm` ($4100), `Start.asm` ($47D6), `Slots.asm` ($4CBA), `Format.asm`,
;;   `OldEntries.asm` ($4F71), `OldSystem.asm`, `Memory.asm`, `Hooks.asm` ($56A5), `Statements.asm`, `BasicFiles.asm`
;;   ($59E9), `Programs.asm`, `BinaryFiles.asm` ($5CF2), `FileStatements.asm` ($61C8), `BasicErrors.asm`, `Boot.asm`
;;   ($68BB), `BdosEntry.asm` ($6A0E), `RamDisk.asm` ($6D41) and `Disk/DriverTc8566.asm`.
;; - The second: `Dos2/Setup.asm` ($4100), which includes `Resident.asm`, then `Mapper.asm` ($495B), `Memory.asm` and
;;   `Messages.asm` ($4C5E).
;; - The third: `Dos2/Kernel/Kernel.asm` ($4100), which includes the kernel's modules.
;;
;; The names of the functions, the errors and the environment's items are those of ASCII's MSX-DOS 2 Function
;; Specification (MSXDOS2F) and Program Interface Specification (MSXDOS2P). The variables and hooks that MSX-DOS1 has as
;; well are in the MSX2 Technical Handbook (MSX2TH). The other names are ours.

.cpu Z80
.org $4000

MODEL = 0
.include "Constants.asm"
.include "BiosCalls.asm"
.include "WorkArea.asm"
.include "Basic/Tokens.asm"

DRIVER = 3
MSXDOS2 = 1
.include "Disk/Constants.asm"
.assert DRIVER = DRIVER_FSA1ST, "DRIVER is the FS-A1ST's."
.include "Disk/Functions.asm"
.include "Disk/BasicCalls.asm"
.include "Dos2/WorkArea.asm"
.include "Dos2/KernelWork.asm"
.include "Dos2/Constants.asm"

; The first bank.

BANK = 0
.include "Dos2/BankHeader.asm"
.include "Dos2/Entries.asm"
.include "Dos2/Start.asm"
.include "Dos2/Slots.asm"
.include "Dos2/Format.asm"
.include "Dos2/OldEntries.asm"
.include "Dos2/OldSystem.asm"
.include "Dos2/Memory.asm"
.include "Dos2/Hooks.asm"
.include "Dos2/Statements.asm"
.include "Dos2/BasicFiles.asm"
.include "Dos2/Programs.asm"
.include "Dos2/BinaryFiles.asm"
.include "Dos2/FileStatements.asm"
.include "Dos2/BasicErrors.asm"
.include "Dos2/Boot.asm"
.include "Dos2/BdosEntry.asm"
.include "Dos2/RamDisk.asm"
.include "Disk/DriverTc8566.asm"
.include "Dos2/BankTail.asm"

; The second bank.

.scope SecondBank
BANK = 1
.logicalorg $4000
.include "Dos2/BankHeader.asm"
.include "Dos2/Setup.asm"
.include "Dos2/Mapper.asm"
.include "Dos2/Memory.asm"
.include "Dos2/Messages.asm"
.include "Dos2/BinaryFiles.asm"
.include "Dos2/FileStatements.asm"
.include "Dos2/BasicErrors.asm"
.include "Dos2/Boot.asm"
.include "Dos2/BdosEntry.asm"
.include "Dos2/RamDisk.asm"
.include "Disk/DriverTc8566.asm"
.include "Dos2/BankTail.asm"
.logicalorg
.endscope

; The third bank.

.scope KernelBank
BANK = 2
.logicalorg $4000
.include "Dos2/BankHeader.asm"
.include "Dos2/Kernel/Kernel.asm"
.include "Dos2/KernelLeftover.asm"
.include "Dos2/BankTail.asm"
.logicalorg
.endscope
