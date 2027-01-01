; retrocore: style=strict
;; Retrocore's own BIOS for a fast 80286 clone of the IBM PC AT. It drives the chips that the emulator has, and leaves
;; out what only worn or missing parts need: it tests no memory, waits for no motor, and takes what the machine has
;; from the battery's memory.
;;
;; It is written from IBM's "Personal System/2 and Personal Computer BIOS Interface Technical Reference" (April 1987),
;; for the services, the variables and the tables, and from the "Personal Computer AT Technical Reference" (March 1986),
;; for the hardware and the places of the entry points that programs count on. IBM's listings were not used.

.cpu I80286

.include "Equates.asm"

.org ROM_BASE

;; What a program that looks for text at the start of the ROM finds.
Title:
    .byte "Retrocore BIOS 0.1", 0

.include "Startup.asm"
.include "Boot.asm"
.include "Clock.asm"
.include "Keyboard.asm"
.include "KeyTables.asm"
.include "Diskette.asm"
.include "DisketteChip.asm"
.include "FixedDisk.asm"
.include "System.asm"
.include "ExtendedMemory.asm"
.include "Joysticks.asm"
.include "Ports.asm"
.include "Display.asm"
.assert * <= ROM_BASE + $E05B, "The services end before the fixed entry points."

.include "EntryPoints.asm"

; retrocore: sdk-image=$F0000, $10000
