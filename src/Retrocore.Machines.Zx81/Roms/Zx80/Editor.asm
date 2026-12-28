; retrocore: style=strict

;; The editor: the listing with the line that is typed below it, and the keys.
;;
;; The cursor is a character of the line, <CURSOR_CODE>. The line's syntax is checked after each key, and an S shows at
;; <ErrorPosition>, where BASIC doesn't understand it. NEWLINE does nothing then.
;;
;; The routines for the screen have their own values in the other set of registers: DE' = where the next character goes,
;; B' = the lines left with this one, and C' = the column as in <PrintColumn>.

;; Starts an empty line.
.proc NewLine
    LD HL,[EditLine]
    LD [HL],CURSOR_CODE
    INC HL
    LD [HL],NEWLINE
    INC HL
    LD [DisplayFile],HL
    LD [IY+LowerLines-ErrorNumber],2
    ;; Shows the program from <TopLine> on, so that <EditedLine> is in it.
    ListProgram:
    CALL ClearScreen
    EX DE,HL                            ; DE = where the text goes
    LD A,B                              ; B = <TEXT_LINES> less 1
    SUB [IY+LowerLines-ErrorNumber]
    JR C,ShowLowerLines::Show
    INC A
    LD B,A
    EXX
    LD HL,[EditedLine]
    LD DE,[TopLine]
    SBC HL,DE
    EX DE,HL
    JR NC,FindTop                       ; the top line isn't after the current one
    ADD HL,DE                           ; HL = the current line
    LD [TopLine],HL
    FindTop:
    CALL FindLine
    LD E,0                              ; no line before the current one is listed yet
    List:
    CALL ListLine
    JR C,List
    DEC E                               ; it is 1 if the screen was full before the current line's end
    JR NZ,ShowLowerLines
    PUSH HL                             ; where the listing ended
    LD HL,[EditedLine]
    CALL FindLine
    POP HL
    AND A
    SBC HL,DE                           ; against the line before the current one
    LD HL,TopLine
    JR NC,DownKey::NextLine             ; the top line goes down by one

    ; The line before the current one becomes the top line: far away, a listing would take long.
    EX DE,HL
    LD A,[HL]
    INC HL
    LDI
    LD [DE],A                           ; a line's number has its high byte first
    Again:
    JR ListProgram
.endproc

;; The key down: goes to the next line of the program.
.proc DownKey
    LD HL,EditedLine
    ;; Sets a variable to the program's line after its own.
    ;; In: HL = the variable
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
    SetLine:
    BIT INPUT_MODE,[IY+InputFlags-ErrorNumber]
    JR NZ,ShowLowerLines::Show
    LD [HL],D
    DEC HL
    LD [HL],E
    JR NewLine::ListProgram
.endproc

;; Ends the listing with empty lines, and goes on with the line that is typed.
.proc ShowLowerLines
    CALL FillScreen
    LD [LowerLinesStart],DE
    ;; Checks the line, shows it, and gets the next key.
    Show:
    LD [IY+Flags-ErrorNumber],1<<NO_LEADING_SPACE ; <RUNNING> is clear
    LD HL,[EditLine]
    CALL CheckLine
    LD DE,[LowerLinesStart]
    LD B,[IY+LowerLines-ErrorNumber]
    LD C,1                              ; as if the line were full: the first character ends it and starts the next one
    EXX
    LD HL,[EditLine]
    CALL ListLine::Text
    JR C,WaitForKey                     ; it fits
    LD HL,LowerLines
    INC [HL]
    LD A,TEXT_LINES
    CP [HL]
    JR NC,NewLine::Again                ; the listing gets a line less
    LD [HL],A                           ; no more than that
    WaitForKey:
    CALL FillScreen
    CALL ShowPictures::FirstPicture

    ; The key's number: 1 to 39 for its place in <PlainKeys>, and 39 more with SHIFT.
    SRA B                               ; carry = clear for SHIFT
    SBC A,A
    OR KEYS-1
    LD L,5                              ; the keys of a half row
    SUB L
    Count:
    ADD A,L
    SCF
    RR C
    JR C,Count                          ; until the 0 is found, first the half row's in C, and then the key's in B
    INC C
    JR NZ,Show                          ; there is another 0: several keys
    LD C,B
    DEC L
    LD L,1                              ; and a second time, a key at once
    JR NZ,Count
    LD HL,PlainKeys-1
    LD E,A
    ADD HL,DE
    LD A,[HL]
    BIT KEYWORD_MODE,[IY+Flags-ErrorNumber]
    JR Z,HaveCode                       ; it isn't K mode
    ADD A,Token::LIST-'A'               ; a letter becomes the word of its key
    CP Token::LIST
    JR NC,HaveCode
    LD A,[HL]
    HaveCode:
    CP $C0                              ; parity = even, the overflow, for the keys' codes, $70 to $77
    JP PE,GoToKeyRoutine
    LD HL,[Cursor]
    LD BC,1
    CALL MakeRoom
    LD [DE],A                           ; the room is one byte
    Back:
    JR Show
    GoToKeyRoutine:
    LD E,A
    LD HL,EditKeyRoutines-2*Key::UP
    ADD HL,DE
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    LD HL,[Cursor]
    RET                                 ; goes to the key's routine, with HL = the cursor
.endproc

;; Takes a byte out of the line.
;; In: HL = the byte
.proc DeleteOne
    LD BC,1
    JP Reclaim
.endproc

;; The routines for the keys from <Key::UP> on, which give no character.
EditKeyRoutines:
    .word UpKey                         ; UP
    .word DownKey                       ; DOWN
    .word LeftKey                       ; LEFT
    .word RightKey                      ; RIGHT
    .word HomeKey                       ; HOME
    .word EditKey                       ; EDIT
    .word NewLineKey                    ; NEWLINE
    .word RuboutKey                     ; RUBOUT

;; The key left: exchanges the cursor and the character before it.
;; In: HL = the cursor
.proc LeftKey
    CALL TestStart
    DEC HL
    DEC HL
.endproc

;; The key right: exchanges the cursor and the character after it.
;; In: HL = the cursor, or for <LeftKey> two before it
.proc RightKey
    INC HL
    LD A,[HL]
    CP NEWLINE
    JR Z,TestStart::Back
    LD [HL],CURSOR_CODE
    LD HL,[Cursor]
    LD [HL],A
    JR ShowLowerLines::Back
.endproc

;; The key RUBOUT: takes out the character before the cursor.
;; In: HL = the cursor
.proc RuboutKey
    CALL TestStart
    DEC HL
    CALL DeleteOne
    JR ShowLowerLines::Back
.endproc

;; Ends the key's routine if the cursor is the line's first character.
;; Keeps: BC, HL
.proc TestStart
    LD DE,[EditLine]
    LD A,[DE]
    CP CURSOR_CODE
    RET NZ
    POP DE                              ; the return to the key's routine
    Back:
    JR ShowLowerLines::Back
.endproc

;; The key up: goes to the line before in the program.
.proc UpKey
    LD HL,[EditedLine]
    CALL FindLine
    EX DE,HL
    CALL LineBefore::GetLineNumber      ; the number of the line before
    SetLine:
    LD HL,EditedLine+1
    JP DownKey::SetLine
.endproc

;; The key HOME: goes to the program's start.
.proc HomeKey
    LD DE,0
    JR UpKey::SetLine
.endproc

;; Goes on with the line before, for <LineBefore::GetLineNumber>.
.proc LineBefore
    EX DE,HL
    LD DE,HomeKey+1                     ; two bytes of 0, for a program without lines
    ;; Gets a line's number.
    ;; In: HL = the line; DE = the line before
    ;; Out: DE = the number, or that of the line before if HL is past the last line; HL = the address of its low byte
    GetLineNumber:
    LD A,[HL]
    AND $C0
    JR NZ,LineBefore                    ; it is past the program's end
    LD D,[HL]
    INC HL
    LD E,[HL]
    RET
.endproc

;; The key EDIT: copies the program's current line to the edited one.
.proc EditKey
    LD C,0                              ; the text that is printed has no lines
    LD DE,[EditLine]                    ; the line is made as text in the place of <EditLine>
    EXX
    LD HL,[EditedLine]
    CALL FindLine
    CALL LineBefore::GetLineNumber
    LD A,D
    OR E
    JP Z,NewLine                        ; there is no program
    DEC HL                              ; back to the number's first byte
    CALL PrintLineNumber
    DEC HL
    CALL FindNext
    INC HL                              ; the text
    INC HL
    DEC BC
    DEC BC
    EXX                                 ; DE = the end of the number
    PUSH DE
    EXX
    POP DE
    LD A,CURSOR_CODE
    LD [DE],A
    INC DE
    PUSH HL
    LD HL,34                            ; bytes for the machine's stack
    ADD HL,DE
    ADD HL,BC
    SBC HL,SP
    JR NC,TestStart::Back               ; it doesn't fit, and HL stays on the stack
    POP HL
    LDIR
    LD [DisplayFile],DE
    JP NewLine::ListProgram
.endproc
