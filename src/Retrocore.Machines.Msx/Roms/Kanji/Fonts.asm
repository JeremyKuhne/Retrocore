; retrocore: style=strict

;; KANJI NUMBERS AND THE CHARACTERS' DOTS ($620D-$63A5)

;; Turns a kanji in shift JIS into its row and place in JIS.
;; In:    B/C = the first and second byte
;; Out:   A = the row, from 1, C = the place in it, 1 to 94
;; Keeps: DE, HL
.proc GetRowAndPlace
    ; $7F isn't used as a second byte.
    LD A,C
    CP $80
    ADC A,$FF
    CP $9E
    PUSH AF
    JR C,FirstRow
    SUB $5E

    ; Each first byte has two rows.
    FirstRow:
    SUB $3F
    LD C,A
    LD A,B
    CP $E0
    JR C,Low
    SUB $40
    Low:
    SUB $81
    LD B,A
    POP AF
    CCF
    LD A,B
    RLA
    INC A
    RET
.endproc

;; <Squeeze> for all of a kanji.
.proc SqueezeKanji
    LD B,$20
.endproc

;; Makes dots of a character 8 wide fit in 6, in <GlyphBuffer>.
;; In:    B = the bytes
.proc Squeeze
    LD HL,GlyphBuffer
    LD D,0
    NextByte:
    LD E,[HL]
    PUSH HL
    LD HL,SqueezeTable
    ADD HL,DE
    LD A,[HL]
    POP HL
    LD [HL],A
    INC HL
    DJNZ NextByte
    RET
.endproc

;; Reads a character from the ROM of characters 12 dots wide. <GlyphBuffer> gets it.
;; In:    HL = its number: a character of a single byte's code; for a kanji the first byte in shift JIS less $80 or $C0,
;;   plus $0D, in H, and the second byte less $40 in L
.proc ReadNarrowCharacter
    ; The device of the expanded ports that was chosen, which gets chosen again at the end.
    IN A,[DeviceSelect]
    PUSH AF
    LD A,NARROW_FONT_DEVICE
    OUT [DeviceSelect],A
    PUSH HL

    ; Port $40, or $41 for level 2, from number $253F on, reads 8 if the characters are there at once. Otherwise
    ; block 3 of the device is chosen first.
    LD DE,$253F
    OR A
    SBC HL,DE
    POP HL
    IN A,[DevicePort1]
    JR NC,CheckDevice
    IN A,[DeviceSelect]
    CheckDevice:
    CP 8
    JR Z,Read
    LD A,3
    OUT [NarrowFontBlock],A
    Read:
    CALL ReadNarrowDots
    POP AF
    CPL
    OUT [DeviceSelect],A
    RET
.endproc

;; Reads the 18 bytes of a character: 12 lines of 12 dots. Two empty lines go above them, and two below. <GlyphBuffer>
;; gets it.
;; In:    HL = the character's number
.proc ReadNarrowDots
    LD A,H
    OUT [NarrowFontHigh],A
    LD A,L
    OUT [NarrowFontLow],A
    LD HL,0
    LD [GlyphBuffer],HL
    LD [GlyphBuffer + 8],HL
    LD [GlyphBuffer + 22],HL
    LD [GlyphBuffer + 30],HL
    LD IY,GlyphBuffer + 2
    CALL ReadSixLines
    LD IY,GlyphBuffer + 16
.endproc

;; Reads 6 lines of 12 dots, two lines in three bytes.
;; In:    IY = where the left halves go; the right ones go 8 bytes on
.proc ReadSixLines
    LD B,3
    NextPair:
    IN A,[NarrowFontData]
    LD [IY],A
    RRCA
    RRCA
    AND $C0
    LD C,A
    IN A,[NarrowFontData]
    LD E,A
    RRCA
    RRCA
    AND $3F
    OR C
    LD [IY+8],A
    LD A,E
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD C,A
    IN A,[NarrowFontData]
    LD E,A
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    OR C
    LD [IY+1],A
    LD A,E
    ADD A,A
    ADD A,A
    LD [IY+9],A
    INC IY
    INC IY
    DJNZ NextPair
    RET
.endproc

;; Makes the dots of two hexadecimal digits, side by side, for half of a kanji that there is no ROM for.
;; In:    A = the byte, less $20, DE = where the 16 bytes go
;; Out:   DE = the address after them
.proc MakeCodeDigits
    ADD A,$20
    PUSH AF
    RRCA
    RRCA
    RRCA
    RRCA
    CALL DrawDigit
    POP AF
.endproc

;; Makes the dots of a hexadecimal digit.
;; In:    A = the digit in bits 0 to 3, DE = where the 8 bytes go
;; Out:   DE = the address after them
.proc DrawDigit
    AND $0F

    ; The digit's character.
    CP $0A
    SBC A,$69
    DAA
    LD L,A
    CALL GetFontAddress
    LD BC,8
    LDIR
    RET
.endproc

;; Makes the left half of <GlyphBuffer> of a character of the BIOS's font, each line of it twice.
;; In:    C = the character
;; Keeps: HL
.proc MakeCharacter
    LD DE,GlyphBuffer
.endproc

;; <MakeCharacter> for either half.
;; In:    C = the character, DE = <GlyphBuffer>, or 8 after it for the right half
;; Keeps: HL
.proc MakeCharacterAt
    PUSH HL
    LD L,C
    CALL GetFontAddress
    LD C,2
    NextQuarter:
    LD B,4
    NextLine:
    LD A,[HL]
    INC HL
    LD [DE],A
    INC DE
    LD [DE],A
    INC DE
    DJNZ NextLine
    LD A,8
    ADD A,E
    LD E,A
    DEC C
    JR NZ,NextQuarter
    POP HL
    RET
.endproc

;; Gets where a character of the BIOS's font is.
;; In:    L = the character
;; Out:   HL = the address
;; Keeps: A, DE
.proc GetFontAddress
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD BC,[FONT_ADDRESS]
    ADD HL,BC
    RET
.endproc

;; Makes the left half of <GlyphBuffer> twice as wide, over both halves.
;; In:    IX = the driver's work
.proc Widen
    LD IY,GlyphBuffer
    CALL WidenQuarter
    LD IY,GlyphBuffer + 16
.endproc

;; Makes 8 lines of dots twice as wide, two equal lines at a time.
;; In:    IY = the left half of the lines; the right one is 8 bytes on, IX = the driver's work
.proc WidenQuarter
    LD D,4
    NextPair:
    LD E,2
    LD A,[IY]
    NextHalf:
    LD B,4
    BIT 6,[IX + DRIVER_MODE]
    JR Z,MakeHalf
    DEC B                               ; 3 dots become 6
    MakeHalf:
    LD C,0

    ; Shifts the dot in twice.
    NextDot:
    ADD A,A
    RL C
    RRC C
    RL C
    RL C
    DJNZ NextDot
    BIT 6,[IX + DRIVER_MODE]
    JR Z,Store
    RL C
    RL C
    Store:
    LD [IY],C
    LD [IY+1],C
    LD BC,8
    ADD IY,BC
    DEC E
    JR NZ,NextHalf
    LD BC,-14 & $FFFF
    ADD IY,BC
    DEC D
    JR NZ,NextPair
    RET
.endproc

;; Puts a character 8 dots wide in the middle of 12.
.proc Center
    LD IY,GlyphBuffer
    CALL CenterQuarter
    LD IY,GlyphBuffer + 16
.endproc

;; Puts 8 lines of 8 dots in the middle of 12, two equal lines at a time.
;; In:    IY = the left half of the lines; the right one is 8 bytes on
.proc CenterQuarter
    LD B,4
    NextPair:
    LD A,[IY]
    RRCA
    RRCA
    LD C,A
    AND $3C
    LD [IY],A
    LD [IY+1],A
    LD A,C
    RRCA
    RRCA
    AND $F0
    LD [IY+8],A
    LD [IY+9],A
    INC IY
    INC IY
    DJNZ NextPair
    RET
.endproc

;; Gets how many columns of the screen are left free, so that a line shorter than the screen is in the middle.
;; In:    IX = the driver's work
;; Out:   A = the columns
;; Keeps: BC, DE, HL
.proc GetLeftColumns
    PUSH BC
    CALL GetScreenColumns

    ; Half of what is left over, rounded up.
    LD A,[LineLength]
    NEG
    ADD A,B
    INC A
    AND A
    RRA
    POP BC
    RET
.endproc

;; Gets the columns that fit in the screen's width.
;; In:    IX = the driver's work
;; Out:   B = the columns
;; Keeps: DE, HL
.proc GetScreenColumns
    LD A,[IX + DRIVER_MODE]
    AND 7
    LD BC,8 * 256 + 10                  ; SCREEN 3
    CP 2
    JR Z,Choose
    LD BC,64 * 256 + 80                 ; SCREEN 6 and 7
    CP 5
    JR Z,Choose
    CP 6
    JR Z,Choose
    LD BC,32 * 256 + 40
    Choose:
    BIT 6,[IX + DRIVER_MODE]            ; 16 or 12 dots wide
    RET Z
    LD B,C
    RET
.endproc
