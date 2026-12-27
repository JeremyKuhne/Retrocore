; retrocore: style=strict

;; Printing the screen, for the monitor.

;; Prints the screen, in graphics mode 2. The keys CTRL and STOP together end it.
;; In: A = the printer's type: 0 for an MSX printer, 2 for an Epson, and 1 more for one dot in place of two for each
;;   point of the screen; DE = the address in video RAM of the screen's characters
;; Out: carry = set if it was ended in the zeros at the start, or if the keys are still down at the end
.proc PrintScreen
    LD [PrintedNames],DE
    LD HL,%0100110000000000             ; black and the two darker blues
    LD [PrintedDarkColors],HL
    LD HL,$0400                         ; colors 0 and 0, and their shade
    LD [PrintedColors],HL

    ; Send 256 zeros, in case the printer still waits for graphics.
    LD C,A
    XOR A
    LD B,A
    NextZero:
    CALL PrintByte
    RET C
    DJNZ NextZero

    ; Set the space between lines.
    LD A,C
    LD [PrinterType],A
    LD HL,EpsonSpacing
    CP PRINTER_EPSON
    JR NC,SetSpacing
    LD HL,MsxWideSpacing
    RRA
    JR NC,SetSpacing
    LD HL,MsxSpacing
    SetSpacing:
    CALL PrintText

    ; Print 24 lines of 32 characters.
    LD C,24
    LD D,0
    NextLine:
    LD B,32
    LD E,0
    PUSH BC
    PUSH DE
    LD A,[PrinterType]
    RR A                                ; zero = set for an MSX printer
    LD HL,WideGraphics
    JR NC,ChoosePrinter
    LD HL,Graphics
    ChoosePrinter:
    JR Z,StartLine
    LD DE,7                             ; the Epson's string is after the MSX printer's
    ADD HL,DE
    StartLine:
    CALL PrintText
    POP DE
    POP BC
    NextCharacter:
    PUSH BC
    PUSH DE
    CALL FindPrintedCharacter
    CALL PrintCharacter
    POP DE
    POP BC
    JR C,Finish
    INC E
    DJNZ NextCharacter
    CALL EndPrintedLine
    JR C,Finish
    INC D
    DEC C
    JR NZ,NextLine
    Finish:
    LD HL,EpsonEnd
    LD A,[PrinterType]
    CP PRINTER_EPSON
    JR NC,SendEnd
    LD HL,MsxEnd
    SendEnd:
    CALL PrintText
.endproc

;; Ends a line on the printer.
;; Out: carry = as <PrintText> leaves it
.proc EndPrintedLine
    CALL PrintInline
    .byte $02, $0D, $0A                 ; the text: two bytes, CR and LF
    RET
.endproc

;; Sets an Epson's space between lines to 8 dots. Each text starts with its length.
EpsonSpacing:
    .byte 3, ESC, "A", 8

;; Sets an MSX printer to proportional characters and 16/144 inch between lines.
MsxWideSpacing:
    .byte 6, ESC, "P", ESC, "T16"

;; Sets an MSX printer's 16/144 inch between lines.
MsxSpacing:
    .byte 4, ESC, "T16"

;; Sets an Epson's 1/6 inch between lines again.
EpsonEnd:
    .byte 2, ESC, "2"

;; Sets an MSX printer's characters and space between lines back.
MsxEnd:
    .byte 4, ESC, "N", ESC, "A"

;; Starts 512 columns of graphics on an MSX printer, and on an Epson.
WideGraphics:
    .byte 6, ESC, "S0512"
    .byte 4, ESC, "L", <512, >512

;; Starts 256 columns of graphics on an MSX printer, and on an Epson.
Graphics:
    .byte 6, ESC, "S0256"
    .byte 4, ESC, "K", <256, >256

;; Finds the pattern of a character of the screen.
;; In: D = its line; E = its column
;; Out: HL = the pattern's address in video RAM
.proc FindPrintedCharacter
    XOR A
    LD B,3
    NextBit:
    SRL D
    RRA
    DJNZ NextBit
    ADD A,E
    LD E,A
    LD HL,[PrintedNames]
    ADD HL,DE
    CALL SetReadAddress
    EX [SP],HL
    EX [SP],HL
    IN A,[VdpData]
    LD L,A
    LD H,D
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    RET
.endproc

;; Prints the 8 columns of a character.
;; In: HL = its pattern's address in video RAM
;; Out: carry = set if the printing was ended
.proc PrintCharacter
    LD DE,PrinterLine
    CALL ReadPrintedPattern
    EX DE,HL
    LD BC,8<<8|8
    NextColumn:
    PUSH BC
    LD HL,PrinterLine
    LD A,[PrinterType]
    LD C,A

    ; Take the highest bit of each row, the first row's in bit 0 for an MSX printer and in bit 7 for an Epson.
    XOR A
    BIT PRINTER_EPSON_BIT,C
    JR NZ,NextEpsonRow
    NextMsxRow:
    RL [HL]
    RRA
    INC HL
    DJNZ NextMsxRow
    JR Print
    NextEpsonRow:
    RL [HL]
    RLA
    INC HL
    DJNZ NextEpsonRow
    Print:
    BIT 0,C
    POP BC
    JR NZ,PrintOnce
    CALL PrintByte
    RET C
    PrintOnce:
    CALL PrintByte
    RET C
    DEC C
    JR NZ,NextColumn
    EX DE,HL
    AND A
    RET
.endproc

;; Reads a character's pattern with a bit set for each point to print black. The rows go to the first 8 bytes.
;; In: HL = the pattern's address in video RAM; DE = the address of 16 bytes
;; Out: HL = the address after the pattern
.proc ReadPrintedPattern
    ; Read the 8 rows' colors, which are 8K after the patterns, then the patterns.
    PUSH HL
    SET 5,H
    LD B,8
    CALL ReadVideoRam
    POP HL
    PUSH DE
    LD B,8
    CALL ReadVideoRam
    EX [SP],HL
    LD B,8
    NextRow:
    PUSH BC
    DEC HL
    DEC DE
    LD BC,[PrintedColors]
    LD A,[HL]

    ; The shade is 1 if both colors print black, 2 for the points that are set, 3 for the others and 4 for none.
    CP C
    JR Z,GotShade
    LD [PrintedColors],A
    LD B,1
    RRA
    RRA
    RRA
    RRA
    CALL IsDark
    JR C,TestBackground
    INC B
    INC B
    TestBackground:
    LD A,[HL]
    CALL IsDark
    JR C,GotShade
    INC B
    GotShade:
    LD A,B
    LD [PrintedShade],A
    LD A,$FF
    DEC B
    JR Z,Store
    LD A,[DE]
    DEC B
    JR Z,Store
    CPL
    DEC B
    JR Z,Store
    XOR A
    Store:
    LD [HL],A
    POP BC
    DJNZ NextRow
    POP HL
    RET
.endproc

;; Checks if a color prints black.
;; In: A = the color, in bits 0 to 3
;; Out: carry = set if it does
;; Keeps: BC, DE, HL
.proc IsDark
    AND $0F
    PUSH HL
    LD HL,[PrintedDarkColors]
    INC A
    NextColor:
    ADD HL,HL
    DEC A
    JR NZ,NextColor
    POP HL
    RET
.endproc

;; Reads bytes of video RAM.
;; In: HL = the address there; DE = where to; B = how many
;; Out: HL, DE = after them
.proc ReadVideoRam
    CALL SetReadAddress
    DI
    EX [SP],HL
    EX [SP],HL
    NextByte:
    IN A,[VdpData]
    INC HL
    LD [DE],A
    INC DE
    DJNZ NextByte
    EI
    RET
.endproc

;; Sets the address that video RAM is read from.
;; Interrupts are off when it returns.
;; In: HL = the address
;; Keeps: BC, DE, HL
.proc SetReadAddress
    DI
    LD A,L
    OUT [VdpControl],A
    LD A,H
    AND $3F
    OUT [VdpControl],A
    RET
.endproc

;; Prints the text after the call, which starts with its length, and returns after it.
;; Keeps: DE, HL
.proc PrintInline
    EX [SP],HL
    CALL PrintText
    EX [SP],HL
    RET
.endproc

;; Prints a text.
;; In: HL = the text, which starts with its length
;; Out: HL = after it; carry = set if the printing was ended
;; Keeps: DE
.proc PrintText
    LD B,[HL]
    INC HL
    AND A
    NextCharacter:
    JR C,Skip
    LD A,[HL]
    CALL PrintByte
    Skip:
    INC HL
    DJNZ NextCharacter
    RET
.endproc

; retrocore: ignore=keeps:A -- the AND A leaves it as it is
;; Sends a byte to the printer when it is ready, unless CTRL and STOP are down.
;; In: A = the byte
;; Out: carry = set if the printing was ended
;; Keeps: A, BC, DE, HL
.proc PrintByte
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    Wait:
    CALL IsStopped
    JR C,Ended
    IN A,[PrinterStrobe]
    RRCA                                ; bit 1 is set while the printer is busy
    RRCA
    JR C,Wait
    POP HL
    POP DE
    POP BC
    POP AF
    DI
    OUT [PrinterData],A
    PUSH AF
    XOR A
    OUT [PrinterStrobe],A
    DEC A
    OUT [PrinterStrobe],A
    POP AF
    EI
    AND A
    RET
    Ended:
    POP HL
    POP DE
    POP BC
    POP AF
    SCF
    RET
.endproc

;; Checks if CTRL and STOP are both down.
;; Out: carry = set if they are
;; Keeps: BC, DE, HL
.proc IsStopped
    DI
    IN A,[KeyboardRow]
    AND $F0
    OR 7
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    AND %10000                          ; STOP
    JR NZ,Done
    IN A,[KeyboardRow]
    AND $F0
    OR 6
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    AND %10                             ; CTRL
    JR NZ,Done
    SCF
    Done:
    EI
    RET
.endproc
