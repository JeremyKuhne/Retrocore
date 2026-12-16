; retrocore: style=strict
;; LISA BOOT ROM: THE DATA
;;
;; The ROM's data, $FE37BA-$FE3FFF, after BootRom.Graphics.asm: the font and the other glyphs, the key characters,
;; the mouse pointer, the icons, the texts, and the ROM's ID and checksum at its end.

;; The font the ROM draws text with: space, minus, period, slash, the digits and the capital letters, each six
;; rows of eight pixels, the leftmost pixel in bit 7.
Font:
    ; Space
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    ; '-'
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %01111100
    .byte %00000000
    .byte %00000000
    ; '.'
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00110000
    ; '/'
    .byte %00000100
    .byte %00001000
    .byte %00010000
    .byte %00100000
    .byte %01000000
    .byte %10000000
    ; '0'
    .byte %00111000
    .byte %01000100
    .byte %01000100
    .byte %01000100
    .byte %01000100
    .byte %00111000
    ; '1'
    .byte %00001000
    .byte %00111000
    .byte %00001000
    .byte %00001000
    .byte %00001000
    .byte %00001000
    ; '2'
    .byte %00111000
    .byte %01000100
    .byte %00001000
    .byte %00010000
    .byte %00100000
    .byte %01111100
    ; '3'
    .byte %00111000
    .byte %01000100
    .byte %00011000
    .byte %00000100
    .byte %01000100
    .byte %00111000
    ; '4'
    .byte %00001000
    .byte %00011000
    .byte %00101000
    .byte %01001000
    .byte %01111100
    .byte %00001000
    ; '5'
    .byte %01111100
    .byte %01000000
    .byte %01111000
    .byte %00000100
    .byte %01000100
    .byte %00111000
    ; '6'
    .byte %00111000
    .byte %01000000
    .byte %01111000
    .byte %01000100
    .byte %01000100
    .byte %00111000
    ; '7'
    .byte %01111100
    .byte %00001000
    .byte %00010000
    .byte %00010000
    .byte %00100000
    .byte %00100000
    ; '8'
    .byte %00111000
    .byte %01000100
    .byte %00111000
    .byte %01000100
    .byte %01000100
    .byte %00111000
    ; '9'
    .byte %00111000
    .byte %01000100
    .byte %01000100
    .byte %00111100
    .byte %00000100
    .byte %00111000
    ; 'A'
    .byte %00110000
    .byte %01001000
    .byte %10000100
    .byte %11111100
    .byte %10000100
    .byte %10000100
    ; 'B'
    .byte %11111000
    .byte %10000100
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %11111000
    ; 'C'
    .byte %01111000
    .byte %10000100
    .byte %10000000
    .byte %10000000
    .byte %10000100
    .byte %01111000
    ; 'D'
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %11111000
    ; 'E'
    .byte %11111100
    .byte %10000000
    .byte %11111000
    .byte %10000000
    .byte %10000000
    .byte %11111100
    ; 'F'
    .byte %11111100
    .byte %10000000
    .byte %11111000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    ; 'G'
    .byte %01111000
    .byte %10000100
    .byte %10000000
    .byte %10011100
    .byte %10000100
    .byte %01111100
    ; 'H'
    .byte %10000100
    .byte %10000100
    .byte %11111100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    ; 'I'
    .byte %00111000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00111000
    ; 'J'
    .byte %00011100
    .byte %00001000
    .byte %00001000
    .byte %00001000
    .byte %10001000
    .byte %01110000
    ; 'K'
    .byte %10001000
    .byte %10010000
    .byte %10100000
    .byte %11010000
    .byte %10001000
    .byte %10000100
    ; 'L'
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %11111100
    ; 'M'
    .byte %10000100
    .byte %11001100
    .byte %10110100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    ; 'N'
    .byte %10000100
    .byte %11000100
    .byte %10100100
    .byte %10010100
    .byte %10001100
    .byte %10000100
    ; 'O'
    .byte %01111000
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %01111000
    ; 'P'
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %11111000
    .byte %10000000
    .byte %10000000
    ; 'Q'
    .byte %01111000
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10010100
    .byte %01111000
    ; 'R'
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %11111000
    .byte %10001000
    .byte %10000100
    ; 'S'
    .byte %01111000
    .byte %10000100
    .byte %01100000
    .byte %00011000
    .byte %10000100
    .byte %01111000
    ; 'T'
    .byte %11111110
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    ; 'U'
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %01111000
    ; 'V'
    .byte %01000100
    .byte %01000100
    .byte %00101000
    .byte %00101000
    .byte %00010000
    .byte %00010000
    ; 'W'
    .byte %10000010
    .byte %10000010
    .byte %10010010
    .byte %10101010
    .byte %01000100
    .byte %01000100
    ; 'X'
    .byte %01000100
    .byte %00101000
    .byte %00010000
    .byte %00101000
    .byte %01000100
    .byte %10000010
    ; 'Y'
    .byte %10000010
    .byte %01000100
    .byte %00101000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    ; 'Z'
    .byte %11111100
    .byte %00001000
    .byte %00010000
    .byte %00100000
    .byte %01000000
    .byte %11111100
.assert * - Font = 40 * 6, "The font has 40 glyphs of six rows."

;; A question mark, in the font's shape, for the monitor's prompts.
QuestionMark:
    .byte %00111000
    .byte %01000100
    .byte %00001000
    .byte %00010000
    .byte %00000000
    .byte %00010000

;; The question mark, inverted, which the ROM draws for a character the font doesn't have.
InvertedQuestionMark:
    .byte %11000111
    .byte %10111011
    .byte %11110111
    .byte %11101111
    .byte %11111111
    .byte %11101111

;; An Apple.
AppleGlyph:
    .byte %00001000
    .byte %01110111
    .byte %11111110
    .byte %11111110
    .byte %01111111
    .byte %00111110

;; The character each key gives, by the key's code less $20.
KeyCharacters:
    .byte $1B, $2D, $11, $12, $37, $38, $39, $14, $34, $35, $36, $13, $2E, $32, $33, $03
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $2D, $3D, $00, $00, $50, $08, $00, $00, $0D, $30, $00, $00, $2F, $31, $00, $00
    .byte $39, $30, $55, $49, $4A, $4B, $5B, $5D, $4D, $4C, $3B, $27, $20, $2C, $2E, $4F
    .byte $45, $36, $37, $38, $35, $52, $54, $59, $00, $46, $47, $48, $56, $43, $42, $4E
    .byte $41, $32, $33, $34, $31, $51, $53, $57, $00, $5A, $58, $44, $00, $00, $00, $00

;; The mouse pointer: sixteen rows of sixteen pixels. The ROM draws it as its own mask, so it is solid.
Pointer:
    .dbyt %1000000000000000
    .dbyt %1100000000000000
    .dbyt %1110000000000000
    .dbyt %1111000000000000
    .dbyt %1111100000000000
    .dbyt %1111110000000000
    .dbyt %1111111000000000
    .dbyt %1111111100000000
    .dbyt %1111100000000000
    .dbyt %1111100000000000
    .dbyt %1100110000000000
    .dbyt %1000110000000000
    .dbyt %0000011000000000
    .dbyt %0000011000000000
    .dbyt %0000001100000000
    .dbyt %0000001100000000

;; A small one, five rows of four pixels.
SmallOne:
    .byte %11100000
    .byte %01100000
    .byte %01100000
    .byte %01100000
    .byte %11110000

;; A small two, five rows of four pixels.
SmallTwo:
    .byte %11100000
    .byte %00110000
    .byte %01100000
    .byte %11000000
    .byte %11110000

;; A small three, five rows of four pixels.
SmallThree:
    .byte %11100000
    .byte %00110000
    .byte %01100000
    .byte %00110000
    .byte %11100000

; The icons, in the ROM's compressed form; each label is where an icon starts. They are named for the errors and
; tests the ROM shows them for (LBRM84, appendix A) and for the marks it draws over or beside them.

;; The I/O board's icon.
IoBoardImage:
    .byte $FF, $FF, $FF, $3F, $03, $FF, $00, $FF, $FF, $FF, $E0, $01, $FF, $FF, $FF, $E4
    .byte $FF, $C0, $70, $2F, $F9, $50, $66, $9E, $C0, $01, $80, $F7, $03, $79, $56, $06
    .byte $74, $FE, $0F, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $3F, $01, $AA, $60, $AA, $AF
    .byte $FF, $C0, $03, $07, $C4, $FF, $E0, $55, $55, $50, $F1, $FF, $FF, $F8, $FF, $FF
;; The processor board's icon.
ProcessorBoardImage:
    .byte $FF, $FF, $FF, $3F, $03, $FF, $00, $FF, $FF, $FF, $E0, $01, $FF, $FF, $FF, $C4
    .byte $FF, $C0, $79, $F2, $40, $F9, $38, $E0, $BF, $E0, $EF, $F0, $71, $38, $01, $80
    .byte $79, $FC, $03, $C0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $3F, $01, $FE, $C0, $AA
    .byte $AA, $BF, $C0, $03, $FC, $84, $1F, $E0, $01, $55, $55, $40, $E1, $03, $FF, $FF
    .byte $E0, $FF, $FF
;; A memory board's icon, which the results number with the board.
MemoryBoardImage:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $C3, $1F, $FF, $FF, $C0, $80, $0F, $FF, $FF, $80
    .byte $07, $FF, $E0, $E3, $03, $FF, $F0, $FF, $FF, $FF, $71, $04, $5E, $88, $02, $1C
    .byte $8E, $50, $03, $8C, $70, $C7, $01, $0C, $20, $7B, $0E, $04, $0C, $5E, $88, $03
    .byte $FF, $D5, $57, $00, $FF, $80, $07, $FF, $80, $03, $FF, $C0, $F3, $2A, $A8, $FC
    .byte $7F, $FC, $FF, $FF, $FF, $FF
;; An I/O slot card's icon, which the results number with the slot.
SlotCardImage:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $E1, $01, $FF, $FF, $80, $FC, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $DF, $03, $63, $EA, $AD, $80
    .byte $01, $3C, $C0, $06, $15, $50, $CF, $3F, $F8
;; The wait icon, an hourglass, shown while the ROM boots or waits for a hard disk.
WaitImage:
    .byte $FF, $FF, $FF, $61, $1F, $FF, $FF, $F8, $0F, $18, $FF, $FF, $F0, $0F, $FF, $FF
    .byte $86, $F0, $11, $FF, $FF, $88, $6D, $05, $A0, $02, $18, $80, $01, $40, $01, $4F
    .byte $F2, $CE, $80, $A8, $15, $F3, $54, $2A, $3C, $2A, $54, $14, $28, $CF, $08, $10
    .byte $FF, $3C, $08, $10, $14, $28, $CF, $28, $14, $F3, $50, $0A, $1C, $A0, $05, $01
    .byte $46, $62, $86, $80, $02, $88, $11, $40, $61, $05, $10, $08, $A0, $11, $18, $E0
    .byte $07, $88, $0F, $FF, $FF, $86, $F0, $0F, $FF, $FF, $F0, $E1, $1F, $FF, $FF, $F8
    .byte $FF, $FF
;; A ProFile's icon, for the boot menu and its boot errors.
ProFileImage:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00, $1F, $FF, $FF, $FF, $FF, $F8
    .byte $3F, $FF, $F0, $FF, $FF, $FF, $FC, $FF, $CC, $03, $7F, $01, $80, $CF, $03, $7F
    .byte $FC, $01, $80, $00, $3F, $FF, $FF, $FF, $FF, $FC, $1C, $FF, $60, $FF, $F3, $FF
    .byte $38, $03, $0C, $FD, $C0, $FF, $FF, $FF, $FF, $FF, $FF
;; A Lisa 2/10's built-in hard disk's icon, for the boot menu and its boot errors.
BuiltInDiskImage:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $2F, $08, $1F, $FF, $08, $FF, $FC
    .byte $10, $1F, $FF, $FF, $FC, $02, $20, $1F, $FF, $FF, $FC, $47, $F8, $20, $1F, $FF
    .byte $FF, $FC, $80, $1F, $FF, $08, $FF, $FC, $80, $1F, $FF, $FF, $FC, $80, $47, $F8
    .byte $1F, $FF, $FF, $FC, $20, $E0, $1F, $FF, $FF, $FC, $10, $FB, $08, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF
;; A floppy drive's icon, for the boot menu.
FloppyImage:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $EF, $02, $38, $03, $FF, $04, $07
    .byte $FF, $22, $88, $3F, $FF, $F8, $11, $FE, $E8, $7F, $FF, $FC, $20, $8B, $20, $7F
    .byte $FF, $FC, $A0, $11, $FE, $3F, $FF, $F8, $08, $E3, $07, $FF, $84, $F8, $03, $FF
    .byte $02, $FF, $FF, $FF, $FF, $FF, $FF, $FF
;; The icon asking for a diskette: one going into a drive.
InsertDisketteImage:
    .byte $FF, $79, $07, $FE, $0F, $C6, $FF, $7F, $FF, $F0, $71, $FF, $FF, $F8, $0A, $18
    .byte $AA, $AA, $A8, $FA, $AA, $AA, $F6, $A0, $60, $E3, $03, $C0, $07, $38, $04, $20
    .byte $06, $08, $10, $FF, $F3, $08, $10, $3C, $04, $20, $03, $C0, $FF, $FF, $FF, $FF
    .byte $61, $1F, $FF, $FF, $F8, $0F, $38, $FF, $FF, $F0, $01, $80, $CF, $02, $40, $F3
    .byte $04, $20, $3C, $08, $10, $10, $08, $CF, $1C, $38, $FF, $FF, $CF, $03, $C0
;; The keyboard's icon.
KeyboardImage:
    .byte $CF, $01, $C0, $FF, $3F, $0E, $38, $CF, $08, $08, $F3, $04, $10, $3C, $02, $20
    .byte $01, $40, $DF, $80, $F3, $01, $C0, $3F, $01, $40, $20, $1B, $6D, $B6, $DB, $60
    .byte $16, $DB, $08, $6D, $B6, $DF, $3B, $6D, $B6, $DB, $80, $67, $80, $06, $DB, $6D
    .byte $B6, $D8, $FF, $0F, $4F, $FF, $FF, $FF, $00, $FF, $F0, $FF, $FF, $FF, $FF, $FF
    .byte $F8, $00, $1B, $6D, $B6, $D8, $36, $C0, $1B, $6D, $00, $B6, $D8, $36, $C0, $1B
    .byte $6D, $B6, $D8, $00, $36, $C0, $1B, $6D, $B6, $D8, $36, $C0, $00, $1B, $6D, $B6
    .byte $D8, $36, $C0, $1B, $6D, $00, $B6, $D8, $36, $C0, $1B, $FF, $FF, $D8, $00, $36
    .byte $C0, $1B, $FF, $FF, $D8, $36, $C0, $00, $FF, $FF, $FF, $FF, $FF, $F8, $7F, $FF
    .byte $F0, $FF, $FF, $FF, $F0, $FF
;; The mouse's icon.
MouseImage:
    .byte $FD, $E0, $FF, $F3, $07, $1C, $3C, $04, $04, $02, $08, $CF, $01, $10, $F7, $A0
    .byte $3D, $40, $01, $E0, $FF, $F3, $01, $20, $7F, $3F, $9C, $FF, $80, $FF, $FE, $FF
    .byte $FF, $3C, $7E, $7C, $FF, $FE, $CF, $1F, $F0, $F3, $0F, $E0, $3C, $0F, $E0, $1F
    .byte $F0, $FF, $FF, $FF, $FF, $FF, $FF, $CF, $FF, $FE

;; A question mark, which <ShowQuestionedIcon> draws to the right of an icon.
QuestionMarkImage:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $CF, $0F, $E0, $F3, $03, $80, $FE, $0C
    .byte $CF, $03, $80, $F7, $E0, $BF, $03, $EF, $03, $FF, $FE, $03, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF

;; A check mark, which marks a test's icon passed and, with <CrossImage>, crosses out an icon.
CheckMarkImage:
    .byte $CF, $07, $80, $F3, $0E, $80, $BE, $1B, $36, $EF, $6C, $7B, $D8, $01, $9E, $B0
    .byte $03, $60, $E7, $06, $C0, $79, $0D, $80, $1B, $DF, $36, $F7, $6C, $3D, $D8, $01
    .byte $B0, $CF, $03, $60, $F3, $06, $C0, $BC, $0D, $80, $1B, $EF, $36, $FB, $6C, $9E
    .byte $D8, $01, $B0, $E7, $03, $60, $38, $F8, $06, $C0, $DC, $0D, $CE, $80, $36, $1B
    .byte $F3, $1B, $36, $3C, $0D, $EC, $06, $D8, $CF, $03, $30, $F3, $01, $E0

;; A stroke from the top left to the bottom right, which with <CheckMarkImage> crosses out an icon.
CrossImage:
    .byte $3C, $03, $C0, $02, $E0, $CF, $01, $B0, $F7, $D8, $7D, $6C, $36, $DF, $1B, $E7
    .byte $0D, $80, $79, $06, $C0, $03, $9E, $60, $01, $B0, $EF, $D8, $FB, $6C, $BE, $36
    .byte $1B, $CF, $0D, $80, $F3, $06, $C0, $3C, $03, $60, $01, $B0, $DF, $D8, $F7, $6C
    .byte $7D, $36, $1B, $9F, $0D, $80, $E7, $06, $C0, $79, $03, $60, $01, $BE, $B0, $D8
    .byte $EF, $6C, $FB, $36, $3E, $1B, $0E, $80
;; A diskette's icon, for floppy boot errors (LBRM84, appendix A).
DisketteImage:
    .byte $FF, $FF, $FF, $FF, $1F, $03, $FF, $FF, $86, $F8, $07, $FF, $FF, $F4, $EF, $0A
    .byte $FB, $05, $BC, $02, $80, $01, $FF, $7D, $78, $84, $CF, $01, $02, $FF, $7C, $01
    .byte $02, $84, $DF, $78, $FF, $FF, $FF, $7F, $07, $10, $FF, $FF, $FF, $80, $03, $FF
    .byte $FF, $FE, $FF, $FF, $FF, $FF
;; The whole Lisa, its screen, disk drives and keyboard: the icon the results show for an unexpected exception.
SystemImage:
    .byte $FF, $0F, $03, $FF, $FF, $FF, $00, $FF, $C0, $07, $FF, $FF, $FF, $FF, $E0, $10
    .byte $0C, $FF, $FF, $F0, $30, $01, $FF, $70, $FF, $F8, $07, $80, $01, $9E, $FF, $01
    .byte $FF, $CF, $07, $80, $FF, $3F, $07, $80, $E7, $01, $FF, $09, $01, $FF, $01, $FF
    .byte $FF, $F8, $40, $07, $80, $0C, $FF, $FF, $F0, $30, $00, $07, $FF, $FF, $FF, $FF
    .byte $E0, $03, $FF, $00, $FF, $FF, $FF, $C0, $03, $FF, $FF, $FF, $00, $FF, $E0, $07
    .byte $FF, $FF, $FF, $FF, $F0, $61, $AA, $AA, $AA, $95, $FF, $18, $FF, $FF, $9F, $5F
    .byte $FF, $FD, $86, $1F, $0A, $AA, $A8, $15, $3F, $07, $FF, $00, $FF, $FF, $FF, $F0
    .byte $03, $FF, $FF, $FF, $FC, $FF, $E0, $FF, $FF, $FF

;; Before the interval, in power cycling.
PowerCyclingText:
    .byte "POWER CYCLING AT ", 0

;; Before the run time, in power cycling.
TimeText:
    .byte "TIME IS ", 0

;; The floppy drive test's title.
DriveTestText:
    .byte "DRIVE TEST", 0

;; Before the count of power cycling's passes.
LoopCountText:
    .byte "LOOP COUNT IS ", 0

;; The parameter memory bus error's message.
ParameterMemoryErrorText:
    .byte "PM BUS ERROR", 0

;; The floppy drive test's failure.
FloppyTestFailedText:
    .byte "FLOPPY TEST FAILED", 0

;; Before the floppy drive test's count of errors.
FloppyErrorCountText:
    .byte "FLOPPY ERROR COUNT IS ", 0

;; The word for testing in English, French and German.
TestingText:
    .byte "TESTING", 0
    .byte "TEST", 0
    .byte "ES WIRD GETESTET", 0

;; The restart button's label in English, French and German.
RestartText:
    .byte "RESTART", 0
    .byte "RECOMMENCER", 0
    .byte "NEU STARTEN", 0

;; The continue button's label in English, French and German.
ContinueText:
    .byte "CONTINUE", 0
    .byte "CONTINUER", 0
    .byte "WEITERMACHEN", 0

;; The startup menu's title and its button's label in English, French and German.
StartupFromText:
    .byte "STARTUP FROM", 0
    .byte "DEMARRER DE", 0
    .byte "STARTEN VON", 0

;; Three periods.
Ellipsis:
    .byte "...", 0

;; The service mode menu's title.
OptionsText:
    .byte "OPTIONS", 0

;; The service mode menu: each option and its key.
OptionTexts:
    .byte "DISPLAY MEM   1", 0
    .byte "SET MEMORY    2", 0
    .byte "CALL PROGRAM  3", 0
    .byte "LOOP ON TEST  4", 0
    .byte "ADJUST VIDEO  5", 0
    .byte "POWER CYCLE   6", 0
    .byte "QUIT          7", 0

;; The codes of the keys 1 to 7, which pick <OptionTexts>.
OptionKeys:
    .byte $F4, $F1, $F2, $F3, $E4, $E1, $E2

;; The tests the service mode's loop-on-test option offers, a line each.
TestMenuText:
    .byte "1 - ROM", RETURN
    .byte "2 - MMU", RETURN
    .byte "3 - VIDEO", RETURN
    .byte "4 - PARITY", RETURN
    .byte "5 - PARA VIA", RETURN
    .byte "6 - KYBD VIA", RETURN
    .byte "7 - COPS", RETURN
    .byte "8 - SCC", RETURN
    .byte "9 - DISK", RETURN
    .byte "A - CLOCK", RETURN
    .byte "B - MEMORY", RETURN
    .byte "C - IO SLOTS", 0

;; The monitor's prompt for address.
AddressPrompt:
    .byte "ADDRESS ?", 0

;; The monitor's prompt for data.
DataPrompt:
    .byte "DATA ?", 0

;; The monitor's prompt for count.
CountPrompt:
    .byte "COUNT ?", 0

;; The monitor's prompt for test.
TestPrompt:
    .byte "TEST ?", 0

;; The service mode's answer to input it doesn't take, from <What>.
WhatPrompt:
    .byte "WHAT ?", 0

    ; Unused: zeros up to the ROM's ID at the end.
    .res $12

;; The ROM's ID: the copyright year and owner, the version and the revision.
RomId:
    .byte "C84APPLE"
    .byte $02

;; The ROM's revision letter, which the screen shows.
RomRevision:
    .byte "H"

;; The word that makes the ROM's checksum 0.
Checksum:
    .dbyt $3F7B
