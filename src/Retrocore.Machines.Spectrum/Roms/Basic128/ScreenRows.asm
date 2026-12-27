; retrocore: style=strict

;; The rows on the screen, as the editor has them in <ScreenRows>, and how the program's lines get there.
;;
;; A line of the program is a run of rows, each a <TextRow>. The screen shows a part of the program's rows; the rest of
;; the line at its top is in <RowsAbove>, and that of the line at its bottom in <RowsBelow>. From there rows come in as
;; the screen scrolls, and when a buffer is empty it takes the line before or after from the program.

;; Lists the program with <EditedLine> on the screen, and puts the cursor in it, after <CharactersToCursor> characters.
;;
;; The line at the top stays, if the edited line can be seen then.
.proc ListAroundLine
    LD HL,ListingFlags
    RES LINE_REACHED,[HL]
    SET LOOKING_FOR_LINE,[HL]
    FromTop:
    LD HL,[EditedLine]
    LD A,H
    OR L
    JR NZ,LineSet
    LD [CharactersToCursor],HL

    ; Makes the rows above again, so many as there were.
    LineSet:
    LD A,[RowsAboveCount]
    PUSH AF
    LD HL,[LineAbove]                   ; the line from which <TakeRowBelow> goes on
    CALL GetLineBefore
    LD [LineBelow],HL
    CALL ClearRowsAbove
    CALL ClearRowsBelow
    POP AF
    NextAbove:
    OR A
    JR Z,AboveDone
    PUSH AF
    CALL TakeRowBelow
    EX DE,HL
    CALL PutRowAbove
    POP AF
    DEC A
    JR NextAbove

    ; Fills the rows of the screen.
    AboveDone:
    LD C,0
    CALL GetRow
    LD B,C
    LD A,[LastRow]
    LD C,A
    PUSH BC
    PUSH DE
    NextRow:
    CALL TakeRowBelow
    LD A,[ListingFlags]
    BIT LOOKING_FOR_LINE,A
    JR Z,Copy
    PUSH DE
    PUSH HL
    LD DE,TextRow::FLAGS
    ADD HL,DE
    BIT FIRST_ROW,[HL]
    JR Z,CopyRow
    INC HL                              ; HL = <TextRow::LINE>
    LD D,[HL]
    INC HL
    LD E,[HL]
    OR A
    LD HL,[EditedLine]
    SBC HL,DE
    JR NZ,CopyRow
    LD HL,ListingFlags
    SET LINE_REACHED,[HL]
    CopyRow:
    POP HL
    POP DE
    Copy:
    PUSH BC
    PUSH HL
    LD BC,.sizeof(TextRow)
    LDIR
    POP HL
    POP BC
    PUSH DE
    PUSH BC
    EX DE,HL
    LD HL,ListingFlags
    BIT LINE_REACHED,[HL]
    JR Z,RowDone

    ; This row is the line's, and the cursor's row wasn't found before it. Counts the characters up to the cursor.
    LD B,0
    NextCharacter:
    LD HL,[CharactersToCursor]
    LD A,H
    OR L
    JR Z,AtCharacter
    PUSH HL
    CALL FindPlaceRight                 ; to the next character of the row
    POP HL
    JR NC,SetPlace                      ; the row has no more
    DEC HL
    INC B
    LD [CharactersToCursor],HL
    JR NextCharacter
    AtCharacter:
    CALL FindPlaceRight
    CALL NC,FindPlaceLeft               ; or after the last one
    LD HL,ListingFlags
    LD [HL],0                           ; found: the search is over
    SetPlace:
    LD A,B
    POP BC
    PUSH BC
    LD C,B
    LD B,A
    CALL SetCursor
    RowDone:
    POP BC
    POP DE
    LD A,C
    INC B
    CP B
    JR NC,NextRow
    LD A,[ListingFlags]
    BIT LOOKING_FOR_LINE,A
    JR Z,Shown
    BIT LINE_REACHED,A
    JR NZ,Shown

    ; The line wasn't reached: lists again from it, or for line 0 from the program's start.
    LD HL,[EditedLine]
    LD A,H
    OR L
    JR Z,FromStart
    LD [LineAbove],HL
    CALL ClearRowsAbove
    JR Again
    FromStart:
    LD [LineAbove],HL
    CALL GetLineAfter
    LD [EditedLine],HL
    Again:
    POP DE
    POP BC
    JP FromTop
    Shown:
    POP DE
    POP BC
    CP A
    ;; Prints rows on the screen. With zero clear it goes on to the cursor's place then.
    ;; In: B = the first one; C = the last one; zero = set to print only
    PrintRows:
    PUSH AF
    LD A,C
    LD C,B
    CALL GetRow
    EX DE,HL
    PrintNext:
    PUSH AF
    CALL PrintRow
    POP AF
    LD DE,.sizeof(TextRow)
    ADD HL,DE
    INC C
    CP C
    JR NC,PrintNext
    POP AF
    RET Z
    CALL GetCursor
    ToCursor:
    CALL GoRight
    LD HL,[CharactersToCursor]
    DEC HL
    LD A,H
    OR L
    LD [CharactersToCursor],HL
    JR NZ,ToCursor
    JP SetCursor
.endproc

;; Does nothing, and isn't used.
.proc ReturnOnly
    RET
.endproc

;; Clears the rows on the screen, but not in <ScreenRows>.
.proc ClearRows
    LD B,0
    LD A,[LastRow]
    LD D,A
    JP ClearLines
.endproc

;; Scrolls the screen up by a row, with one from below.
;; Out: carry = clear if <RowsAbove> has no room for the row that goes, and then nothing moves
.proc ScrollUp
    LD B,0
    PUSH HL
    LD C,B
    CALL GetRow
    CALL PutRowAbove
    POP HL
    RET NC
    CALL TakeRowBelow
    ;; Moves up the rows after one, in its place.
    ;; In: B = the row; DE = its address; HL = the row that comes in at the bottom
    TakeOut:
    PUSH BC
    PUSH HL
    LD HL,.sizeof(TextRow)
    ADD HL,DE
    LD A,[LastRow]
    LD C,A
    CP B
    JR Z,RowsMoved
    PUSH BC
    NextRow:
    PUSH BC
    LD BC,.sizeof(TextRow)
    LDIR
    POP BC
    LD A,C
    INC B
    CP B
    JR NZ,NextRow
    POP BC
    RowsMoved:
    POP HL
    CALL ScrollScreenUp                 ; on the screen too
    LD BC,.sizeof(TextRow)
    LDIR
    SCF
    POP BC
    RET
.endproc

;; Scrolls the screen down by a row, with one from above.
;; Out: carry = clear if there is none, or no room below for the last row
.proc ScrollDown
    LD B,0
    CALL TakeRowAbove
    RET NC
    ;; Moves down the rows from one on, and puts another in its place.
    ;; In: B = the row; HL = the one that comes in
    ;; Out: carry = clear if there is no room for the last one below
    PutIn:
    PUSH BC
    PUSH HL
    LD A,[LastRow]
    LD C,A
    CALL GetRow
    CALL PutRowBelow
    JR NC,Full
    DEC DE
    LD HL,.sizeof(TextRow)
    ADD HL,DE
    EX DE,HL                            ; DE = the end of the last row, HL = that of the row before it
    PUSH BC
    LD A,B
    CP C
    JR Z,RowsMoved
    NextRow:
    PUSH BC
    LD BC,.sizeof(TextRow)
    LDDR
    POP BC
    LD A,B
    DEC C
    CP C
    JR C,NextRow
    RowsMoved:
    EX DE,HL
    INC DE
    POP BC
    POP HL
    CALL ScrollScreenDown               ; on the screen too
    LD BC,.sizeof(TextRow)
    LDIR
    SCF
    POP BC
    RET
    Full:
    POP HL
    POP BC
    RET
.endproc

;; Puts a character in a row, and moves the ones after it on.
;; In: A = the character; B = its column; DE = the row
;; Out: A = the character that has gone out at the end; zero = set if it is 0, for none; HL = the row's <TextRow::FLAGS>
.proc PutInRow
    PUSH DE
    LD H,0
    LD L,B
    ADD HL,DE
    LD D,A
    LD A,B
    Next:
    LD E,[HL]
    LD [HL],D
    LD D,E
    INC HL
    INC A
    CP COLUMNS
    JR C,Next
    LD A,E
    CP 0
    POP DE
    RET
.endproc

;; Takes a character out of a row, and moves the ones after it back.
;; In: A = the character that comes in at the end; B = the column; DE = the row
;; Out: A = the character that was there; zero = set if it is 0, for none; HL = the row's <TextRow::FLAGS>
.proc TakeFromRow
    PUSH DE
    LD HL,TextRow::FLAGS
    ADD HL,DE
    PUSH HL
    LD D,A
    LD A,COLUMNS-1
    JR Back
    Next:
    LD E,[HL]
    LD [HL],D
    LD D,E
    CP B
    JR Z,Done
    DEC A
    Back:
    DEC HL
    JR Next
    Done:
    LD A,E
    CP 0
    POP HL
    POP DE
    RET
.endproc
