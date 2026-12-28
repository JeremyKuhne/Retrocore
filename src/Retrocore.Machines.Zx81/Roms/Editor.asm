; retrocore: style=strict

;; The editor: the listing with the line that is typed below it, and the keys.
;;
;; The cursor is a character of the line, <CURSOR_CODE>. BASIC checks the line's syntax when it is entered,
;; and shows an S at <ErrorPosition>, where it doesn't understand it.

;; Starts an empty line.
;; Also: N_L_ONLY (ZX81ROM)
.proc NewLine
    CALL StartEditLine
    CALL RestoreSpeed
    ;; Shows the program from <TopLine> on, so that <EditedLine> is in it.
    ;; Also: UPPER (ZX81ROM)
    ListProgram:
    CALL ClearScreen
    LD HL,[EditedLine]
    LD DE,[TopLine]
    AND A
    SBC HL,DE
    EX DE,HL
    JR NC,FindTop                       ; the top line isn't after the edited one
    ADD HL,DE                           ; HL = the edited line
    LD [TopLine],HL
    ;; Also: ADDR_TOP (ZX81ROM)
    FindTop:
    CALL FindLine
    JR Z,List
    EX DE,HL                            ; there is no such line: the one before it
    ;; Also: LIST_TOP (ZX81ROM)
    List:
    CALL LlistStatement::List
    DEC [IY+LoopCounter-ErrorNumber]    ; it is 1 if the screen was full at the edited line or before it
    JR NZ,EditInput::Lower
    LD HL,[EditedLine]
    CALL FindLine
    LD HL,[TextPointer]                 ; where the listing ended
    SCF
    SBC HL,DE                           ; against the line before the edited one
    LD HL,TopLine
    JR NC,DownKey::NextLine             ; the top line goes down by one

    ; The line before the edited one becomes the top line: far away, a listing would take long.
    EX DE,HL
    LD A,[HL]
    INC HL
    LDI
    LD [DE],A                           ; a line's number has its high byte first
    JR ListProgram
.endproc

;; The key down: goes to the next line of the program.
;; Also: DOWN_KEY (ZX81ROM)
.proc DownKey
    LD HL,EditedLine
    ;; Sets a variable to the program's line after its own.
    ;; In: HL = the variable
    ;; Also: INC_LINE (ZX81ROM)
    NextLine:
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH HL
    EX DE,HL
    INC HL
    CALL FindLine
    CALL LineBefore::GetLineNumber      ; DE = its number
    POP HL
    ;; Sets a variable with a line's number, and shows the program again.
    ;; In: HL = the variable's second byte; DE = the number
    ;; Also: KEY_INPUT (ZX81ROM)
    SetLine:
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,EditInput::Lower
    LD [HL],D
    DEC HL
    LD [HL],E
    JR NewLine::ListProgram
.endproc

;; Starts an empty line for INPUT, or after EDIT.
;; Also: EDIT_INP (ZX81ROM)
.proc EditInput
    CALL StartEditLine
    ;; Takes the numbers out of the line, shows it, and waits for a key.
    ;; Also: LOWER (ZX81ROM)
    Lower:
    LD HL,[EditLine]
    ;; Also: EACH_CHAR (ZX81ROM)
    NextCharacter:
    LD A,[HL]
    CP NUMBER_FOLLOWS
    JR NZ,TestEnd
    LD BC,NUMBER_SIZE+1
    CALL ClearScreen::Reclaim
    JR NextCharacter
    ;; Also: END_LINE (ZX81ROM)
    TestEnd:
    CP NEWLINE
    INC HL
    JR NZ,NextCharacter
    ;; Also: EDIT_LINE (ZX81ROM)
    Check:
    CALL SetLetterMode
    ;; Also: EDIT_ROOM (ZX81ROM)
    Show:
    CALL ClearLowerLines
    LD HL,[EditLine]
    LD [IY],ErrorCode::OK
    CALL ListLine::Text                 ; the error Out of screen may end this
    BIT NO_ERROR,[IY]
    JR NZ,WaitForKey                    ; it fits
    LD A,[LowerLines]
    CP TEXT_LINES
    JR NC,WaitForKey
    INC A
    LD [LowerLines],A
    LD B,A
    LD C,1
    CALL SetScreenPosition
    LD D,H
    LD E,L
    LD A,[HL]
    ;; Also: FREE_LINE (ZX81ROM)
    FindStart:
    DEC HL
    CP [HL]
    JR NZ,FindStart
    INC HL
    EX DE,HL
    LD A,[MemoryEnd+1]
    CP FULL_SCREEN_RAM                  ; below that the screen's lines have no spaces, and get smaller here
    CALL C,ClearScreen::ReclaimUpTo
    JR Show
    ;; Shows the line and gets the next key.
    ;; Also: DISPLAY_6 (ZX81ROM)
    WaitForKey:
    LD HL,0                             ; no error's place
    LD [ErrorPosition],HL
    LD HL,DisplayFlags
    BIT SLOW_NOW,[HL]
    CALL Z,ShowPictures                 ; in FAST it returns with the key
    ;; Also: SLOW_DISP (ZX81ROM)
    Wait:
    BIT KEY_PRESSED,[HL]
    JR Z,Wait
    LD BC,[LastKey]
    CALL TestBreak::ForgetKey
    CALL DecodeKey
    JR NC,Lower                         ; several keys
    ;; Also: MODE_SORT (ZX81ROM)
    TestMode:
    LD A,[CursorMode]
    DEC A
    JP M,Normal                         ; it is 0: no mode
    JR NZ,Graphics                      ; it is 4: graphics; with 1 it is FUNCTION's
    LD [CursorMode],A                   ; one key only
    DEC E                               ; the table has a byte for each key
    LD A,E                              ; only by its place in the row
    SUB KEYS                            ; the keys with SHIFT are the same
    JR C,Function
    LD E,A
    ;; Also: FUNC_BASE (ZX81ROM)
    Function:
    LD HL,FunctionKeys
    JR GetFromTable
    ;; Also: FETCH_1 (ZX81ROM)
    Graphics:
    LD A,[HL]
    CP Key::NEWLINE
    JR Z,EndGraphics
    CP Token::RND
    SET 7,A
    JR C,Enter                          ; inverse, but for a word's key
    LD HL,GraphicKeys-(KEYS+5)          ; the fifth key with SHIFT is the first that has a word
    ;; Also: TABLE_ADD (ZX81ROM)
    GetFromTable:
    ADD HL,DE
    JR Get
    ;; Also: FETCH_2 (ZX81ROM)
    Normal:
    LD A,[HL]
    BIT LETTER_MODE,[IY+Flags-ErrorNumber]
    JR NZ,TestKey
    ADD A,Token::NEW-'A'                ; a letter becomes the word of its key
    CP Token::NEW
    JR NC,TestKey
    ;; Also: FETCH_3 (ZX81ROM)
    Get:
    LD A,[HL]
    ;; Also: TEST_CURS (ZX81ROM)
    TestKey:
    CP $F0                              ; parity = even, the overflow, for the keys' codes, $70 to $7F
    JP PE,GoToKeyRoutine
    ;; Also: ENTER (ZX81ROM)
    Enter:
    LD E,A
    CALL SetLetterMode
    LD A,E
    CALL Insert
    ;; Also: BACK_NEXT (ZX81ROM)
    Back:
    JP EditInput::Lower
    ;; Also: ADD_CHAR (ZX81ROM)
    Insert:
    CALL MakeOneSpace
    LD [DE],A                           ; the room's last byte is its only one
    RET
    ;; Also: K_L_KEY (ZX81ROM)
    EndGraphics:
    LD A,Key::KL_MODE                   ; <ModeKey> makes 0 of it, the mode for K and L
    ;; Also: KEY_SORT (ZX81ROM)
    GoToKeyRoutine:
    LD E,A
    LD HL,EditKeyRoutines-2*Key::UP
    ADD HL,DE
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC                             ; <SetLetterMode>, which follows, returns to the key's routine
.endproc

;; Finds whether a key without SHIFT gives a keyword or a letter, by the text before the cursor: K or L mode.
;; Out: HL = the cursor's address; Flags = <LETTER_MODE>
;; Also: CURSOR (ZX81ROM)
.proc SetLetterMode
    LD HL,[EditLine]
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,LetterMode                    ; INPUT has no keywords
    ;; Also: K_MODE (ZX81ROM)
    KeywordMode:
    RES LETTER_MODE,[IY+Flags-ErrorNumber]
    ;; Also: TEST_CHAR (ZX81ROM)
    NextCharacter:
    LD A,[HL]
    CP CURSOR_CODE
    RET Z
    INC HL
    CALL SkipNumber
    JR Z,NextCharacter                  ; it was a number's hidden form
    CP 'A'
    JR C,NextCharacter                  ; spaces, digits and signs change nothing
    CP Token::THEN
    JR Z,KeywordMode
    ;; Also: L_MODE (ZX81ROM)
    LetterMode:
    SET LETTER_MODE,[IY+Flags-ErrorNumber]
    JR NextCharacter
.endproc

;; Takes a byte out of the line.
;; In: HL = the byte
;; Also: CLEAR_ONE (ZX81ROM)
.proc DeleteOne
    LD BC,1
    JP ClearScreen::Reclaim
.endproc

;; The routines for the keys from <Key::UP> on, which give no character.
EditKeyRoutines:
    .word UpKey                         ; UP
    .word DownKey                       ; DOWN
    .word LeftKey                       ; LEFT
    .word RightKey                      ; RIGHT
    .word ModeKey                       ; GRAPHICS
    .word EditKey                       ; EDIT
    .word NewLineKey                    ; NEWLINE
    .word RuboutKey                     ; RUBOUT
    .word ModeKey                       ; KL_MODE
    .word ModeKey                       ; FUNCTION

;; The key left: exchanges the cursor and the character before it.
;; Also: LEFT_KEY (ZX81ROM)
.proc LeftKey
    CALL FindCharacterBefore
    LD A,[HL]
    LD [HL],CURSOR_CODE
    INC HL
    JR RightKey::Store
.endproc

;; The key right: exchanges the cursor and the character after it.
;; Also: RIGHT_KEY (ZX81ROM)
.proc RightKey
    INC HL
    LD A,[HL]
    CP NEWLINE
    JR Z,FindCharacterBefore::Back
    LD [HL],CURSOR_CODE
    DEC HL
    ;; Also: GET_CODE (ZX81ROM)
    Store:
    LD [HL],A
    ;; Also: ENDED_1 (ZX81ROM)
    Back:
    JR EditInput::Back
.endproc

;; The key RUBOUT: takes out the character before the cursor.
;; Also: RUBOUT (ZX81ROM)
.proc RuboutKey
    CALL FindCharacterBefore
    CALL DeleteOne
    JR RightKey::Back
.endproc

;; Finds the character before the cursor, or ends the key's routine if the cursor is the line's first character.
;; In: HL = the cursor's address
;; Out: HL = the character's address
;; Also: LEFT_EDGE (ZX81ROM)
.proc FindCharacterBefore
    DEC HL
    LD DE,[EditLine]
    LD A,[DE]
    CP CURSOR_CODE
    RET NZ
    POP DE                              ; the return to the key's routine
    ;; Also: ENDED_2 (ZX81ROM)
    Back:
    JR RightKey::Back
.endproc

;; The key up: goes to the line before in the program.
;; Also: UP_KEY (ZX81ROM)
.proc UpKey
    LD HL,[EditedLine]
    CALL FindLine
    EX DE,HL
    CALL LineBefore::GetLineNumber      ; the number of the line before
    LD HL,EditedLine+1
    JP DownKey::SetLine
.endproc

;; The keys that change the cursor's mode: GRAPHICS sets 4, FUNCTION 1 and the code <Key::KL_MODE> 0.
;; Also: FUNCTION (ZX81ROM)
.proc ModeKey
    LD A,E
    AND 7
    LD [CursorMode],A
    JR FindCharacterBefore::Back
.endproc

;; Goes on with the line before, for <LineBefore::GetLineNumber>.
.proc LineBefore
    EX DE,HL
    LD DE,EditInput::WaitForKey+1       ; two bytes of 0, for a program without lines
    ;; Gets a line's number.
    ;; In: HL = the line; DE = the line before
    ;; Out: DE = the number, or that of the line before if HL is past the last line
    ;; Also: LINE_NO (ZX81ROM)
    GetLineNumber:
    LD A,[HL]
    AND $C0
    JR NZ,LineBefore                    ; it is past the program's end
    LD D,[HL]
    INC HL
    LD E,[HL]
    RET
.endproc

;; The key EDIT: copies the program's current line to the edited one, or empties the line during INPUT.
;; Also: EDIT_KEY (ZX81ROM)
.proc EditKey
    CALL ClearLowerLines
    LD HL,EditInput
    PUSH HL
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    RET NZ
    LD HL,[EditLine]                    ; the line is made as text in <EditLine>'s place
    LD [PrintAddress],HL
    LD HL,TEXT_LINES<<8|COLUMN_0
    LD [PrintColumn],HL
    LD HL,[EditedLine]
    CALL FindLine
    CALL LineBefore::GetLineNumber
    LD A,D
    OR E
    RET Z                               ; there is no program
    DEC HL                              ; back to the number's first byte
    CALL PrintLineNumber::PrintAtHl
    INC HL
    LD C,[HL]                           ; BC = the length
    INC HL
    LD B,[HL]
    INC HL
    LD DE,[PrintAddress]
    LD A,CURSOR_CODE
    LD [DE],A
    INC DE
    PUSH HL
    LD HL,29                            ; bytes for the machine's stack
    ADD HL,DE
    ADD HL,BC
    SBC HL,SP                           ; carry is clear
    POP HL
    RET NC                              ; it doesn't fit: an empty line
    LDIR
    EX DE,HL
    POP DE                              ; the return to <EditInput>
    CALL ClearStatement::SetStack       ; the end is where the copy ended
    JR FindCharacterBefore::Back
.endproc

;; The key NEWLINE: checks the line. Then it goes to the program, runs as a command or is the answer to INPUT.
;; Also: N_L_KEY (ZX81ROM)
.proc NewLineKey
    CALL ClearLowerLines
    LD HL,EditInput::Lower
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,Check
    LD HL,[EditLine]
    LD A,[HL]
    CP Token::COPY                      ; COPY needs the screen as it is
    JR Z,NotInput
    CALL ClearPrinterBuffer
    CALL ClearScreen
    ;; Also: STK_UPPER (ZX81ROM)
    NotInput:
    LD HL,NewLine::ListProgram
    ;; Also: NOW_SCAN (ZX81ROM)
    Check:
    PUSH HL                             ; an error in the line returns there
    CALL CheckLine
    POP HL
    CALL SetLetterMode
    CALL DeleteOne
    CALL GetEditedLineNumber            ; BC = its number
    JR NZ,Answer                        ; the answer to INPUT
    LD A,B
    OR C
    JP NZ,StoreLine                     ; it goes to the program
    DEC BC
    DEC BC
    LD [LineNumber],BC
    LD [IY+LowerLines-ErrorNumber],2
    LD DE,[DisplayFile]
    JR TestEmpty
    ;; Also: N_L_INP (ZX81ROM)
    Answer:
    CP NEWLINE
    JR Z,TestZero                       ; INPUT needs an answer
    LD BC,[SyntaxPointer]               ; the place for PRINT, which INPUT saved
    CALL SetScreenPosition
    LD DE,[NextProgramLine]
    LD [IY+LowerLines-ErrorNumber],2
    ;; Also: TEST_NULL (ZX81ROM)
    TestEmpty:
    RST $18                             ; DE = the line to go on with; for a command it is the program's end
    CP NEWLINE
    ;; Also: N_L_NULL (ZX81ROM)
    TestZero:
    JP Z,NewLine
    LD [IY+Flags-ErrorNumber],1<<RUNNING
    EX DE,HL
    ;; Runs the program from the line at HL on, after the statement at DE.
    ;; Also: NEXT_LINE (ZX81ROM)
    RunLine:
    LD [NextProgramLine],HL
    EX DE,HL
    CALL AdvanceText::SetPointer
    CALL CheckLine::RunLine
    ;; Where a statement returns to, and an error.
    StatementDone:
    RES TO_PRINTER,[IY+Flags-ErrorNumber]
    LD A,$C0
    LD [IY+ErrorPosition+1-ErrorNumber],A ; no place for the S
    CALL ClearStatement::ClearWorkspace
    RES INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    BIT NO_ERROR,[IY]
    JR Z,Stop
    LD HL,[NextProgramLine]
    AND [HL]                            ; the program's end has these bits
    JR NZ,Stop
    LD D,[HL]
    INC HL
    LD E,[HL]
    LD [LineNumber],DE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    ADD HL,DE
    CALL TestBreak                      ; carry = clear for BREAK
    JR C,RunLine
    LD HL,ErrorNumber
    BIT 7,[HL]
    JR Z,Stop
    LD [HL],ErrorCode::BREAK
    ;; Also: STOP_LINE (ZX81ROM)
    Stop:
    BIT BUFFER_EMPTY,[IY+PrinterColumn-ErrorNumber]
    CALL Z,PrintBuffer
    LD BC,1<<8|COLUMN_0                 ; the last line
    CALL SetScreenPosition
    LD A,[ErrorNumber]
    LD BC,[LineNumber]
    INC A
    JR Z,Report
    CP ErrorCode::STOP_STATEMENT+1
    JR NZ,SetContinue
    INC BC                              ; CONT goes on after a STOP
    ;; Also: CONTINUE (ZX81ROM)
    SetContinue:
    LD [ContinueLine],BC
    JR NZ,Report
    DEC BC                              ; the report has the STOP's line
    ;; Also: REPORT (ZX81ROM)
    Report:
    CALL PrintDigit
    LD A,'/'
    RST $10
    CALL PrintLineNumber
    CALL StartEditLine
    JP EditInput::WaitForKey
.endproc

;; Puts the edited line into the program, in place of one with the same number. A line with nothing but a number only
;; takes the old one out.
;; In: BC = the number; TextPointer = the text after it
;; Errors: Out of memory
;; Also: N_L_LINE (ZX81ROM)
.proc StoreLine
    LD [EditedLine],BC
    LD HL,[TextPointer]
    EX DE,HL
    LD HL,NewLine
    PUSH HL
    LD HL,[CalculatorStack]
    SBC HL,DE
    PUSH HL                             ; the text's length, with its <NEWLINE>
    PUSH BC
    CALL SetFast
    CALL ClearScreen
    POP HL
    CALL FindLine
    JR NZ,Insert                        ; there is no such line
    CALL FindNext
    CALL ClearScreen::Reclaim
    ;; Also: COPY_OVER (ZX81ROM)
    Insert:
    POP BC
    LD A,C
    DEC A
    OR B                                ; only the <NEWLINE>
    RET Z
    PUSH BC
    INC BC                              ; 4 more bytes for the number and the length
    INC BC
    INC BC
    INC BC
    DEC HL                              ; the byte before the line
    CALL MakeOneSpace::MakeRoom
    CALL RestoreSpeed
    POP BC
    PUSH BC
    INC DE
    LD HL,[CalculatorStack]             ; the text's end
    DEC HL
    LDDR
    LD HL,[EditedLine]
    EX DE,HL
    POP BC
    LD [HL],B
    DEC HL
    LD [HL],C
    DEC HL
    LD [HL],E
    DEC HL
    LD [HL],D
    RET
.endproc
