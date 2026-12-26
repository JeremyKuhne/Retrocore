; retrocore: style=strict

;; How a line is read from its rows, wherever they are.

;; Reads the next character of the line that is being entered, from the rows above the screen, on it, and below it.
;; Out: A = the character, or <Control::ENTER> at the end
.proc ReadLineCharacter
    LD HL,ReadingFrom
    BIT BEFORE_CURSOR,[HL]
    JR Z,CursorPassed
    LD HL,[CharactersToCursor]
    INC HL
    LD [CharactersToCursor],HL
    CursorPassed:
    LD HL,ReadingFrom
    LD A,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD C,[HL]
    PUSH HL
    AND %1111
    LD HL,ReadingRoutines
    CALL FindKeyRoutine                 ; it gives the next `FROM_` number in L
    LD E,L
    POP HL
    JR Z,HaveCharacter
    LD A,$0D                            ; <FROM_END>
    HaveCharacter:
    LD [HL],C
    DEC HL
    LD [HL],B
    DEC HL
    PUSH AF
    LD A,[HL]
    AND %11110000
    OR E
    LD [HL],A
    POP AF
    RET
.endproc

;; The routines for <ReadingFrom>, for <FindKeyRoutine>.
ReadingRoutines:
    .byte 3
    KeyRoutine FROM_SCREEN, ReadRowsAbove::OnScreen
    KeyRoutine FROM_BELOW, ReadRowsAbove::Below
    KeyRoutine FROM_ABOVE, ReadRowsAbove

;; Reads a character from the rows above the screen, or goes on with those on it.
;; In: C = the row; B = the column
;; Out: A = the character; C, B = the next one's place; L = where to go on; carry = set
.proc ReadRowsAbove
    CALL GetRowAbove
    NextColumn:
    CALL ReadColumn
    JR NC,NextRow
    CP 0                                ; a column without a character
    JR Z,NextColumn
    LD L,FROM_ABOVE
    RET
    NextRow:
    INC C
    LD B,0
    LD HL,[RowsAboveCount]              ; meant to be its address, not its value
    LD A,C
    CP [HL]                             ; so this is any byte
    JR C,ReadRowsAbove
    LD B,0
    LD C,0
    ;; Reads a character from the rows on the screen, or goes on with those below it.
    OnScreen:
    PUSH HL
    LD HL,CursorRow
    LD A,[HL]
    CP C
    JR NZ,CursorTested
    INC HL
    LD A,[HL]
    CP B
    JR NZ,CursorTested
    LD HL,ReadingFrom
    RES BEFORE_CURSOR,[HL]
    CursorTested:
    POP HL
    NextScreenColumn:
    CALL GetRow
    CALL ReadColumn
    JR NC,NextScreenRow
    CP 0
    JR Z,OnScreen
    LD L,FROM_SCREEN
    RET
    NextScreenRow:
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT LAST_ROW,[HL]
    JR Z,NotLast
    LD L,FROM_END
    LD A,Control::ENTER
    RET
    NotLast:
    LD HL,LastReadRow
    INC C
    LD A,[HL]
    CP C
    LD B,0
    JR NC,NextScreenColumn
    LD B,0
    LD C,1
    ;; Reads a character from the rows below the screen.
    Below:
    CALL GetRowBelow
    NextColumnBelow:
    CALL ReadColumn
    JR NC,NextRowBelow
    CP 0
    JR Z,NextColumnBelow
    LD L,FROM_BELOW
    RET
    NextRowBelow:
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT LAST_ROW,[HL]
    JR NZ,AtEnd
    INC C
    LD B,0
    LD A,[RowsBelowCount]
    CP C
    JR NC,Below
    AtEnd:
    LD L,FROM_END
    LD A,Control::ENTER
    RET
.endproc

;; Reads a character of a row.
;; In: DE = the row; B = the column
;; Out: A = the character, or 0 for none; B = the next column; carry = clear after the last one
.proc ReadColumn
    LD A,COLUMNS-1
    CP B
    CCF
    RET NC
    LD L,B
    LD H,0
    ADD HL,DE
    LD A,[HL]
    INC B
    SCF
    RET
.endproc

;; The value of <LastRow> for the upper screen, after its count.
UpperLastRow:
    .byte 1
    .byte 20

;; The same for the lower screen.
LowerLastRow:
    .byte 1
    .byte 1

;; Sets the number of the rows for the upper screen.
.proc SetUpperRows
    LD HL,ScreenFlags
    RES LOWER_SCREEN,[HL]
    LD HL,UpperLastRow
    LD DE,LastRow
    JP CopyCounted
.endproc

;; Sets the number of the rows for the lower screen.
.proc SetLowerRows
    LD HL,ScreenFlags
    SET LOWER_SCREEN,[HL]
    LD BC,0
    CALL MoveTo
    LD HL,LowerLastRow
    LD DE,LastRow
    JP CopyCounted
.endproc
