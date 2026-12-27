; retrocore: style=strict

;; COPY: prints the screen on a printer with Epson's graphics, on the RS232 port, or the +2A's and +3's parallel port
;; unless `PRINT_SERIAL` is set.

;; Prints the 176 upper lines of the screen, in 44 lines of the paper. Each dot is two high and three wide.
;; Errors: BREAK into program
.proc PrintScreen
    LD HL,PrintedLine
    LD [HL],43
    NextLine:
    LD HL,LineStart
    CALL SendSerialBytes
    CALL PrintDotLine
    LD HL,LineEnd
    CALL SendSerialBytes
    LD HL,PrintedLine
    XOR A
    CP [HL]
    JR Z,Done
    DEC [HL]
    JR NextLine
    Done:
    LD HL,SetNormalSpacing
    CALL SendSerialBytes
    RET
.endproc

;; Prints four lines of the screen as one of the paper.
;; In: PrintedLine = 43 for the top one, to 0
.proc PrintDotLine
    LD HL,PrintedColumn
    LD [HL],$FF
    Next:
    CALL PrintDotColumn
    LD HL,PrintedColumn
    XOR A
    CP [HL]
    RET Z
    DEC [HL]
    JR Next
.endproc

;; Prints four dots, from the top down, as a byte, three times.
;; In: PrintedLine = the line; PrintedColumn = 255 for the left column, to 0
.proc PrintDotColumn
    LD DE,%11000000<<8
    LD BC,[PrintedColumn]
    SCF                                 ; B = the upper dot's y: 4 times the line, and 3
    RL B
    SCF
    RL B
    LD A,C
    CPL                                 ; C = its x
    LD C,A
    XOR A
    PUSH AF
    PUSH DE
    PUSH BC
    NextDot:
    CALL TestDot
    POP BC
    POP DE
    LD E,0
    JR Z,HaveDot                        ; it isn't set
    LD E,D
    HaveDot:
    POP AF
    OR E
    PUSH AF
    DEC B
    SRL D
    SRL D
    PUSH DE
    PUSH BC
    JR NC,NextDot                       ; the last one's bits were 1 and 0
    POP BC
    POP DE
    POP AF
    LD B,3
    NextTime:
    PUSH BC
    PUSH AF
    CALL SendSerialByte
    POP AF
    POP BC
    DJNZ NextTime
    RET
.endproc

;; Sends a sequence to the printer.
;; In: HL = the count of the bytes, with the bytes after it
;; Out: HL = the byte after them
.proc SendSerialBytes
    LD B,[HL]
    INC HL
    Next:
    LD A,[HL]
    PUSH HL
    PUSH BC
    CALL SendSerialByte
    POP BC
    POP HL
    INC HL
    DJNZ Next
    RET
.endproc

;; Tests a dot of the screen.
;; In: C = its x; B = its y
;; Out: zero = set if it isn't set
.proc TestDot
    CallBasic Basic48::GetDotAddress
    LD B,A
    INC B
    XOR A
    SCF
    Rotate:
    RRA
    DJNZ Rotate
    AND [HL]
    RET
.endproc

;; The sequence before a line: the lines are 7/72 inches apart, and 768 bytes of dots follow, at double density.
LineStart:
    .byte 6
    .byte ESCAPE, '1'
    .byte ESCAPE, 'L'
    .word 768

;; The sequence after a line.
LineEnd:
    .byte 1
    .byte LINE_FEED

;; The sequence at the end: the lines are as far apart as they were set to be.
SetNormalSpacing:
    .byte 2
    .byte ESCAPE, '2'
