; retrocore: style=strict

;; The tables of the diskette services and the display services, which are where the PC's BIOS has its own.

;; Where the PC's BIOS has <DisketteInterrupt>, for programs that go there.
.proc OldDisketteInterrupt
    jmp DisketteInterrupt
.endproc

    .res $FEF79-*, $CC

;; The parameters of the 360K diskette in its own drive: the bytes that <DisketteTableVector> points at, the number of
;; the last track, and the data rate.
;; Also: MD_TBL1 (PCAT86)
Medium360K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 39
    .byte RATE_250K

;; The parameters of the 360K diskette in a 1.2 MB drive.
;; Also: MD_TBL2 (PCAT86)
Medium360KIn1200K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 39
    .byte RATE_300K

;; The parameters of the 1.2 MB diskette.
;; Also: MD_TBL3 (PCAT86)
Medium1200K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 15, $1B
    .byte $FF, $54
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_500K

;; The parameters of the 720K diskette.
;; Also: MD_TBL4 (PCAT86)
Medium720K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_250K

;; The parameters of the 720K diskette in a 1.44 MB drive.
;; Also: MD_TBL5 (PCAT86)
Medium720KIn1440K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_250K

;; The parameters of the 1.44 MB diskette.
;; Also: MD_TBL6 (PCAT86)
Medium1440K:
    .byte %10101111, 2
    .byte 37, 2
    .byte 18, $1B
    .byte $FF, $6C
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_500K

;; The table for the diskette drives, which <DisketteTableVector> has unless a program changes it.
;; Also: DISK_BASE (PCTR83)
DisketteTable:
    .byte %11001111
    .byte 2
    .byte 37
    .byte 2
    .byte 8
    .byte $2A
    .byte $FF
    .byte $50
    .byte $F6
    .byte 25
    .byte 4

;; Where the PC's BIOS has <PrinterServices>, for programs that go there.
.proc OldPrinter
    jmp PrinterServices
.endproc

    .res $FF045-*, $CC

;; The display's services by AH, as the PC has them. The BIOS itself uses <DisplayFunctions>.
OldDisplayFunctions:
    .word SetMode-ROM_BASE
    .word SetCursorShape-ROM_BASE
    .word MoveCursor-ROM_BASE
    .word ReadCursor-ROM_BASE
    .word ReadPen-ROM_BASE
    .word ShowPage-ROM_BASE
    .word ScrollUp-ROM_BASE
    .word ScrollDown-ROM_BASE
    .word ReadCharacter-ROM_BASE
    .word WriteWithAttribute-ROM_BASE
    .word WriteCharacter-ROM_BASE
    .word SetColors-ROM_BASE
    .word WriteDot-ROM_BASE
    .word ReadDot-ROM_BASE
    .word WriteTerminal-ROM_BASE
    .word ReadMode-ROM_BASE

;; Where the PC's BIOS has <DisplayServices>, for programs that go there.
.proc OldDisplay
    jmp DisplayServices
.endproc

    .res $FF0A4-*, $CC

;; The values of the 6845's 16 registers: for modes 0 and 1, for modes 2 and 3, for the graphics modes 4 to 6, and for
;; the monochrome adapter's mode 7. <ModeTableVector> has this table unless a program changes it.
;; Also: VIDEO_PARMS (PCAT86)
ModeTables:
    .byte $38, $28, $2D, $0A, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $71, $50, $5A, $0A, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $38, $28, $2D, $0A, $7F, 6, $64
    .byte $70, 2, 1, 6, 7
    .byte 0, 0, 0, 0
    .byte $61, $50, $52, $0F, $19, 6, $19
    .byte $19, 2, $0D, $0B, $0C
    .byte 0, 0, 0, 0

;; The bytes of a page, for each two modes.
;; Also: M5 (PCAT86)
PageLengths:
    .word 2048
    .word 4096
    .word 16384
    .word 16384

;; The characters in a line, for each mode.
;; Also: M6 (PCAT86)
ModeColumns:
    .byte 40, 40, 80, 80, 40, 40, 80, 80

;; What goes into <ColorMode>, or <MonochromeMode>, for each mode: bit 0, 80 columns; 1, graphics; 2, no colors; 3, the
;; display on; 4, 640 dots; 5, the attribute's bit 7 blinks.
;; Also: M7 (PCAT86)
ModeRegisters:
    .byte $2C, $28, $2D, $29, $2A, $2E, $1E, $29
    .res $FF841-*, $CC
