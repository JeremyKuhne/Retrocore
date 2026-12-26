; retrocore: style=strict

;; The menu's Tape Tester, which shows how loud a tape is. (The +2's has the same screen.)

;; Shows a mark that moves to the right as the tape's input is heard for more of the time. ENTER, SPACE or `1` ends it.
;; Out: carry = set
.proc TestTape
    CALL Done
    DI
    IN A,[UlaPort]
    AND EAR_BIT                         ; what silence reads
    EX AF,AF'
    LD HL,Colors+7*COLUMNS+1            ; six black marks, on the line above
    LD DE,6
    LD B,E
    LD A,D
    Mark:
    LD [HL],A
    ADD HL,DE
    DJNZ Mark
    ;; Counts how many of 2048 readings are 1.
    NextReading:
    LD HL,0
    LD DE,2048
    LD BC,ENTER_ROW<<8|UlaPort
    IN A,[C]
    BIT 0,A                             ; ENTER
    JR Z,Done
    LD B,SPACE_ROW
    IN A,[C]
    BIT 0,A                             ; SPACE
    JR Z,Done
    LD B,DIGITS_1_TO_5_ROW
    IN A,[C]
    BIT 0,A                             ; `1`, or EDIT
    JR Z,Done
    Read:
    DEC DE
    LD A,D
    OR E
    JR Z,HaveCount
    IN A,[UlaPort]
    AND EAR_BIT
    JR Z,Read
    INC HL
    JR Read

    ; HL times 4: H = 0 to 32.
    HaveCount:
    RL L
    RL H
    RL L
    RL H
    EX AF,AF'
    JR Z,SilenceIsZero
    EX AF,AF'
    LD A,COLUMNS                        ; silence reads 1
    SUB H
    LD L,A
    JR Show
    SilenceIsZero:
    EX AF,AF'
    LD L,H
    Show:
    XOR A
    LD H,A
    LD DE,Colors+9*COLUMNS-1
    LD B,COLUMNS
    LD A,TESTER_COLORS
    EI
    HALT
    DI
    Line:
    LD [DE],A
    DEC DE
    DJNZ Line
    INC DE
    ADD HL,DE
    LD A,TESTER_MARK
    LD [HL],A
    JR NextReading
    Done:
    EI
    LD B,25                             ; half a second
    Wait:
    HALT
    DJNZ Wait
    LD HL,Flags
    RES NEW_KEY,[HL]
    SCF
    RET
.endproc
