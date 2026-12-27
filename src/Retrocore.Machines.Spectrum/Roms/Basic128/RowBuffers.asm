; retrocore: style=strict

;; The rows above and below the screen, and making rows from a program line.

;; <RowsBelowCount> and what follows it for an empty buffer, after the count.
NoRowsBelow:
    .byte 5
    .byte 0                             ; RowsBelowCount
    .byte 0, 0                          ; not used
    .word RowsBelow                     ; not used: it is in the first row

;; Empties <RowsBelow>.
.proc ClearRowsBelow
    LD HL,NoRowsBelow
    LD DE,RowsBelowCount
    JP CopyCounted
.endproc

;; Gets the next row from below the screen. An empty buffer gets those of the line after <LineBelow> first.
;; Out: HL = the row, an empty one after the program's end, carry = set
;; Keeps: BC, DE
.proc TakeRowBelow
    PUSH BC
    PUSH DE
    LD HL,RowsBelowCount
    PUSH HL
    LD A,[HL]
    OR A
    JR NZ,TakeNext
    PUSH HL
    CALL ResetProgramText
    LD HL,[LineBelow]
    CALL GetLineAfter
    JR NC,MakeLine                      ; there are no more lines: an empty one, with line 0
    LD [LineBelow],HL
    MakeLine:
    LD B,H
    LD C,L
    POP HL
    CALL MakeRows
    DEC A
    JR StoreCount
    TakeNext:
    LD HL,EditorFlags
    RES LINE_FULL,[HL]

    ; The buffer's first row is the one that is given. The others go up by one.
    LD HL,RowsBelow
    LD D,H
    LD E,L
    LD BC,.sizeof(TextRow)
    ADD HL,BC
    LD BC,20*.sizeof(TextRow)
    LDIR
    DEC A
    SCF
    StoreCount:
    POP DE
    LD [DE],A
    LD HL,RowsBelow
    POP DE
    POP BC
    RET
.endproc

;; Puts a row in the buffer below the screen. A line that is there from its first row on isn't kept: its number is
;; enough.
;; In: DE = the row
;; Out: carry = clear if the buffer is full
;; Keeps: BC, DE
.proc PutRowBelow
    PUSH BC
    PUSH DE
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD A,[HL]
    CPL
    AND 1<<HAS_LINE|1<<FIRST_ROW
    JR NZ,Put
    PUSH HL
    PUSH DE
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    PUSH DE
    CALL ResetProgramText
    POP HL
    CALL GetLineBefore
    JR NC,LineSet
    LD [LineBelow],HL                   ; so that the next line is this one
    LineSet:
    POP DE
    POP HL
    Put:
    BIT FIRST_ROW,[HL]
    LD HL,RowsBelowCount
    PUSH HL
    JR Z,NotFirst
    LD A,0
    SCF
    JR TakeRowBelow::StoreCount
    NotFirst:
    LD A,[HL]
    CP 20
    JR Z,TakeRowBelow::StoreCount
    LD BC,.sizeof(TextRow)
    LD HL,RowsBelow
    EX DE,HL
    LDIR

    ; The rows go down by one. The first one stays as it is, too.
    LD HL,RowsBelow+21*.sizeof(TextRow)-1
    LD D,H
    LD E,L
    LD BC,.sizeof(TextRow)
    OR A
    SBC HL,BC
    LD BC,20*.sizeof(TextRow)
    LDDR
    INC A
    SCF
    JR TakeRowBelow::StoreCount
.endproc

;; Puts a character in the line's first row below the screen.
;; In: A = the character; HL = the <TextRow::FLAGS> of the screen's last row
;; Keeps: BC, DE
.proc PutCharacterBelow
    PUSH BC
    PUSH DE
    PUSH AF
    LD B,0
    LD C,1
    PUSH HL
    CALL GetRowBelow
    POP HL
    BIT LAST_ROW,[HL]                   ; the line has ended on the screen
    RES LAST_ROW,[HL]
    JR NZ,NextRow
    InRow:
    CALL FindPlaceRight
    POP AF
    WithColumn:
    CALL PutInRow
    JR Z,Done
    PUSH AF
    LD B,0
    INC C
    LD A,C
    CP 21
    JR C,NextRow

    ; The last row is full.
    DEC HL
    LD A,[HL]
    INC HL
    CP 0
    JR Z,NextRow
    PUSH HL
    LD HL,EditorFlags
    SET LINE_FULL,[HL]
    POP HL
    NextRow:
    BIT GOES_ON,[HL]
    SET GOES_ON,[HL]
    RES LAST_ROW,[HL]
    CALL GetRowBelow
    JR NZ,InRow
    PUSH BC
    PUSH DE
    CALL ClearRowEnd
    LD [HL],1<<LAST_ROW
    POP DE
    POP BC
    CALL IndentRow
    POP AF
    JR WithColumn
    Done:
    LD A,C
    LD [RowsBelowCount],A
    SET LAST_ROW,[HL]
    POP DE
    POP BC
    RET
.endproc

;; Finds a row of <RowsBelow>.
;; In: C = its number, from 1
;; Out: DE = its address
;; Keeps: AF, BC
.proc GetRowBelow
    LD HL,RowsBelow
    JP GetRow::WithBase
.endproc

;; Takes the first character out of the rows below the screen.
;; Out: A = the character, or 0 for none
;; Keeps: BC, DE
.proc TakeCharacterBelow
    PUSH BC
    PUSH DE
    LD HL,EditorFlags
    RES LINE_FULL,[HL]
    LD A,[RowsBelowCount]
    LD C,A
    OR A
    LD A,0
    JR Z,Done
    NextRow:
    CALL GetRowBelow
    PUSH AF
    LD B,0
    CALL FindPlaceRight
    JR NC,RowEmpty
    POP AF
    CALL TakeFromRow
    PUSH AF
    PUSH BC
    LD B,0
    CALL FindPlaceRight
    POP BC
    JR C,RowDone
    RowEmpty:
    INC HL                              ; HL = the row's <TextRow::FLAGS>
    LD A,[HL]
    PUSH AF
    PUSH BC
    LD A,C
    CP 1
    JR NZ,RowBefore
    LD A,[LastRow]
    LD C,A
    CALL GetRow
    JR HaveRowBefore
    RowBefore:
    DEC C
    CALL GetRowBelow
    HaveRowBefore:
    POP BC
    POP AF
    LD HL,TextRow::FLAGS
    ADD HL,DE
    RES GOES_ON,[HL]
    OR [HL]
    LD [HL],A
    LD HL,RowsBelowCount
    DEC [HL]
    RowDone:
    POP AF
    DEC C
    JR NZ,NextRow
    SCF
    Done:
    POP DE
    POP BC
    RET
.endproc

;; <RowsAboveCount> and <RowsAboveNext> for an empty buffer, after the count.
NoRowsAbove:
    .byte 3
    .byte 0
    .word RowsAbove

;; Empties <RowsAbove>.
.proc ClearRowsAbove
    LD HL,NoRowsAbove
    LD DE,RowsAboveCount
    JP CopyCounted
.endproc

;; Gets the last row from above the screen. An empty buffer gets those of the line before <LineAbove> first.
;; Out: HL = the row; carry = clear if there is none
;; Keeps: BC, DE
.proc TakeRowAbove
    PUSH BC
    PUSH DE
    LD HL,RowsAboveCount
    PUSH HL
    LD A,[HL]
    OR A
    JR NZ,TakeLast
    PUSH HL
    CALL ResetProgramText
    LD HL,[LineAbove]
    CALL GetLineBefore
    JR NC,MakeLine
    LD [LineAbove],HL
    MakeLine:
    LD B,H
    LD C,L
    POP HL
    INC HL                              ; HL = the row that is given if there is no line
    INC HL
    INC HL
    JR NC,StoreCount
    CALL MakeRows
    DEC A
    EX DE,HL
    JR StoreCount
    TakeLast:
    LD HL,[RowsAboveNext]
    LD BC,.sizeof(TextRow)
    SBC HL,BC
    SCF
    DEC A
    StoreCount:
    EX DE,HL
    POP HL
    JR NC,StoreNext
    LD [HL],A
    StoreNext:
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
    POP DE
    POP BC
    RET
.endproc

;; Puts a row in the buffer above the screen. A line that is there up to its last row isn't kept: its number is enough.
;; In: DE = the row
;; Out: carry = clear if the buffer is full
;; Keeps: BC, DE
.proc PutRowAbove
    PUSH BC
    PUSH DE
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD A,[HL]
    CPL
    AND 1<<HAS_LINE|1<<FIRST_ROW
    JR NZ,Put
    PUSH DE
    PUSH HL
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    LD [LineAbove],DE
    POP HL
    POP DE
    Put:
    BIT LAST_ROW,[HL]
    LD HL,RowsAboveCount
    PUSH HL
    JR Z,NotLast

    ; The line at the top of the screen is the next one now.
    PUSH HL
    CALL ResetProgramText
    LD HL,[LineAbove]
    CALL GetLineAfter
    LD [LineAbove],HL
    POP HL
    INC HL
    INC HL
    INC HL
    LD A,0
    SCF
    JR TakeRowAbove::StoreCount
    NotLast:
    LD A,[HL]
    CP 20
    JR Z,Full
    INC A
    LD HL,[RowsAboveNext]
    LD BC,.sizeof(TextRow)
    EX DE,HL
    LDIR
    EX DE,HL
    SCF
    JR TakeRowAbove::StoreCount
    Full:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Finds a row of <RowsAbove>.
;; In: C = its number, from 0
;; Out: DE = its address
;; Keeps: AF, BC
.proc GetRowAbove
    LD HL,RowsAbove
    JP GetRow::WithBase
.endproc

;; What <MakeRows> does with some characters, for <FindKeyRoutine>.
RowRoutines:
    .byte 8
    KeyRoutine Control::ENTER, EndRows
    KeyRoutine NO_TEXT, EndEmptyRow
    KeyRoutine Control::FLASH, SkipColor
    KeyRoutine Control::BRIGHT, SkipColor
    KeyRoutine Control::INVERSE, SkipColor
    KeyRoutine Control::OVER, SkipColor
    KeyRoutine Control::INK, SkipColor
    KeyRoutine Control::PAPER, SkipColor

;; Makes the rows of a line, from the characters that <GetListedCharacter> gives. After 20 rows the rest is lost.
;; In: HL = three bytes before the rows; BC = the line's number
;; Out: A, C = how many rows there are; DE = the last one; carry = set
.proc MakeRows
    LD D,H
    LD E,L
    INC DE
    INC DE
    INC DE
    PUSH DE
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD [HL],1<<FIRST_ROW
    INC HL
    LD [HL],B
    INC HL
    LD [HL],C
    LD C,1                              ; C = the row, from 1; B = the column
    LD B,0
    Next:
    PUSH BC
    PUSH DE
    LD A,[EditorMode]
    CP CALCULATOR_MODE                  ; it lists nothing
    CALL NZ,GetListedCharacter
    POP DE
    POP BC
    JR C,HaveCharacter                  ; there is a character
    LD A,C
    CP 1
    LD A,Control::ENTER
    JR NZ,HaveCharacter
    LD A,B
    OR A
    LD A,NO_TEXT                        ; not even the first
    JR Z,HaveCharacter
    LD A,Control::ENTER
    HaveCharacter:
    LD HL,RowRoutines
    CALL FindKeyRoutine
    JR C,Done                           ; the line is at its end
    JR Z,Next
    PUSH AF                             ; not one of them
    LD A,COLUMNS-1
    CP B
    JR NC,Store
    LD A,1<<HAS_LINE|1<<GOES_ON
    CALL StartNextRow
    JR C,RowAdded
    POP AF
    LD A,Control::ENTER
    JR HaveCharacter
    RowAdded:
    CALL IndentRow
    Store:
    POP AF
    CALL StoreInRow
    JR Next
    Done:
    POP HL
    LD A,C
    RET Z                               ; always
    SCF
    RET
.endproc

;; Ends a row, and starts another after it.
;; In: A = the bits of <TextRow::FLAGS> to change; DE = the row; B = its column; C = its number
;; Out: DE, C = the new one; carry = clear if there are 20 already
.proc StartNextRow
    PUSH AF
    CALL ClearRowEnd
    POP AF
    XOR [HL]
    LD [HL],A
    LD A,C
    CP 20
    RET NC
    INC C
    LD HL,.sizeof(TextRow)
    ADD HL,DE
    EX DE,HL
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD [HL],0
    SCF
    RET
.endproc
