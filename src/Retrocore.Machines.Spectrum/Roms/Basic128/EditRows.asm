; retrocore: style=strict

;; Putting characters in the line and taking them out, with the rows that come and go for it.

;; Finds a place for the cursor in a row, from a column on to the right: a character, or the place after the last one.
;; In: DE = the row; B = the column
;; Out: B = the place; HL = its address; carry = clear if there is none
.proc FindPlaceRight
    LD H,0
    LD L,B
    ADD HL,DE
    LD A,[HL]
    CP 0
    SCF
    RET NZ                              ; a character is there
    LD A,B
    OR A
    JR Z,ToRight
    PUSH HL
    DEC HL
    LD A,[HL]
    CP 0
    SCF
    POP HL
    RET NZ                              ; there is one before it
    Next:
    LD A,[HL]
    CP 0
    SCF
    RET NZ
    ToRight:
    INC HL
    INC B
    LD A,B
    CP COLUMNS-1
    JR C,Next
    RET
.endproc

;; Finds a place for the cursor in a row, from a column on to the left.
;; In: DE = the row; B = the column
;; Out: B = the place; carry = clear if there is none
.proc FindPlaceLeft
    LD H,0
    LD L,B
    ADD HL,DE
    LD A,[HL]
    CP 0
    SCF
    RET NZ                              ; a character is there
    Next:
    LD A,[HL]
    CP 0
    JR NZ,AfterCharacter
    LD A,B
    OR A
    RET Z
    DEC HL
    DEC B
    JR Next
    AfterCharacter:
    INC B
    SCF
    RET
.endproc

;; Gets a character of a row. It isn't used.
;; In: DE = the row; B = the column
;; Out: A = the character; HL = its address
.proc GetColumn
    LD H,0
    LD L,B
    ADD HL,DE
    LD A,[HL]
    RET
.endproc

;; Puts a character in the line. What goes out of a row at its end goes in the next one.
;;
;; If a new row is needed on the screen and there is no room for it, the stack has a word more, and it doesn't get back.
;; In: A = the character; C = the row; B = the column
;; Out: carry = set if it is in, and nothing went to the rows below the screen; clear if it did, or if the line is full
;; Keeps: BC
.proc InsertInLine
    LD HL,EditorFlags
    OR A
    BIT LINE_FULL,[HL]
    RET NZ
    PUSH BC
    PUSH AF
    CALL GetRow
    POP AF
    NextRow:
    CALL PutInRow
    PUSH AF
    EX DE,HL
    CALL PrintRow
    EX DE,HL
    POP AF
    CCF
    JR Z,Done                           ; nothing has gone out of the row
    PUSH AF
    LD B,0
    INC C
    LD A,[LastRow]
    CP C
    JR C,Below                          ; the next row is below the screen
    LD A,[HL]
    LD E,A
    AND ~(1<<LAST_ROW|$20) & $FF
    CP [HL]                             ; zero = clear if this was the line's last row
    LD [HL],A
    LD A,E
    SET GOES_ON,[HL]
    PUSH AF
    CALL GetRow
    POP AF
    JR Z,HasNext
    RES FIRST_ROW,A
    CALL AddLineRow::WithFlags
    JR NC,Done
    CALL IndentRow
    POP AF
    JR NextRow
    HasNext:
    CALL FindPlaceRight
    POP AF
    JR NextRow
    Below:
    POP AF
    CALL PutCharacterBelow
    Done:
    POP BC
    RET
.endproc

;; Puts in an empty row, for a new line.
;; In: C = the row
;; Out: carry = clear if there is no room for it
.proc AddLineRow
    CALL GetRow
    LD A,1<<LAST_ROW|1<<FIRST_ROW
    ;; Puts in an empty row.
    ;; In: A = its <TextRow::FLAGS>; C = the row
    ;; Out: carry = clear if there is no room for it
    ;; Keeps: BC, DE
    WithFlags:
    PUSH BC
    PUSH DE
    LD B,C
    LD HL,EmptyRow
    LD C,A
    PUSH BC
    CALL ScrollDown::PutIn
    POP BC
    LD A,C
    JR NC,Done
    LD C,B
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD [HL],A
    SCF
    Done:
    POP DE
    POP BC
    RET
.endproc

;; An empty <TextRow>.
EmptyRow:
    .res COLUMNS,0
    .byte 1<<LAST_ROW|1<<FIRST_ROW
    .word 0

;; Takes a character out of the line. Each row gets the first character of the next one at its end, and a row that is
;; left empty goes away.
;; In: C = the row; B = the column
;; Out: carry = set
;; Keeps: BC
.proc DeleteFromLine
    PUSH BC
    CALL GetRow

    ; Finds the line's last row on the screen.
    PUSH BC
    FindEnd:
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT GOES_ON,[HL]
    LD A,0
    JR Z,HaveEnd
    INC C
    LD HL,.sizeof(TextRow)
    ADD HL,DE
    EX DE,HL
    LD A,[LastRow]
    CP C
    JR NC,FindEnd

    ; The line goes on below the screen, where a character comes from.
    DEC C
    CALL TakeCharacterBelow

    ; Goes back up to the cursor's row, with the character that goes to the next row above in A.
    HaveEnd:
    POP HL
    NextRow:
    PUSH HL
    CALL GetRow
    POP HL
    LD B,A
    LD A,C
    CP L                                ; L = the cursor's row
    LD A,B
    PUSH AF
    JR NZ,NotCursorRow
    LD B,H
    JR HaveColumn
    NotCursorRow:
    PUSH AF
    PUSH HL
    LD B,0
    CALL FindPlaceRight
    POP HL
    POP AF
    HaveColumn:
    PUSH HL
    LD HL,DeletingFlags
    SET AT_CURSOR,[HL]
    JR Z,FlagSet
    RES AT_CURSOR,[HL]
    FlagSet:
    CALL TakeFromRow
    PUSH AF
    PUSH BC
    PUSH DE
    LD HL,DeletingFlags
    BIT AT_CURSOR,[HL]
    JR NZ,Print
    LD B,0
    CALL FindToRight
    JR C,Print                          ; the row still has something
    CALL DeleteRow
    POP DE
    POP BC
    JR RowDone
    Print:
    POP HL                              ; HL = the row
    POP BC
    CALL PrintRow
    RowDone:
    POP AF
    DEC C
    LD B,A
    POP HL
    POP AF
    LD A,B
    JP NZ,NextRow
    SCF
    POP BC
    RET
.endproc

;; Takes an empty row away. The one before it becomes the line's last one, if this was.
;; In: C = the row; DE = its address
;; Out: carry = set
.proc DeleteRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD A,[HL]
    BIT FIRST_ROW,[HL]
    JR NZ,MoveUp
    PUSH AF
    PUSH BC
    LD A,C
    OR A
    JR NZ,RowBefore

    ; The row before is the last one above the screen.
    PUSH BC
    LD HL,[LineAbove]
    CALL GetLineBefore
    LD [LineAbove],HL
    LD A,[RowsAboveCount]
    LD C,A
    DEC C
    CALL GetRowAbove
    POP BC
    JR HaveRowBefore
    RowBefore:
    DEC C
    CALL GetRow
    HaveRowBefore:
    POP BC
    POP AF
    LD HL,TextRow::FLAGS
    ADD HL,DE
    RES GOES_ON,[HL]
    OR [HL]
    LD [HL],A
    MoveUp:
    LD B,C
    CALL GetRow
    CALL TakeRowBelow
    JP ScrollUp::TakeOut
.endproc

;; The key <EditorKey::DELETE_WORD>: takes out this word up to the cursor, or the one before it.
.proc DeleteWordKey
    CALL StartDeleting
    Spaces:
    PUSH HL
    CALL IsAtLineStart
    JR Z,Done
    CALL GoLeft
    POP HL
    JR NC,Show
    CALL GetCharacterAt
    PUSH AF
    PUSH HL
    CALL DeleteFromLine
    POP HL
    POP AF
    CP ' '
    JR Z,Spaces
    Letters:
    PUSH HL
    CALL IsAtLineStart
    JR Z,Done
    CALL GoLeft
    POP HL
    JR NC,Show
    CALL GetCharacterAt
    CP ' '
    JR Z,PastSpace
    PUSH HL
    CALL DeleteFromLine
    POP HL
    JR Letters
    PastSpace:
    PUSH HL
    CALL GoRight                        ; back to where the word was
    Done:
    POP HL
    ;; Shows the rows, after they have changed unseen.
    ;; In: C = the cursor's row; B = its column
    Show:
    LD A,B
    PUSH AF
    PUSH HL
    LD HL,ListingFlags
    RES NOTHING_SHOWN,[HL]
    LD A,[LastRow]
    PUSH BC
    LD B,0
    LD C,A
    CP A                                ; zero = set: only prints
    CALL ListAroundLine::PrintRows
    POP BC
    LD HL,EditorFlags
    SET LINE_CHANGED,[HL]
    POP HL
    CALL ShowNewCursor
    POP AF
    RET
.endproc

;; The key <EditorKey::DELETE_NEXT_WORD>: takes out the rest of this word, and the spaces after it.
.proc DeleteNextWordKey
    CALL StartDeleting
    Letters:
    PUSH HL
    CALL GetCharacterAt
    POP HL
    CP 0
    SCF
    JR Z,DeleteWordKey::Show
    PUSH AF
    PUSH HL
    CALL DeleteFromLine
    POP HL
    POP AF
    CP ' '
    JR NZ,Letters
    Spaces:
    CALL GetCharacterAt
    CP ' '
    SCF
    JR NZ,DeleteWordKey::Show
    PUSH HL
    CALL DeleteFromLine
    POP HL
    JR Spaces
.endproc

;; The key <EditorKey::DELETE_TO_START>: takes out the line before the cursor.
.proc DeleteToStartKey
    CALL StartDeleting
    NextRow:
    PUSH HL
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT FIRST_ROW,[HL]
    JR NZ,InFirstRow
    CALL GoLeft
    JR NC,Done
    CALL DeleteFromLine
    POP HL
    JR NextRow

    ; This is the line's first row.
    PUSH HL                             ; not used
    InFirstRow:
    LD A,B
    CP 0
    JR Z,Done
    DEC B
    CALL GetCharacterAt
    INC B
    CP 0
    JR Z,Done
    DEC B
    CALL DeleteFromLine
    JR InFirstRow
    Done:
    POP HL
    Finish:
    SCF
    JP DeleteWordKey::Show
.endproc

;; The key <EditorKey::DELETE_TO_END>: takes out the line from the cursor on.
.proc DeleteToEndKey
    CALL StartDeleting
    Next:
    CALL GetCharacterAt
    CP 0
    SCF
    JR Z,DeleteToStartKey::Finish
    PUSH HL
    CALL DeleteFromLine
    POP HL
    JR Next
.endproc

;; Starts a key that takes out more than one character: the rows aren't shown meanwhile.
;; Out: C = the cursor's row; B = its column
.proc StartDeleting
    LD HL,EditorFlags
    RES LINE_FULL,[HL]
    CALL TakeCursorAway
    LD HL,ListingFlags
    SET NOTHING_SHOWN,[HL]
    LD HL,ScrollDownRow
    RET
.endproc

;; Tests whether the cursor is at the line's first character.
;; In: C = the row; B = the column
;; Out: zero = set if it is
.proc IsAtLineStart
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT FIRST_ROW,[HL]
    JR Z,No
    LD A,B
    CP 0
    JR Z,Yes
    DEC B
    CALL GetCharacterAt
    INC B
    CP 0
    JR Z,Yes
    No:
    LD A,1
    OR A
    RET
    Yes:
    XOR A
    RET
.endproc

;; Finds a row of <ScreenRows>.
;; In: C = the row
;; Out: DE = its address
;; Keeps: AF, BC
.proc GetRow
    LD HL,ScreenRows
    ;; Finds a row.
    ;; In: C = its number; HL = the first one's address
    ;; Out: DE = its address
    ;; Keeps: AF, BC
    WithBase:
    PUSH AF
    LD A,C
    LD DE,.sizeof(TextRow)
    Next:
    OR A
    JR Z,Found
    ADD HL,DE
    DEC A
    JR Next
    Found:
    EX DE,HL
    POP AF
    RET
.endproc

;; Finds a character's place. It isn't used.
;; In: C = the row; B = the column
;; Out: HL = its address
;; Keeps: DE
.proc GetPlace
    PUSH DE
    CALL GetRow
    LD H,0
    LD L,B
    ADD HL,DE
    POP DE
    RET
.endproc
