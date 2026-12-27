; retrocore: style=strict

;; COPY EXP: the screen on a printer that knows Epson's commands, with a pattern of dots for each color.
;;
;; The picture comes out on its side. A line of the print is two of the screen's columns of dots. The first one, at the
;; paper's top, is the screen's right edge, and each goes down the screen from left to right on the paper. Each of the
;; screen's dots becomes four columns of three pins.

;; COPY EXP: prints the screen with colors as patterns, and with INVERSE dark for light.
;; Errors: BREAK into program, Nonsense in BASIC
.proc CopyColors
    XOR A
    CALL UseEditorStack
    LD [CopyInverse],A
    CALL UseBasicStack
    CallBasic Basic48::Restart20
    CP Token::INVERSE
    JR NZ,NotInverse
    LD A,$FC                            ; the six pins that are used
    CALL UseEditorStack
    LD [CopyInverse],A
    CALL UseBasicStack
    CallBasic Basic48::Restart20
    NotInverse:
    CALL EndOfStatement
    LD A,[PlusSwitch]
    LD BC,PlusPort
    SET PRINTER_STROBE_BIT,A
    DI
    LD [PlusSwitch],A
    OUT [C],A
    EI
    CALL UseEditorStack
    DI
    LD A,ESCAPE
    CALL PrintCopyByte
    LD A,'3'                            ; the line feed, in 216ths of an inch
    CALL PrintCopyByte
    LD HL,CopyLineFeed
    LD A,[HL]
    CALL PrintCopyByte
    LD HL,Screen+COLUMNS-1              ; the last column of characters
    LD E,COLUMNS
    NextCharacterColumn:
    PUSH HL
    LD D,%00000001                      ; the rightmost two dots
    NextTwoDots:
    PUSH DE
    PUSH HL
    LD HL,GraphicsLineStart
    CALL PrintCopyCodes
    POP HL
    POP DE
    PUSH HL
    NextRow:
    CALL PrintTwoDots
    LD A,H                              ; HL = the row below
    AND 7
    INC H
    CP 7
    JR NZ,NextRow
    LD A,H
    SUB 8                               ; the next line of characters
    LD H,A
    LD A,L
    ADD A,COLUMNS
    LD L,A
    JR NC,NextRow
    LD A,H
    ADD A,8                             ; the next third of the screen
    LD H,A
    CP >Colors
    JR NZ,NextRow
    POP HL
    SLA D
    SLA D
    JR NC,NextTwoDots                   ; there are more dots in the bytes
    POP HL
    DEC HL
    DEC E
    JR NZ,NextCharacterColumn
    LD A,ESCAPE
    CALL PrintCopyByte
    LD A,'@'                            ; the printer as it was at its start
    CALL PrintCopyByte
    EI
    CALL UseBasicStack
    RET
.endproc

;; Sends a byte to the printer, with BASIC's stack.
;; In: A = the byte; the editor's stack is in use, and interrupts are off
.proc PrintCopyByte
    EI
    CALL UseBasicStack
    CALL SendSerialByte
    CALL UseEditorStack
    DI
    RET
.endproc

;; Sends bytes to the printer, up to <TEXT_END>.
;; In: HL = the bytes
.proc PrintCopyCodes
    LD A,[HL]
    CP TEXT_END
    RET Z
    PUSH HL
    CALL PrintCopyByte
    POP HL
    INC HL
    JR PrintCopyCodes
.endproc

;; Prints two of a row's dots, as four bytes of six pins.
;; In: HL = the dots' byte; D = the right one's bit
;; Keeps: AF, DE, HL
.proc PrintTwoDots
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH HL
    CALL GetDotColors
    POP HL
    CALL ClearPins
    CALL AddDotPattern
    CALL MakeRoomForDot
    SLA D                               ; the dot to its left
    CALL AddDotPattern
    CALL MoveToTop
    LD B,4
    LD HL,DiskBuffer
    NextByte:
    LD A,[HL]
    PUSH BC
    PUSH HL
    LD HL,CopyInverse
    XOR [HL]
    CALL PrintCopyByte
    POP HL
    POP BC
    INC HL
    DJNZ NextByte
    POP DE
    POP HL
    POP AF
    RET
.endproc

;; Gets the colors of a byte of the screen.
;; In: HL = the byte's address
;; Out: E = the colors; HL = their address
;; Keeps: AF, BC, D
.proc GetDotColors
    PUSH AF
    LD A,H
    AND %00011000
    SRL A
    SRL A
    SRL A
    OR >Colors
    LD H,A
    LD E,[HL]
    POP AF
    RET
.endproc

;; Clears the four bytes for the printer.
;; Keeps: A, C, DE, HL
.proc ClearPins
    PUSH HL
    LD HL,DiskBuffer
    LD B,4
    Next:
    LD [HL],0
    INC HL
    DJNZ Next
    POP HL
    RET
.endproc

;; Moves the pins of the first dot up by three.
;; Keeps: A, BC, DE, HL
.proc MakeRoomForDot
    PUSH HL
    PUSH BC
    LD HL,DiskBuffer
    LD B,4
    Next:
    SLA [HL]
    SLA [HL]
    SLA [HL]
    INC HL
    DJNZ Next
    POP BC
    POP HL
    RET
.endproc

;; Moves the pins up by two, to the printer's top six.
;; Keeps: A, C, DE
.proc MoveToTop
    LD HL,DiskBuffer
    LD B,4
    Next:
    SLA [HL]
    SLA [HL]
    INC HL
    DJNZ Next
    RET
.endproc

;; Puts the pattern of a dot's color in the lowest three pins of the four bytes.
;; In: HL = the dot's byte; D = its bit; E = its colors
;; Keeps: DE, HL
.proc AddDotPattern
    PUSH DE
    PUSH HL
    LD A,D
    AND [HL]
    LD A,E
    JR NZ,HaveColor                     ; the ink
    SRL A
    SRL A
    SRL A
    HaveColor:
    AND WHITE
    BIT 6,E                             ; <BRIGHT_BIT>
    JR Z,HavePattern
    OR 8
    HavePattern:
    LD HL,PatternOffsets
    LD D,0
    LD E,A
    ADD HL,DE
    LD E,[HL]
    LD HL,DotPatterns
    ADD HL,DE
    LD B,4
    LD DE,DiskBuffer
    Next:
    LD A,[DE]
    OR [HL]
    LD [DE],A
    INC HL
    INC DE
    DJNZ Next
    POP HL
    POP DE
    RET
.endproc

;; Where each color's pattern is in <DotPatterns>: the eight colors, and then the bright ones.
PatternOffsets:
    .byte 0,4,8,12,16,20,24,28,32,36,40,44,48,52,56,60

;; The patterns of the colors, in four bytes of three pins each. Black is solid, and bright white is empty.
DotPatterns:
    .byte %111,%111,%111,%111           ; black
    .byte %111,%101,%111,%111           ; blue
    .byte %011,%111,%110,%111           ; red
    .byte %111,%011,%110,%011           ; magenta
    .byte %110,%011,%110,%011           ; green
    .byte %110,%101,%010,%101           ; cyan
    .byte %010,%101,%010,%101           ; yellow
    .byte %001,%110,%011,%100           ; white
    .byte %111,%111,%111,%111           ; black
    .byte %101,%010,%011,%100           ; bright blue
    .byte %110,%001,%010,%001           ; bright red
    .byte %001,%100,%010,%100           ; bright magenta
    .byte %100,%000,%100,%001           ; bright green
    .byte %001,%000,%100,%000           ; bright cyan
    .byte %000,%010,%000,%000           ; bright yellow
    .byte %000,%000,%000,%000           ; bright white

;; Starts a line of <CopyColors>'s: a new line, and graphics with 768 columns.
GraphicsLineStart:
    .byte Control::ENTER, LINE_FEED, ESCAPE, 'L', <768, >768
    .byte TEXT_END
