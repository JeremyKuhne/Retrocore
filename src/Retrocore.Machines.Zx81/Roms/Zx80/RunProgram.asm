; retrocore: style=strict

;; The key NEWLINE: runs a command and the program, takes the answer to INPUT, and puts a line into the program.

;; The key NEWLINE. A line with an error stays as it is.
.proc NewLineKey
    LD HL,[ErrorPosition]
    LD A,H
    OR L
    JR NZ,TestStart::Back               ; there is an S in the line
    LD HL,[Cursor]
    CALL DeleteOne                      ; takes the cursor out
    LD HL,[EditLine]
    LD [TextPointer],HL
    CALL GetCharacter
    BIT INPUT_MODE,[IY+InputFlags-ErrorNumber]
    JR NZ,Run                           ; the answer to INPUT
    CALL ReadNumber                     ; the line's number, in the other HL
    EXX                                 ; HL = the number, and the other set's HL the text's place
    LD A,H
    OR L
    JP NZ,StoreLine                     ; it goes to the program
    DEC HL
    DEC HL
    LD [LineNumber],HL                  ; -2: a command has no line
    CALL ClearScreen
    EXX
    LD A,[HL]
    CP NEWLINE
    JP Z,NewLine                        ; an empty line
    Run:
    LD [IY],ErrorCode::OK
    LD [IY+Flags-ErrorNumber],(1<<RUNNING)|(1<<GO_TO) ; after it, the program goes on at <LineNumber>, if there is one
    ;; Runs the program from a line on.
    ;; In: HL = the line's text
    RunLine:
    CALL CheckLine
    CALL ClearWorkspace
    LD DE,[LineNumber]
    LD HL,InputFlags
    BIT INPUT_MODE,[HL]
    JR Z,StatementDone
    RES INPUT_MODE,[HL]
    INC DE                              ; the program goes on after the INPUT
    StatementDone:
    BIT NO_ERROR,[IY]
    JR Z,Stop
    LD HL,Flags
    BIT GO_TO,[HL]
    RES GO_TO,[HL]
    LD HL,[TextPointer]                 ; the end of the line
    INC HL
    JR Z,TestEnd                        ; the next line; `INC` and `LD` keep the zero of `BIT`
    EX DE,HL
    LD A,H
    AND $C0
    JR NZ,Stop                          ; it isn't a line's number, but a command's
    CALL FindLine
    TestEnd:
    LD A,[HL]
    AND $C0
    JR NZ,Stop                          ; the program's end has these bits
    LD D,[HL]
    INC HL
    LD E,[HL]
    LD [LineNumber],DE
    INC HL
    LD A,SPACE_ROW
    IN A,[KeyboardPort]
    RRA
    JR C,RunLine                        ; no BREAK
    ;; Shows the report, and waits for a key.
    Stop:
    CALL LoadPrintPlace                 ; loads the place for PRINT; it returns here, as <RUNNING> is set
    CALL FillScreen
    LD BC,(1<<8)|SCREEN_COLUMNS         ; the last line
    EXX
    LD A,[ErrorNumber]
    LD BC,[LineNumber]
    INC A
    JR Z,Report                         ; it is OK
    CP ErrorCode::STOP_STATEMENT+1
    JR NZ,SetContinue
    INC BC                              ; CONTINUE goes on after a STOP
    SetContinue:
    LD [ContinueLine],BC
    JR NZ,Report
    DEC BC                              ; the report has the STOP's line
    Report:
    CALL PrintPlace::PrintDigit
    LD A,'/'
    RST $10
    CALL PrintNumber
    CALL FillScreen
    CALL ShowPictures::FirstPicture
    JP NewLine
.endproc

;; Puts the edited line into the program, in place of one with the same number. A line with nothing but a number only
;; takes the old one out.
;; In: HL = the number; HL' = the text after its digits, with any spaces that follow them
;; Errors: Out of memory
.proc StoreLine
    LD [EditedLine],HL
    EXX
    EX DE,HL                            ; DE = the text
    CALL ClearScreen
    SBC HL,DE                           ; HL = the text's length with its <NEWLINE>, and 1 more
    EXX
    CALL FindLine
    PUSH HL                             ; the line's place
    JR NZ,Insert                        ; there is no such line
    CALL FindNext
    CALL Reclaim
    Insert:
    EXX
    INC HL                              ; a byte more, so that there are 2 for the number
    LD B,H
    LD C,L
    LD A,L
    SUB 3
    OR H                                ; zero = set if there is only the <NEWLINE>, and carry = clear
    CALL NZ,TestRoom
    POP HL
    JR NC,Done                          ; nothing to insert, or no room
    PUSH BC
    DEC HL                              ; the byte before the line
    CALL MakeRoom
    INC DE
    LD HL,[DisplayFile]
    DEC HL                              ; the <NEWLINE>
    POP BC
    DEC BC
    LDDR
    LD HL,[EditedLine]
    EX DE,HL
    LD [HL],D
    INC HL
    LD [HL],E
    Done:
    JP NewLine
.endproc
