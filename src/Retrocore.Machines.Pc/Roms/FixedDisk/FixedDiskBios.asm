; retrocore: style=strict

;; THE IBM FIXED DISK ADAPTER'S ROM ($C8000-$C9FFF)
;;
;; The BIOS of the IBM PC XT's own hard disk controller, which Xebec made, of August 16, 1982 (part 5000059). The PC's
;; BIOS finds it by the bytes at its start, and calls <Entry>, which adds the hard disks to interrupt $13, starts the
;; system from one by interrupt $19, and counts them for the BIOS.
;;
;; The ROM is in segment $C800, and a label less <ROM_BASE> is an offset in it. A sector has 512 bytes, and a track 17
;; sectors.
;;
;; The modules:
;;
;; - `Equates.asm`: the ports, the BIOS's variables, the controller's commands, and a drive's parameters.
;; - `CommandBlock.asm`: the command, which is in the BIOS's variables.
;; - `Install.asm` ($C8000): the start, its test of the controller and the drives, and starting the system.
;; - `Services.asm` ($C820C): interrupt $13.

.cpu I8086
.org $C8000

.include "Equates.asm"
.include "CommandBlock.asm"
.include "Install.asm"
.include "Services.asm"

; retrocore: sdk-image=$C8000, $2000
