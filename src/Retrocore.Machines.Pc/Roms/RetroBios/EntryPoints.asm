; retrocore: style=strict
;; The places in the ROM that programs count on, by the addresses in the "BIOS Map" of the "Personal Computer AT
;; Technical Reference". Each jumps to the routine, or is the table.

.org ROM_BASE + $E05B
;; The start.
StartEntry:
    jmp Start

.org ROM_BASE + $E2C3
;; The NMI.
NmiEntry:
    jmp NmiInterrupt

.org ROM_BASE + $E6F2
;; INT 19h.
BootEntry:
    jmp Boot

.org ROM_BASE + $E6F5
;; What INT 15h with AH C0h returns: the bytes that follow, the model, the submodel, the revision and what the machine
;; has: a second interrupt controller, a clock, and the call of INT 15h with AH 4Fh for each key.
SystemDescription:
    .word 8
    .byte MODEL, $01, $00, $70, 0, 0, 0, 0

.org ROM_BASE + $E739
;; INT 14h.
SerialEntry:
    jmp SerialService

.org ROM_BASE + $E82E
;; INT 16h.
KeyboardEntry:
    jmp KeyboardService

.org ROM_BASE + $E987
;; The keyboard's interrupt.
KeyEntry:
    jmp KeyInterrupt

.org ROM_BASE + $EC59
;; INT 13h for diskettes.
DisketteEntry:
    jmp DisketteService

.org ROM_BASE + $EF57
;; The diskette controller's interrupt.
DisketteInterruptEntry:
    jmp DisketteInterrupt

.org ROM_BASE + $EFC7
;; The diskette drives' parameters, to which vector 1Eh points: the two bytes of Specify, the ticks until the motor
;; stops, 512 bytes a sector, 15 sectors a track, the gap, the data length, the gap for a format, what it fills sectors
;; with, the heads' settling time and the motor's start, which Retrocore's drives don't need.
DisketteTable:
    .byte $DF, $02, 37, 2, 15, $1B, $FF, $54, $F6, 15, 8

.org ROM_BASE + $EFD2
;; INT 17h.
PrinterEntry:
    jmp PrinterService

.org ROM_BASE + $F065
;; INT 10h.
DisplayEntry:
    jmp DisplayService

.org ROM_BASE + $F0A4
;; The displays' parameters, to which vector 1Dh points: the 6845's 16 registers for 40 and 80 columns, for pictures and
;; for the Monochrome Display Adapter, then the memory of each pair of modes, the columns, and the mode's port. The
;; values are those of the two adapters' manuals.
DisplayTable:
    .byte $38, $28, $2D, $0A, $1F, $06, $19, $1C, $02, $07, $06, $07, 0, 0, 0, 0
    .byte $71, $50, $5A, $0A, $1F, $06, $19, $1C, $02, $07, $06, $07, 0, 0, 0, 0
    .byte $38, $28, $2D, $0A, $7F, $06, $64, $70, $02, $01, $06, $07, 0, 0, 0, 0
    .byte $61, $50, $52, $0F, $19, $06, $19, $19, $02, $0D, $0B, $0C, 0, 0, 0, 0
    .word $0800, $1000, $4000, $4000
    .byte 40, 40, 80, 80, 40, 40, 80, 80
    .byte $2C, $28, $2D, $29, $2A, $2E, $1E, $29

.org ROM_BASE + $F841
;; INT 12h.
MemoryEntry:
    jmp MemoryService

.org ROM_BASE + $F84D
;; INT 11h.
EquipmentEntry:
    jmp EquipmentService

.org ROM_BASE + $F859
;; INT 15h.
SystemEntry:
    jmp SystemService

.org ROM_BASE + $FA6E
.include "Characters.asm"

.org ROM_BASE + $FE6E
;; INT 1Ah.
ClockEntry:
    jmp ClockService

.org ROM_BASE + $FEA5
;; The timer's interrupt.
TickEntry:
    jmp TickInterrupt

.org ROM_BASE + $FF53
;; An interrupt that nothing handles.
IgnoredInterrupt:
    iret

;; INT 5.
PrintScreenEntry:
    jmp PrintScreen

.org ROM_BASE + $FFF0
;; Where the processor starts.
ResetEntry:
    jmpf ROM_SEGMENT:StartEntry - ROM_BASE

;; The BIOS's date.
ReleaseDate:
    .byte "01/02/27"
    .byte 0

;; The model: a PC AT or a compatible.
MODEL = $FC

;; The model's byte.
ModelByte:
    .byte MODEL

;; The last byte, which has no use.
LastByte:
    .byte 0
