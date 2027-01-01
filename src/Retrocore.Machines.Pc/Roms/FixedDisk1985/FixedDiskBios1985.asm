; retrocore: style=strict

;; THE IBM FIXED DISK ADAPTER'S ROM OF 1985 ($C8000-$C8FFF)
;;
;; The BIOS of the PC XT's hard disk controller of October 28, 1985 (part 59X7291, on the chip 62X0822), which came with
;; the XT of 1986 and its 20 MB disk. It does what the one of 1982 does, whose source is in the folder `FixedDisk`, with
;; the same commands for the same controller, but IBM wrote much of it again:
;;
;; - The drives are others: 10 MB, two of 20 MB with four heads, and one of 20 MB with eight.
;; - A command is on the stack and not in the BIOS's variables, so that the diskettes' services can work at the same
;;   time. BP is its end, and <Command> to <ControlNow> are from there.
;; - It waits for just the state of the controller that it needs next, by <WaitForState>, not for any byte at all.
;; - While a command runs it calls interrupt $15, so that an operating system can run another program.
;; - It starts a system from a diskette only when its first sector looks like a program.
;;
;; The ROM is in segment $C800, and a label less <ROM_BASE> is an offset in it. It has 4K, and its chip of 8K has it
;; twice.
;;
;; The modules:
;;
;; - `../FixedDisk/Equates.asm`: the ports, the BIOS's variables, the controller's commands, and a drive's parameters.
;; - `Equates1985.asm`: the command on the stack, the controller's states, and what is new.
;; - `Install.asm` ($C8000): the start, its test of the controller and the drives, and starting the system.
;; - `Services.asm` ($C8232): interrupt $13.

.cpu I8086
.org $C8000

.include "../FixedDisk/Equates.asm"
.include "Equates1985.asm"
.include "Install.asm"
.include "Services.asm"

; retrocore: sdk-image=$C8000, $1000
