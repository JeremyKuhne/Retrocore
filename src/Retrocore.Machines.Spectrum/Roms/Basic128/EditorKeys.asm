; retrocore: style=strict

;; What each key does in the editor.
;;
;; The routines get the cursor's place as C = the row, B = the column and A = the column that it keeps to when it goes
;; up and down. They give it back in the same way, with carry clear if they could do nothing.

;; Puts a character in the line at the cursor.
;; In: A = the character
.proc TypeKey
    LD HL,EditorFlags
    OR A
    OR A
    BIT LINE_FULL,[HL]
    JP NZ,ShowOldCursor
    RES ROWS_FIXED,[HL]
    SET LINE_CHANGED,[HL]
    PUSH HL
    PUSH AF
    CALL TakeCursorAway
    POP AF
    PUSH AF
    CALL InsertInLine
    POP AF
    LD A,B
    CALL GoRight
    POP HL
    SET ROWS_FIXED,[HL]
    JP NC,ShowOldCursor
    LD A,B
    JP C,ShowNewCursor                  ; always
    JP ShowOldCursor
.endproc

;; The key <EditorKey::DELETE_RIGHT>: takes out the character at the cursor.
.proc DeleteRightKey
    LD HL,EditorFlags
    SET LINE_CHANGED,[HL]
    CALL TakeCursorAway
    CALL DeleteFromLine
    SCF
    LD A,B
    JP ShowNewCursor
.endproc

;; The key <Key::DELETE>: takes out the character before the cursor.
.proc DeleteKey
    LD HL,EditorFlags
    RES LINE_FULL,[HL]
    SET LINE_CHANGED,[HL]
    CALL TakeCursorAway
    CALL GoLeft
    CCF
    JP C,ShowOldCursor
    CALL DeleteFromLine
    SCF
    LD A,B
    JP ShowNewCursor
.endproc

;; The key <Key::ENTER>: enters the line, if it was changed, and goes to a new row after it.
.proc EnterKey
    CALL TakeCursorAway
    PUSH AF
    CALL GetRow
    PUSH BC
    LD B,0
    CALL FindPlaceRight
    POP BC
    JR C,NotEmpty                       ; the row has characters
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD A,[HL]
    CPL
    AND 1<<LAST_ROW|1<<FIRST_ROW
    JR Z,EmptyLine                      ; an empty line
    NotEmpty:
    LD A,[EditorFlags]
    BIT LINE_CHANGED,A
    JR Z,NewRow
    CALL EnterLine
    JR NC,Error                         ; there is an error in it
    NewRow:
    CALL GoToLineEnd
    CALL GoRight
    CALL AddLineRow                     ; an empty row for a new line
    LD B,0
    POP AF
    SCF
    JP ShowNewCursor
    EmptyLine:
    POP AF
    SCF
    JP ShowOldCursor
    Error:
    POP AF
    JP ShowOldCursor
.endproc

;; The key <EditorKey::FIRST_LINE>: goes to the program's first line.
.proc FirstLineKey
    LD A,[EditorMode]
    CP CALCULATOR_MODE
    RET Z
    CALL TakeCursorAway
    LD HL,0
    CALL UseBasicStack
    CallBasic Basic48::FindLine
    CallBasic Basic48::GetLineNumber
    CALL UseEditorStack
    LD [EditedLine],DE
    LD A,CURSOR_COLORS
    CALL SetCursorColors
    CALL ListAroundLine
    SCF
    JP ShowOldCursor
.endproc

;; The key <EditorKey::LAST_LINE>: goes to the program's last line.
.proc LastLineKey
    LD A,[EditorMode]
    CP CALCULATOR_MODE
    RET Z
    CALL TakeCursorAway
    LD HL,LAST_LINE_NUMBER
    CALL UseBasicStack
    CallBasic Basic48::FindLine
    EX DE,HL
    CallBasic Basic48::GetLineNumber
    CALL UseEditorStack
    LD [EditedLine],DE
    LD A,CURSOR_COLORS
    CALL SetCursorColors
    CALL ListAroundLine
    SCF
    JP ShowOldCursor
.endproc

;; The key <EditorKey::PREVIOUS_WORD>.
.proc PreviousWordKey
    CALL TakeCursorAway
    CALL GoToPreviousWord
    JP NC,ShowOldCursor
    LD A,B
    JP ShowNewCursor
.endproc

;; The key <EditorKey::NEXT_WORD>.
.proc NextWordKey
    CALL TakeCursorAway
    CALL GoToNextWord
    JR NC,ShowOldCursor
    LD A,B
    JR ShowNewCursor
.endproc

;; Gets the cursor's place, and takes it off the screen.
;; Out: C = its row; B = its column; A = the column it keeps to
.proc TakeCursorAway
    CALL GetCursor
    JP HideCursor
.endproc

;; Shows the cursor where it was.
;; Keeps: carry
.proc ShowOldCursor
    CALL GetCursor
    JP ShowCursor
.endproc

;; Shows the cursor in a new place.
;; In: C = its row; B = its column; A = the column it keeps to
;; Keeps: AF, BC
.proc ShowNewCursor
    CALL SetCursor
    PUSH AF
    PUSH BC
    LD A,CURSOR_COLORS
    CALL SetCursorColors
    POP BC
    POP AF
    JP ShowCursor
.endproc

;; Gets the cursor's place.
;; Out: C = its row; B = its column; A = the column it keeps to
;; Keeps: carry
.proc GetCursor
    LD HL,CursorRow
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,[HL]
    INC HL
    RET
.endproc

;; Sets the cursor's place.
;; In: C = its row; B = its column; A = the column it keeps to
;; Keeps: AF, BC, DE
.proc SetCursor
    LD HL,CursorRow
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],A
    RET
.endproc

;; Gets a character of the screen.
;; In: C = the row; B = the column
;; Out: A = the character; DE = the row's address
.proc GetCharacterAt
    PUSH HL
    CALL GetRow
    LD H,0
    LD L,B
    ADD HL,DE
    LD A,[HL]
    POP HL
    RET
.endproc

;; The key <EditorKey::TEN_DOWN>: goes down ten rows.
.proc TenDownKey
    CALL TakeCursorAway
    LD E,A
    LD D,10
    Next:
    PUSH DE
    CALL GoDown
    POP DE
    JR NC,ShowOldCursor                 ; the program's end
    LD A,E
    CALL SetCursor
    LD B,E
    CALL FindRightOrLeft
    JR NC,GoBack                        ; only empty rows followed
    DEC D
    JR NZ,Next
    LD A,E
    JR C,ShowNewCursor
    GoBack:
    PUSH DE
    CALL GoUp
    POP DE
    LD B,E
    CALL FindRightOrLeft
    LD A,E
    OR A
    JR ShowNewCursor
.endproc

;; The key <EditorKey::TEN_UP>: goes up ten rows.
.proc TenUpKey
    CALL TakeCursorAway
    LD E,A
    LD D,10
    Next:
    PUSH DE
    CALL GoUp
    POP DE
    JR NC,ShowOldCursor
    LD A,E
    CALL SetCursor
    LD B,E
    CALL FindLeftOrRight
    JR NC,GoBack
    DEC D
    JR NZ,Next
    LD A,E
    JP C,ShowNewCursor
    GoBack:
    PUSH AF
    CALL GoDown
    LD B,0
    CALL FindToRight
    POP AF
    JP ShowNewCursor
.endproc

;; The key <EditorKey::LINE_END>: goes to the line's end.
.proc LineEndKey
    CALL TakeCursorAway
    CALL GoToLineEnd
    JP NC,ShowOldCursor
    LD A,B
    JP ShowNewCursor
.endproc

;; The key <EditorKey::LINE_START>: goes to the line's start.
.proc LineStartKey
    CALL TakeCursorAway
    CALL GoToLineStart128
    JP NC,ShowOldCursor
    LD A,B
    JP ShowNewCursor
.endproc

;; The key <Key::UP>: goes to the row above.
.proc UpKey
    CALL TakeCursorAway
    LD E,A
    PUSH DE
    CALL GoUp
    POP DE
    JP NC,ShowOldCursor
    LD B,E
    CALL FindLeftOrRight
    LD A,E
    JP C,ShowNewCursor
    PUSH AF
    CALL GoDown
    LD B,0
    CALL FindRightOrLeft
    POP AF
    JP ShowNewCursor
.endproc

;; The key <Key::DOWN>: goes to the row below.
.proc DownKey
    CALL TakeCursorAway
    LD E,A
    PUSH DE
    CALL GoDown
    POP DE
    JP NC,ShowOldCursor
    LD B,E
    CALL FindLeftOrRight
    LD A,E
    JP C,ShowNewCursor
    PUSH DE
    CALL GoUp
    POP DE
    LD B,E
    CALL FindRightOrLeft
    LD A,E
    OR A
    JP ShowNewCursor
.endproc

;; The key <Key::LEFT>: goes to the character before.
.proc LeftKey
    CALL TakeCursorAway
    CALL GoLeft
    JP C,ShowNewCursor
    JP ShowOldCursor
.endproc

;; The key <Key::RIGHT>: goes to the character after.
.proc RightKey
    CALL TakeCursorAway
    CALL GoRight
    JP C,ShowNewCursor

    ; The program ends here: goes to the end of the row above.
    PUSH AF
    CALL GoUp
    LD B,COLUMNS-1
    CALL FindToLeft
    POP AF
    JP ShowNewCursor
.endproc

;; Finds a place for the cursor in a row: from a column on to the right, or else to the left.
;; In: C = the row; B = the column
;; Out: B = the place; carry = clear if the row is empty
;; Keeps: DE
.proc FindRightOrLeft
    PUSH DE
    CALL FindToRight
    CALL NC,FindToLeft
    POP DE
    RET
.endproc

;; Finds a place for the cursor in a row: from a column on to the left, or else to the right.
;; In: C = the row; B = the column
;; Out: B = the place; carry = clear if the row is empty
;; Keeps: DE
.proc FindLeftOrRight
    PUSH DE
    CALL FindToLeft
    CALL NC,FindToRight
    POP DE
    RET
.endproc

;; Goes to the row above, and scrolls if it has to. An empty row that is left goes away.
;; In: C = the row
;; Out: C = the new one; carry = clear if there is none, or the line has an error
.proc GoUp
    CALL LeaveRowUp
    JR NC,Done
    PUSH BC
    CALL GetRow
    LD B,0
    CALL FindPlaceRight
    CALL NC,DeleteRow                   ; an empty one
    POP BC
    LD HL,ScrollDownRow
    LD A,[HL]
    CP C
    JR C,Up                             ; the screen doesn't scroll yet
    PUSH BC
    CALL ScrollDown
    POP BC
    RET C                               ; the rows have moved instead
    LD A,C
    OR A
    RET Z                               ; at the top
    Up:
    DEC C
    SCF
    Done:
    RET
.endproc

;; Goes to the row below, and scrolls if it has to. An empty row that is left goes away.
;; In: C = the row
;; Out: C = the new one; carry = clear if there is none, or the line has an error
.proc GoDown
    PUSH BC
    CALL GetRow
    LD B,0
    CALL FindPlaceRight
    POP BC
    JR C,NotEmpty
    JP DeleteRow                        ; the next one comes to its place
    NotEmpty:
    CALL LeaveRowDown
    JR NC,Done
    LD HL,ScrollDownRow
    INC HL
    LD A,C
    CP [HL]
    JR C,Down                           ; the screen doesn't scroll yet
    PUSH BC
    PUSH HL
    CALL ScrollUp
    POP HL
    POP BC
    RET C                               ; the rows have moved instead
    INC HL
    LD A,[HL]
    CP C
    RET Z                               ; at the bottom
    Down:
    INC C
    SCF
    Done:
    RET
.endproc

;; Goes to the character before.
;; In: C = the row; B = the column; A = the column to give back if the row above has no place
;; Out: C, B = the same for the new place; A = the column; carry = clear if there is none
.proc GoLeft
    LD D,A
    DEC B
    JP M,RowAbove
    LD E,B
    CALL FindToLeft
    LD A,E
    RET C
    RowAbove:
    PUSH DE
    CALL GoUp
    POP DE
    LD A,E
    RET NC
    LD B,COLUMNS-1
    CALL FindToLeft
    LD A,B
    RET C
    LD A,D
    LD B,0
    RET
.endproc

;; Goes to the character after. While the line is typed, and the row is full, it goes on in a new one.
;; In: C = the row; B = the column
;; Out: C, B = the same for the new place; A = the column; carry = clear if there is none
.proc GoRight
    LD D,A
    INC B
    LD A,COLUMNS-1
    CP B
    JR C,RowBelow
    LD E,B
    CALL FindToRight
    LD A,E
    RET C
    RowBelow:
    DEC B
    PUSH BC
    PUSH HL
    LD HL,EditorFlags
    BIT ROWS_FIXED,[HL]
    JR NZ,HasNext
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    LD A,[HL]
    BIT GOES_ON,A
    JR NZ,HasNext

    ; The row is the line's last one, and full: another is put in after it.
    SET GOES_ON,[HL]
    RES LAST_ROW,[HL]
    LD HL,.sizeof(TextRow)
    ADD HL,DE
    EX DE,HL
    POP HL
    POP BC
    PUSH AF
    CALL GoDown
    POP AF
    CALL GetRow
    LD HL,.sizeof(TextRow)
    ADD HL,DE
    EX DE,HL
    RES FIRST_ROW,A
    SET LAST_ROW,A
    CALL AddLineRow::WithFlags
    CALL IndentRow
    LD A,B
    SCF
    RET
    HasNext:
    POP HL
    POP BC
    PUSH DE
    CALL GoDown
    POP DE
    LD A,B
    RET NC
    LD B,0
    CALL FindToRight
    LD A,B
    RET C
    LD A,E
    LD B,0
    RET
.endproc

;; Finds a place for the cursor from a column on to the right, as <FindPlaceRight> does.
;; In: C = the row; B = the column
;; Out: B = the place; carry = clear if there is none
;; Keeps: DE, HL
.proc FindToRight
    PUSH DE
    PUSH HL
    CALL GetRow
    CALL FindPlaceRight
    JP GoToLineEnd::Done
.endproc

;; Finds a place for the cursor from a column on to the left, as <FindPlaceLeft> does.
;; In: C = the row; B = the column
;; Out: B = the place; carry = clear if there is none
;; Keeps: DE, HL
.proc FindToLeft
    PUSH DE
    PUSH HL
    CALL GetRow
    CALL FindPlaceLeft
    JP GoToLineEnd::Done
.endproc

;; Goes to the start of this word or the one before.
;; In: C = the row; B = the column
;; Out: C, B = the same for the new place; carry = clear if there is none, or if nothing is before that
;; word
;; Keeps: DE, HL
.proc GoToPreviousWord
    PUSH DE
    PUSH HL
    Spaces:
    CALL GoLeft
    JR NC,Done
    CALL GetCharacterAt
    CP ' '
    JR Z,Spaces
    Letters:
    CALL GoLeft
    JR NC,Done
    CALL GetCharacterAt
    CP ' '
    JR NZ,Letters
    CALL GoRight                        ; from the space to the word
    Done:
    JR GoToLineEnd::Done
.endproc

;; Goes to the start of the next word.
;; In: C = the row; B = the column
;; Out: C, B = the same for the new place; carry = clear if there is none
;; Keeps: DE, HL
.proc GoToNextWord
    PUSH DE
    PUSH HL
    Letters:
    CALL GoRight
    JR NC,NoWord
    CALL GetCharacterAt
    CP ' '
    JR NZ,Letters
    Spaces:
    CALL GoRight
    JR NC,NoWord
    CALL FindPlaceRight
    JR NC,NoWord
    CALL GetCharacterAt
    CP ' '
    JR Z,Spaces
    SCF
    JR GoToLineEnd::Done
    NoWord:
    CALL NC,GoLeft
    OR A
    JR GoToLineEnd::Done
.endproc

;; Goes to the line's first character.
;; In: C = the row
;; Out: C, B = the new place; carry = clear if there is none
;; Keeps: DE, HL
.proc GoToLineStart128
    PUSH DE
    PUSH HL
    Next:
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT FIRST_ROW,[HL]
    JR NZ,HaveRow
    CALL GoUp
    JR C,Next
    JR GoToLineEnd::Done
    HaveRow:
    LD B,0
    CALL FindToRight
    JR GoToLineEnd::Done
.endproc

;; Goes to the end of the line.
;; In: C = the row
;; Out: C, B = the new place; carry = clear if there is none
;; Keeps: DE, HL
.proc GoToLineEnd
    PUSH DE
    PUSH HL
    Next:
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT LAST_ROW,[HL]
    JR NZ,HaveRow
    CALL GoDown
    JR C,Next
    JR Done
    HaveRow:
    LD B,COLUMNS-1
    CALL FindToLeft
    Done:
    POP HL
    POP DE
    RET
.endproc

;; Enters the line, if it was changed and the cursor leaves it down.
;; In: C = the row
;; Out: carry = clear if there is an error in it
.proc LeaveRowDown
    LD A,[EditorFlags]
    BIT LINE_CHANGED,A
    SCF
    RET Z
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT LAST_ROW,[HL]
    SCF
    RET Z
    JR EnterLine
.endproc

;; Enters the line, if it was changed and the cursor leaves it up.
;; In: C = the row
;; Out: carry = clear if there is an error in it
.proc LeaveRowUp
    LD A,[EditorFlags]
    BIT LINE_CHANGED,A
    SCF
    RET Z
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT FIRST_ROW,[HL]
    SCF
    RET Z
.endproc

;; Enters the line that the cursor is in: puts its text in <EditLine>, and lets `RunEditedLine` do the rest.
;;
;; If it runs, this doesn't come back: the report goes on in <ContinueEditor>. For an error in its syntax the cursor
;; goes there.
;; In: C = the row
;; Out: carry = clear if there is an error; C, B = the cursor's place, and A too if there is none
.proc EnterLine
    LD A,FROM_SCREEN
    FindStart:
    CALL GetRow
    LD HL,TextRow::FLAGS
    ADD HL,DE
    BIT FIRST_ROW,[HL]
    JR NZ,HaveStart
    DEC C
    JP P,FindStart
    LD C,0
    LD A,FROM_ABOVE                     ; it starts above the screen
    HaveStart:
    LD HL,ReadingFrom
    LD DE,ReadingStart
    OR 1<<BEFORE_CURSOR
    LD [HL],A
    LD [DE],A
    INC HL
    INC DE
    LD A,0                              ; its first column
    LD [HL],A
    LD [DE],A
    INC HL
    INC DE
    LD A,C
    LD [HL],A
    LD [DE],A
    LD HL,0
    LD [CharactersToCursor],HL
    CALL ResetProgramText
    CALL EnterRows
    PUSH IX
    CALL UseBasicStack
    .if MODEL = MODEL_PLUS3
    CallSyntax SyntaxRom::RunEditedLine
    CALL UseEditorStack
    EI
    .else
    CALL RunEditedLine
    CALL UseEditorStack
    .endif
    POP IX
    LD A,[ErrorNumber]
    INC A
    JR NZ,Error

    ; It is right.
    LD HL,EditorFlags
    RES LINE_CHANGED,[HL]
    CALL ResetKeys
    LD A,[EditorMode]
    CP CALCULATOR_MODE
    CALL NZ,ListAroundLine
    CALL SoundEntered
    CALL GetCursor
    SCF
    RET
    Error:
    LD HL,ReadingFrom
    LD DE,ReadingStart
    LD A,[DE]
    RES BEFORE_CURSOR,A
    LD [HL],A
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    CALL FindErrorPlace
    JR C,HaveError                      ; BC = the characters up to the error, with the one there
    LD BC,[CharactersToCursor]
    HaveError:
    LD HL,[CharactersToCursor]
    OR A
    SBC HL,BC
    PUSH AF
    PUSH HL
    CALL GetCursor
    POP HL
    POP AF
    JR C,Right
    JR Z,AtError

    ; The error is before the cursor.
    Left:
    PUSH HL
    LD A,B
    CALL GoLeft
    POP HL
    JR NC,AtError
    DEC HL
    LD A,H
    OR L
    JR NZ,Left
    JR AtError

    ; It is after the cursor.
    Right:
    PUSH HL
    LD HL,EditorFlags
    RES ROWS_FIXED,[HL]
    POP HL
    EX DE,HL
    LD HL,0
    OR A
    SBC HL,DE
    RightAgain:
    PUSH HL
    LD A,B
    CALL GoRight
    POP HL
    JR NC,AtError
    DEC HL
    LD A,H
    OR L
    JR NZ,RightAgain
    AtError:
    LD HL,EditorFlags
    SET ROWS_FIXED,[HL]
    CALL SetCursor
    LD A,ERROR_CURSOR_COLORS
    CALL SetCursorColors
    OR A
    RET
.endproc
