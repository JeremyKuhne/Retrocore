; retrocore: style=strict

;; The line editor, which BASIC uses for its input and for `EDIT`: it shows a text of up to 255 characters, and changes
;; it as the keys say until the enter or the escape key is pressed.
;;
;; The copy cursor is a second cursor, which the shifted cursor keys move over the screen. The copy key reads the
;; character there and puts it into the text. Whenever the window rolls or the text around the copy cursor moves, it
;; moves too.
;;
;; While a line is edited B is the cursor's position in the text, C the text's length, and HL the address in the text. A
;; key's routine gets the key in A, and returns carry = set to end the editing.

.scope Editor continued

.if MODEL = 464

;; Edits a line.
;; In: HL = the text, with a 0 after it, in a buffer of 256 bytes
;; Out: zero = set and carry = clear if the escape key was pressed; otherwise carry = set; A = the last key. If the
;;   insert key ended it (<ToggleInsert>), A = the new <Overwriting>, with zero = clear, and carry = clear for $FF
;; Keeps: BC, DE, HL
.proc Edit
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH HL
    LD BC,$FF
    CountCharacter:
    INC C
    LD A,[HL]
    INC HL
    OR A
    JR NZ,CountCharacter
    LD [Overwriting],A                  ; 0: characters are inserted
    CALL ForgetCopyCursor
    POP HL
    CALL PrintRest
    NextKey:
    PUSH BC
    PUSH HL
    CALL WaitForKey
    POP HL
    POP BC
    CALL Obey
    JR NC,NextKey
    PUSH AF
    CALL RemoveCopyCursor
    POP AF
    POP HL
    POP DE
    POP BC
    CP ESCAPE_TOKEN
    RET
.endproc

.elseif MODEL = 664

;; Edits a line.
;; In: HL = the text, with a 0 after it, in a buffer of 256 bytes
;; Out: zero = set and carry = clear if the escape key was pressed; otherwise carry = set; A = the last key. If the
;;   insert key ended it (<ToggleInsert>), A = the new <Overwriting>, with zero = clear, and carry = clear for $FF
;; Keeps: BC, DE, HL
.proc Edit
    PUSH BC
    PUSH DE
    PUSH HL
    CALL ForgetCopyCursor
    LD BC,$FF                           ; position 0; the length starts at -1

    ; The digits of a line number at the text's start are printed first, and the character after them. The cursor
    ; starts behind them.
    NextDigit:
    LD A,[HL]
    CP '0'
    JR C,DigitsDone
    CP '9'+1
    CALL C,PrintNext
    JR C,NextDigit
    DigitsDone:
    LD A,B
    OR A
    LD A,[HL]
    CALL NZ,PrintNext
    PUSH HL
    CountCharacter:
    INC C
    LD A,[HL]
    INC HL
    OR A
    JR NZ,CountCharacter
    LD [Overwriting],A                  ; 0: characters are inserted
    POP HL
    CALL PrintRest
    NextKey:
    PUSH BC
    PUSH HL
    CALL WaitForKey
    POP HL
    POP BC
    CALL Obey
    JR NC,NextKey
    PUSH AF
    CALL RemoveCopyCursor
    POP AF
    POP HL
    POP DE
    POP BC
    CP ESCAPE_TOKEN
    RET
.endproc

.else

;; Edits a line.
;; In: HL = the text, with a 0 after it, in a buffer of 256 bytes
;; Out: zero = set and carry = clear if the escape key was pressed; otherwise carry = set; A = the last key
;; Keeps: BC, DE, HL
.proc Edit
    PUSH BC
    PUSH DE
    PUSH HL
    CALL ForgetCopyCursor
    LD BC,$FF                           ; position 0; the length starts at -1

    ; The digits of a line number at the text's start are printed first, and the character after them. The cursor
    ; starts behind them.
    NextDigit:
    LD A,[HL]
    CP '0'
    JR C,DigitsDone
    CP '9'+1
    CALL C,PrintNext
    JR C,NextDigit
    DigitsDone:
    LD A,B
    OR A
    LD A,[HL]
    CALL NZ,PrintNext
    PUSH HL
    CountCharacter:
    INC C
    LD A,[HL]
    INC HL
    OR A
    JR NZ,CountCharacter
    LD [Overwriting],A                  ; 0: characters are inserted
    POP HL
    CALL PrintRest
    NextKey:
    PUSH BC
    PUSH HL
    CALL WaitForKey
    POP HL
    POP BC
    CALL Obey
    JR NC,NextKey
    PUSH AF
    CALL RemoveCopyCursor
    POP AF
    POP HL
    POP DE
    POP BC
    CP ESCAPE_TOKEN
    RET
.endproc

.endif

.if MODEL != 464

;; Prints a character of the text, and goes on to the next one.
;; In: A = the character; B = the position; C = the length; HL = the address
;; Out: B, C, HL = one more
;; Keeps: A, carry, DE
.proc PrintNext
    INC C
    INC B
    INC HL
    JP PrintCharacter
.endproc

.endif

;; Does what a key says.
;; In: A = the key; B, C, HL = the state of the text
;; Out: carry = set if the editing is over; B, C, HL = the new state
.proc Obey
    PUSH HL
    LD HL,EditKeys
    LD E,A
    LD A,B                              ; is the text empty?
    OR C
    LD A,E
    JR NZ,FindKey
    CP Key::CURSOR_UP
    JR C,FindKey
    CP Key::CURSOR_RIGHT+1
    JR NC,FindKey
    LD HL,EmptyLineKeys
.if MODEL = 464
    FindKey:
    CALL FindCommand
.else
    ; Find the key in the table.
    FindKey:
    LD D,[HL]
    INC HL
    PUSH HL                             ; the address for the other keys
    NextKey:
    INC HL
    INC HL
    CP [HL]
    INC HL
    JR Z,Found
    DEC D
    JR NZ,NextKey
    EX [SP],HL                          ; not found: back to that address
    Found:
    POP AF
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,E
.endif

    EX [SP],HL                          ; HL = the text again, and the routine as the return address
    RET
.endproc

;; The number of keys, the routine for all other keys, and each key with its routine.
EditKeys:
    .byte $13
    .word PutCharacter
    .byte ESCAPE_TOKEN
    .word Escape
    .byte Key::BREAK
    .word Ignore
    .byte Ascii::CR
    .word PrintText
    .byte Key::CURSOR_UP
    .word GoUp
    .byte Key::CURSOR_DOWN
    .word GoDown
    .byte Key::CURSOR_LEFT
    .word GoLeft
    .byte Key::CURSOR_RIGHT
    .word GoRight
    .byte Key::LINE_START
    .word GoToStart
    .byte Key::LINE_END
    .word GoToEnd
    .byte Key::ROW_START
    .word GoToRowStart
    .byte Key::ROW_END
    .word GoToRowEnd
    .byte Key::COPY_UP
    .word CopyUp
    .byte Key::COPY_DOWN
    .word CopyDown
    .byte Key::COPY_LEFT
    .word CopyLeft
    .byte Key::COPY_RIGHT
    .word CopyRight
    .byte Key::COPY
    .word Copy
    .byte Key::DELETE
    .word DeleteLeft
    .byte Key::CLEAR
    .word Delete
    .byte Key::INSERT
    .word ToggleInsert

;; The same for the cursor keys while the text is empty: they move the cursor over the screen.
EmptyLineKeys:
    .byte 4
    .word Beep
    .byte Key::CURSOR_UP
    .word CursorUp
    .byte Key::CURSOR_DOWN
    .word CursorDown
    .byte Key::CURSOR_LEFT
    .word CursorLeft
    .byte Key::CURSOR_RIGHT
    .word CursorRight

.if MODEL != 464

;; Moves the cursor up.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorUp
    LD A,Ascii::VT
    JR PrintCode
.endproc

;; Moves the cursor down.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorDown
    LD A,Ascii::LF
    JR PrintCode
.endproc

;; Moves the cursor to the right.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorRight
    LD A,Ascii::HT
    JR PrintCode
.endproc

;; Moves the cursor to the left.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorLeft
    LD A,Ascii::BS
    ; Falls into PrintCode.
.endproc

;; Prints a control code.
;; In: A = the code
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
.proc PrintCode
    CALL Text::Output
    ; Falls into Ignore.
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Does nothing: the break event's mark in the key buffer isn't a key.
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
.proc Ignore
    OR A
    RET
.endproc

.endif

.if MODEL = 664

;; Ends the editing at the escape key: prints the rest of the text and `*Break*`, and goes to the start of a row.
;; In: A = the key; HL = the text from the cursor on
;; Out: carry = set
;; Keeps: A, BC, DE
.proc Escape
    PUSH AF
    CALL PrintText
    LD HL,BreakMessage
    CALL PrintText
    CALL Text::GetCursor
    DEC H                               ; is the cursor at the start of a row?
    JR Z,Done
    LD A,Ascii::CR
    CALL Text::Output
    CALL CursorDown
    Done:
    POP AF
    SCF
    RET
.endproc

.elseif MODEL = 6128

;; Ends the editing at the escape key: prints the rest of the text and `*Break*`, and goes to the start of a row.
;; In: A = the key; HL = the text from the cursor on
;; Out: carry = set
;; Keeps: A, BC, DE
.proc Escape
    CALL PrintText
    PUSH AF
    LD HL,BreakMessage
    CALL PrintText
    CALL Text::GetCursor
    DEC H                               ; is the cursor at the start of a row?
    JR Z,Done
    LD A,Ascii::CR
    CALL Text::Output
    CALL CursorDown
    Done:
    POP AF
    RET
.endproc

.endif

.if MODEL != 464

;; What the escape key prints, with a 0 after it.
BreakMessage:
    .byte "*Break*", 0

;; Prints a text up to the 0 after it.
;; In: HL = the text
;; Out: carry = set; HL = the address after the 0
;; Keeps: A, BC, DE
.proc PrintText
    PUSH AF
    Next:
    LD A,[HL]
    INC HL
    OR A
    CALL NZ,PrintCharacter
    JR NZ,Next
    POP AF
    SCF
    RET
.endproc

.endif

;; Rings the bell, as nothing else can be done.
;; Out: carry = clear; zero = clear
;; Keeps: BC, DE, HL, IX, IY
.proc Beep
    LD A,Ascii::BEL
    JR PrintCode
.endproc

.if MODEL = 464

;; Moves the cursor up.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorUp
    LD A,Ascii::VT
    JR PrintCode
.endproc

;; Moves the cursor down.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorDown
    LD A,Ascii::LF
    JR PrintCode
.endproc

;; Moves the cursor to the right.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorRight
    LD A,Ascii::HT
    JR PrintCode
.endproc

;; Moves the cursor to the left.
;; Keeps: BC, DE, HL, IX, IY
.proc CursorLeft
    LD A,Ascii::BS
    ; Falls into PrintCode.
.endproc

;; Prints a control code.
;; In: A = the code
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
.proc PrintCode
    CALL Text::Output
    ; Falls into Ignore.
.endproc

;; Does nothing: the break event's mark in the key buffer isn't a key.
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
.proc Ignore
    OR A
    RET
.endproc

;; Ends the editing at the escape key: prints the rest of the text and `*Break*`, and goes to the start of a row.
;; In: A = the key; HL = the text from the cursor on
;; Out: carry = set
;; Keeps: A, BC, DE
.proc Escape
    PUSH AF
    CALL PrintBreak
    POP AF
    SCF
    RET
.endproc

;; Prints the rest of the text and `*Break*`, and goes to the start of a row.
;; In: HL = the text from the cursor on
;; Keeps: BC, DE
.proc PrintBreak
    CALL PrintText
    LD HL,BreakMessage
    CALL PrintText
    CALL Text::GetCursor
    DEC H                               ; is the cursor at the start of a row?
    RET Z
    LD A,Ascii::CR
    CALL Text::Output
    LD A,Ascii::LF
    JP Text::Output
.endproc

;; What the escape key prints, with a 0 after it.
BreakMessage:
    .byte "*Break*", 0

;; Prints a text up to the 0 after it.
;; In: HL = the text
;; Out: carry = set; HL = the address after the 0
;; Keeps: A, BC, DE
.proc PrintText
    PUSH AF
    Next:
    LD A,[HL]
    INC HL
    OR A
    CALL NZ,PrintCharacter
    JR NZ,Next
    POP AF
    SCF
    RET
.endproc

.endif

;; Moves the cursor in the text a character to the right.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
;; Keeps: E
.proc GoRight
    LD D,1
    CALL MoveRight
.if MODEL = 464
    JP Z,Beep
.else
    JR Z,Beep
.endif
    RET
.endproc

;; Moves the cursor in the text a row down, if the text is long enough.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc GoDown
    CALL GetWindowPlace
    LD A,C
    SUB B
    CP D                                ; D = the window's width
.if MODEL = 464
    JP C,Beep
.else
    JR C,Beep
.endif
    JR MoveRight
.endproc

;; Moves the cursor in the text to the right end of its row, or to the end of the text before it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc GoToRowEnd
    CALL GetWindowPlace
    LD A,D
    SUB E                               ; the width less the cursor's column
    RET Z
    LD D,A
    JR MoveRight
.endproc

;; Moves the cursor to the end of the text.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
;; Keeps: E
.proc GoToEnd
    LD D,C                              ; at least as many steps as there are
    ; Falls into MoveRight.
.endproc

;; Moves the cursor in the text to the right.
;; In: D = the number of characters; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; zero = set if the text's end came before that; carry = clear
;; Keeps: E
.proc MoveRight
    LD A,B
    CP C
    RET Z
    PUSH DE
    CALL StepRight
    LD A,[HL]
    ; the window must roll: print the character to make it do that, and then the rest
    CALL NC,PrintCharacter
    INC B
    INC HL
    CALL NC,PrintRest
    POP DE
    DEC D
    JR NZ,MoveRight
.if MODEL = 464
    OR $FF
    RET
.else
    JR MoveLeft::Done
.endif
.endproc

;; Moves the cursor in the text a character to the left.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc GoLeft
    LD D,1
    CALL MoveLeft
.if MODEL = 464
    JP Z,Beep
.else
    JR Z,Beep
.endif
    RET
.endproc

;; Moves the cursor in the text a row up, if there is so much text before it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc GoUp
    CALL GetWindowPlace
    LD A,B
    CP D                                ; D = the window's width
.if MODEL = 464
    JP C,Beep
.else
    JR C,Beep
.endif
    JR MoveLeft
.endproc

;; Moves the cursor in the text to the left end of its row, or to the start of the text after it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc GoToRowStart
    CALL GetWindowPlace
    LD A,E
    SUB 1                               ; the columns are from 1
    RET Z
    LD D,A
    JR MoveLeft
.endproc

;; Moves the cursor to the start of the text.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc GoToStart
    LD D,C                              ; at least as many steps as there are
    ; Falls into MoveLeft.
.endproc

;; Moves the cursor in the text to the left.
;; In: D = the number of characters; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; zero = set if the text's start came before that, unless
;;   the text was printed again from the window's corner; carry = clear
.proc MoveLeft
    LD A,B
    OR A
    RET Z
    CALL StepLeft
    JR NC,StepInCorner
    DEC B
    DEC HL
    DEC D
    JR NZ,MoveLeft
    JR Done

    ; The cursor is in the window's upper left corner. Its text is printed again there from an earlier character on,
    ; and what was on the screen moves to the right, the copy cursor too.
    StepInCorner:
    LD A,B
    OR A
    JR Z,Print
    DEC B
    DEC HL
    PUSH DE
    CALL CopyCursorRight
    POP DE
    DEC D
    JR NZ,StepInCorner
    Print:
    CALL PrintRest
    Done:
    OR $FF                              ; zero = clear, and carry = clear
    RET
.endproc

;; Gives the window's width and the cursor's place in it.
;; Out: D = the width in characters; E = the cursor's column, from 1
;; Keeps: BC, HL, IX, IY
.proc GetWindowPlace
    PUSH HL
    CALL Text::GetWindow
    LD A,D
    SUB H
    INC A
    LD D,A
    CALL Text::GetCursor
    LD E,H
    POP HL
    RET
.endproc

;; Changes between inserting characters and writing over the old ones.
;;
;; Only the 6128 clears the carry. On a 664 it is set here, from a bit of the address that <Obey> takes from the
;; stack, and on a 464 if the text is empty, from the comparison there: then this key ends the editing.
;; Out: carry = clear on a 6128
;; Keeps: BC, DE, HL, IX, IY
.proc ToggleInsert
    LD A,[Overwriting]
    CPL
    LD [Overwriting],A
.if MODEL = 6128
    OR A
.endif
    RET
.endproc

;; Puts a character into the text at the cursor.
;; In: A = the character, 0 for none; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc PutCharacter
    OR A
    RET Z
    LD E,A
    LD A,[Overwriting]
    OR A
.if MODEL = 464
    JR Z,Insert
    LD A,B
    CP C
    JR Z,Insert                         ; at the end there is nothing to write over
    LD [HL],E
    LD A,E
    CALL PrintCharacter
.else
    LD A,C
    JR Z,Insert
    CP B
    JR Z,Insert                         ; at the end there is nothing to write over
    LD [HL],E
.endif
    INC HL
    INC B
    OR A
.if MODEL = 464
    RET
.endif
    ; Falls into PrintE on a 664 and a 6128.
.endproc

.if MODEL != 464

;; Prints a character, and sees to the copy cursor.
;; In: E = the character
;; Out: A = the character
;; Keeps: F, BC, DE, HL
.proc PrintE
    LD A,E
    JP PrintCharacter
.endproc

.endif

.if MODEL = 464

;; Puts a character into the text at the cursor, and moves the rest of the text up.
;; In: E = the character; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc Insert
    LD A,C
    CP MAXIMUM_LENGTH
    JP Z,Beep
    XOR A
    LD [CopyCursorHit],A
    LD A,E
    CALL PrintCharacter
    INC C
    PUSH HL
    MoveNext:
    LD A,[HL]
    LD [HL],E
    LD E,A
    INC HL
    OR A
    JR NZ,MoveNext
    LD [HL],A
    POP HL
    INC B
    INC HL
    CALL PrintRest
    LD A,[CopyCursorHit]                ; the character was printed at the copy cursor, or the text from there on was
    OR A
    CALL NZ,CopyCursorRight
    RET
.endproc

.else

;; Puts a character into the text at the cursor, and moves the rest of the text up.
;; In: E = the character; A = C = the length; B, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc Insert
    CP MAXIMUM_LENGTH
    JP Z,Beep
    XOR A
    LD [CopyCursorHit],A
    CALL PrintE
    INC C
    PUSH HL
    MoveNext:
    LD A,[HL]
    LD [HL],E
    LD E,A
    INC HL
    OR A
    JR NZ,MoveNext
    LD [HL],A
    POP HL
    INC B
    INC HL
    CALL PrintRest
    LD A,[CopyCursorHit]                ; the character was printed at the copy cursor, or the text from there on was
    OR A
    CALL NZ,CopyCursorRight
    RET
.endproc

.endif

;; Removes the character to the left of the cursor.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc DeleteLeft
    LD A,B
    OR A
.if MODEL = 464
    JP Z,Beep
    CALL StepLeft
    JP NC,Beep                          ; it is the window's upper left corner
.else
    CALL NZ,StepLeft
    JP NC,Beep                          ; it is the text's start, or the window's upper left corner
.endif
    DEC B
    DEC HL
    ; Falls into Delete.
.endproc

;; Removes the character at the cursor.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc Delete
    LD A,B
    CP C
    JP Z,Beep                           ; the cursor is behind the text
    PUSH HL
    MoveNext:
    INC HL
    LD A,[HL]
    DEC HL
    LD [HL],A
    INC HL
    OR A
    JR NZ,MoveNext

    ; A space after the text removes the last character from the screen.
    DEC HL
    LD [HL],' '
    LD [CopyCursorHit],A                ; A = 0
    EX [SP],HL
    CALL PrintRest
    EX [SP],HL
    LD [HL],0
    POP HL
    DEC C
    LD A,[CopyCursorHit]                ; the copy cursor was in the text that moved
    OR A
    CALL NZ,CopyCursorLeft
    RET
.endproc

.if MODEL = 464

;; Sees that there is no copy cursor.
;; Keeps: A, F, BC, DE, IX, IY
.proc ForgetCopyCursor
    LD HL,0
    LD [CopyCursor],HL
    RET
.endproc

.else

;; Sees that there is no copy cursor.
;; Out: A = 0
;; Keeps: BC, DE, HL, IX, IY
.proc ForgetCopyCursor
    XOR A
    LD [CopyCursor],A
    LD [CopyCursor+1],A
    RET
.endproc

.endif

;; Tests whether a place is the copy cursor's.
;; In: H = the column; L = the row
;; Out: carry = set if it is
;; Keeps: BC, HL, IX, IY
.proc IsCopyCursor
    LD DE,[CopyCursor]
    LD A,H
    XOR D
    RET NZ
    LD A,L
    XOR E
    RET NZ
    SCF
    RET
.endproc

;; Moves the copy cursor with the window's contents.
;; In: A = the number of rows, positive for down
;; Keeps: DE, IX, IY
.proc RollCopyCursor
    LD C,A
.if MODEL = 464
    LD HL,[CopyCursor]
    LD A,H
    OR L
.else
    CALL GetCopyCursor
.endif
    RET Z
    LD A,L
    ADD A,C
    LD L,A
    ; Falls into ValidateCopyCursor.
.endproc

;; Puts the copy cursor to a place, or forgets it if the place isn't in the window.
;; In: H = the column; L = the row
;; Keeps: C, DE, IX, IY
.proc ValidateCopyCursor
    CALL Text::ValidateCursor
.if MODEL = 464
    JR C,Store
    LD HL,0                             ; there is none
    Store:
.else
    JR NC,ForgetCopyCursor
.endif
    LD [CopyCursor],HL
    RET
.endproc

;; Moves the copy cursor to the right.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
.proc CopyRight
    LD DE,1<<8
    JR MoveCopyCursor
.endproc

;; Moves the copy cursor to the left.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
.proc CopyLeft
    LD DE,$FF<<8
    JR MoveCopyCursor
.endproc

;; Moves the copy cursor up.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
.proc CopyUp
    LD DE,$FF
    JR MoveCopyCursor
.endproc

;; Moves the copy cursor down.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
.proc CopyDown
    LD DE,1
    ; Falls into MoveCopyCursor.
.endproc

;; Moves the copy cursor, if it stays in the window. If there is none, it starts at the cursor.
;; In: D = the columns to the right; E = the rows down
;; Keeps: BC, HL
.proc MoveCopyCursor
    PUSH BC
    PUSH HL
.if MODEL = 464
    LD HL,[CopyCursor]
    LD A,H
    OR L
.else
    CALL GetCopyCursor
.endif
    CALL Z,Text::GetCursor              ; no copy cursor yet
    LD A,H
    ADD A,D
    LD H,A
    LD A,L
    ADD A,E
    LD L,A
    CALL Text::ValidateCursor
    JR NC,Done
    PUSH HL
    CALL RemoveCopyCursor
    POP HL
    LD [CopyCursor],HL
    CALL DrawCopyCursor
    Done:
    POP HL
    POP BC
    RET
.endproc

;; Draws the copy cursor, if there is one.
;; Keeps: BC
.proc DrawCopyCursor
    LD DE,Text::PlaceCursor
    JR CallAtCopyCursor
.endproc

;; Removes the copy cursor from the screen, if there is one. It stays where it is.
;; Keeps: BC
.proc RemoveCopyCursor
    LD DE,Text::PlaceCursor             ; this is TXT REMOVE CURSOR as well: drawing it twice removes it
    ; Falls into CallAtCopyCursor.
.endproc

;; Calls a routine with the text cursor at the copy cursor's place, if there is a copy cursor.
;; In: DE = the routine
;; Keeps: BC
.proc CallAtCopyCursor
.if MODEL = 464
    LD HL,[CopyCursor]
    LD A,H
    OR L
.else
    CALL GetCopyCursor
.endif
    RET Z
    PUSH HL
    CALL Text::GetCursor                ; HL = the cursor's own place
    EX [SP],HL
    CALL Text::SetCursor
    CALL Kernel::JumpDe
    POP HL
    JP Text::SetCursor
.endproc

;; Puts the character at the copy cursor into the text, and moves the copy cursor to the right.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
.proc Copy
    PUSH BC
    PUSH HL
    CALL Text::GetCursor
    EX DE,HL                            ; DE = the cursor's place
.if MODEL = 464
    LD HL,[CopyCursor]
    LD A,H
    OR L
.else
    CALL GetCopyCursor
.endif
    JR NZ,AtCopyCursor
    LD A,B                              ; no copy cursor: this works only for an empty text
    OR C
    JR NZ,Done
    CALL Text::GetCursor                ; it starts at the cursor
    LD [CopyCursor],HL
    JR Read
    AtCopyCursor:
    CALL Text::SetCursor
    CALL Text::PlaceCursor              ; remove it, to read what is under it
    Read:
    CALL Text::ReadCharacter
    PUSH AF
    EX DE,HL
    CALL Text::SetCursor
    LD HL,[CopyCursor]
    INC H
    CALL Text::ValidateCursor
    JR NC,Draw
    LD [CopyCursor],HL
    Draw:
    CALL DrawCopyCursor
    POP AF
    Done:
    POP HL
    POP BC
    JP C,PutCharacter                   ; carry = set if it is a character
    JP Beep
.endproc

;; Moves the copy cursor to the right with the text that it is in.
;; Out: carry = clear
;; Keeps: BC, HL
.proc CopyCursorRight
    LD D,1
    JR ShiftCopyCursor
.endproc

;; Moves the copy cursor to the left with the text that it is in.
;; Out: carry = clear
;; Keeps: BC, HL
.proc CopyCursorLeft
    LD D,$FF
    ; Falls into ShiftCopyCursor.
.endproc

;; Moves the copy cursor to the side.
;; In: D = 1 for right, -1 for left
;; Out: carry = clear
;; Keeps: BC, HL
.proc ShiftCopyCursor
    PUSH BC
    PUSH HL
    PUSH DE
    CALL RemoveCopyCursor
    POP DE
.if MODEL = 464
    LD HL,[CopyCursor]
    LD A,H
    OR L
.else
    CALL GetCopyCursor
.endif
    JR Z,Done
    LD A,H
    ADD A,D
    LD H,A
    CALL ValidateCopyCursor
    CALL DrawCopyCursor
    Done:
    POP HL
    POP BC
    OR A
    RET
.endproc

.if MODEL != 464

;; Gives the copy cursor's place.
;; Out: H = the column; L = the row; zero = set if there is no copy cursor
;; Keeps: BC, DE, IX, IY
.proc GetCopyCursor
    LD HL,[CopyCursor]
    LD A,H
    OR L
    RET
.endproc

.endif

;; Moves the text cursor to the left, or to the end of the row above.
;; Out: carry = set if it moved; clear if the window would have to roll
;; Keeps: BC, DE, HL
.proc StepLeft
    PUSH DE
    LD DE,$FF<<8|Ascii::BS
    JR Step
.endproc

;; Moves the text cursor to the right, or to the start of the row below.
;; Out: carry = set if it moved; clear if the window would have to roll
;; Keeps: BC, DE, HL
.proc StepRight
    PUSH DE
    LD DE,1<<8|Ascii::HT
    ; Falls into Step.
.endproc

;; Moves the text cursor to the side, if the window doesn't have to roll. The caller has pushed DE.
;; In: D = 1 or -1 for the columns; E = the control code
;; Out: carry = set if it moved
;; Keeps: BC, HL
.proc Step
    PUSH BC
    PUSH HL
    CALL Text::GetCursor
    LD A,D
    ADD A,H
    LD H,A
    CALL Text::ValidateCursor
    LD A,E
    CALL C,Text::Output
    POP HL
    POP BC
    POP DE
    RET
.endproc

;; Prints the text from the cursor on, and puts the cursor back to its start.
;; In: HL = the text
;; Out: carry = clear
;; Keeps: BC, HL
.proc PrintRest
    PUSH BC
    PUSH HL
    EX DE,HL
    CALL Text::GetCursor
    LD C,A                              ; C = the roll count
    EX DE,HL                            ; DE = the cursor's place
    Next:
    LD A,[HL]
    INC HL
    OR A
    CALL NZ,PrintInPlace
    JR NZ,Next
    CALL Text::GetCursor
    SUB C                               ; how many rows the window's contents moved down
    EX DE,HL
    ADD A,L
    LD L,A
    CALL Text::SetCursor
    POP HL
    POP BC
    OR A
    RET
.endproc

;; Prints a character of a text, unless that would roll the start of the text out of the window.
;; In: A = the character; DE = the cursor's place at the text's start; C = the roll count then
;; Keeps: A, F, BC, DE, HL
.proc PrintInPlace
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD B,A
    CALL Text::GetCursor
    SUB C
    ADD A,E
    LD E,A                              ; E = the row where the start is now
    LD C,B
    CALL Text::ValidateCursor
    JR C,NoRoll
    LD A,B                              ; $FF for up and 0 for down give -1 and 1
    ADD A,A
    INC A
    ADD A,E
    LD E,A
    NoRoll:
    EX DE,HL
    CALL Text::ValidateCursor
    LD A,C
    CALL C,PrintCharacter
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Prints a character with the copy cursor out of the way.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL
.proc PrintCharacter
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD B,A
    CALL Text::GetCursor
    LD C,A                              ; C = the roll count
    PUSH BC
    CALL Text::ValidateCursor
    POP BC
    CALL C,IsCopyCursor                 ; is the character's place the copy cursor's?
    PUSH AF
    CALL C,RemoveCopyCursor
    LD A,B
    PUSH BC
    CALL Text::WriteCharacter
    POP BC
    CALL Text::GetCursor
    SUB C
    CALL NZ,RollCopyCursor
    POP AF
    JR NC,Done
    SBC A,A                             ; $FF
    LD [CopyCursorHit],A
    CALL DrawCopyCursor
    Done:
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Shows the cursor and waits for a key.
;; Out: carry = set; A = the character
;; Keeps: IX, IY
.proc WaitForKey
    CALL Text::GetCursor
    LD C,A                              ; C = the roll count
    CALL Text::ValidateCursor
    CALL IsCopyCursor
    JP C,Keyboard::WaitCharacter        ; the copy cursor is there already
    CALL Text::TurnCursorOn             ; this may roll the window
    CALL Text::GetCursor
    SUB C
    CALL NZ,RollCopyCursor
    CALL Keyboard::WaitCharacter
    JP Text::TurnCursorOff
.endproc

.if MODEL = 464

;; Finds the routine for a key.
;; In: A = the key; HL = a table: the number of keys, the routine for the others, and each key with its routine
;; Out: HL = the routine
;; Keeps: A, F, BC, DE, IX, IY
.proc FindCommand
    PUSH AF
    PUSH BC
    LD B,[HL]
    INC HL
    PUSH HL                             ; the address for the other keys
    NextKey:
    INC HL
    INC HL
    CP [HL]
    INC HL
    JR Z,Found
    DEC B
    JR NZ,NextKey
    EX [SP],HL                          ; not found: back to that address
    Found:
    POP AF
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP BC
    POP AF
    RET
.endproc

    .res 11, $C7                        ; not used

.endif

.endscope
