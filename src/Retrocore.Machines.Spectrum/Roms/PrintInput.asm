; retrocore: style=strict

;; The statements PRINT, LPRINT and INPUT.

;; The statement LPRINT.
;; Also: LPRINT (SPECROM)
.proc LprintStatement
    LD A,PRINTER_STREAM
    JR PrintStatement::ToStream
.endproc

;; The statement PRINT.
;; Also: PRINT (SPECROM)
.proc PrintStatement
    LD A,SCREEN_STREAM
    ;; Does it to the stream in A.
    ;; Also: PRINT_1 (SPECROM)
    ToStream:
    CALL IsRunning
    CALL NZ,OpenChannel
    CALL SetTemporaryColors
    CALL PrintItems
    CALL EndOfStatement
    RET
.endproc

;; Prints the items of a PRINT, or of an INPUT's brackets, to the end of the statement or a `)`.
;; Also: PRINT_2 (SPECROM)
.proc PrintItems
    RST $18
    CALL TestPrintEnd
    JR Z,TestEnd
    ;; Also: PRINT_3 (SPECROM)
    NextItem:
    CALL PrintSeparator
    JR Z,NextItem
    CALL PrintItem
    CALL PrintSeparator
    JR Z,NextItem
    ;; Also: PRINT_4 (SPECROM)
    TestEnd:
    CP ')'                              ; no new line after the last item in brackets
    RET Z
    ;; Starts a new line, if the program runs.
    ;; Also: PRINT_CR (SPECROM)
    NewLine:
    CALL ReturnUnlessRunning
    LD A,Control::ENTER
    RST $10
    RET
.endproc

;; Prints an item: AT, TAB, a color, a stream or an expression.
;; Also: PR_ITEM_1 (SPECROM)
.proc PrintItem
    RST $18
    CP Token::AT
    JR NZ,TestTab
    CALL NextTwoNumbers
    CALL ReturnUnlessRunning
    CALL GetCoordinates
    LD A,Control::AT
    JR SendTwo
    ;; Also: PR_ITEM_2_ (SPECROM)
    TestTab:
    CP Token::TAB
    JR NZ,TestColor
    RST $20
    CALL GetNumber
    CALL ReturnUnlessRunning
    CALL GetWord
    LD A,Control::TAB
    ;; Sends A, C and B.
    ;; Also: PR_AT_TAB (SPECROM)
    SendTwo:
    RST $10
    LD A,C
    RST $10
    LD A,B
    RST $10
    RET
    ;; Also: PR_ITEM_3_ (SPECROM)
    TestColor:
    CALL TakeTemporaryColor
    RET NC                              ; it was a color
    CALL SelectStream
    RET NC                              ; it was a stream
    CALL Evaluate
    CALL ReturnUnlessRunning
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    CALL Z,PopFive                      ; a string: DE = its text, BC = its length
    JP NZ,PrintNumber
.endproc

;; Prints a string.
;; In: DE = the text; BC = its length
;; Also: PR_STRING (SPECROM)
.proc PrintString
    LD A,B
    OR C
    DEC BC
    RET Z
    LD A,[DE]
    INC DE
    RST $10
    JR PrintString
.endproc

;; Tests whether a character ends a PRINT: `)`, `:` or the line's end.
;; In: A = the character
;; Out: zero = set if it does
;; Also: PR_END_Z (SPECROM)
.proc TestPrintEnd
    CP ')'
    RET Z
    ;; Without the `)`.
    ;; Also: PR_ST_END (SPECROM)
    OrStatementEnd:
    CP Control::ENTER
    RET Z
    CP ':'
    RET
.endproc

;; Does what a `;`, `,` or `'` between items asks for.
;;
;; At the end of the items it returns to the caller's caller.
;; Out: zero = set if there was one, and an item can follow
;; Also: PR_POSN_1 (SPECROM)
.proc PrintSeparator
    RST $18
    CP ';'
    JR Z,Next
    CP ','
    JR NZ,TestApostrophe
    CALL IsRunning
    JR Z,Next
    LD A,Control::COMMA
    RST $10
    JR Next
    ;; Also: PR_POSN_2 (SPECROM)
    TestApostrophe:
    CP $27                              ; `'`
    RET NZ
    CALL PrintItems::NewLine
    ;; Also: PR_POSN_3 (SPECROM)
    Next:
    RST $20
    CALL TestPrintEnd
    JR NZ,Found
    POP BC                              ; the return
    ;; Also: PR_POSN_4 (SPECROM)
    Found:
    CP A                                ; zero = set
    RET
.endproc

;; Takes a `#` and its stream's number, and selects the stream.
;; Out: carry = set if there is no `#`
;; Errors: Integer out of range, Invalid stream
;; Also: STR_ALTER (SPECROM)
.proc SelectStream
    CP '#'
    SCF
    RET NZ
    RST $20
    CALL GetNumber
    AND A                               ; carry = clear, for the check of the syntax
    CALL ReturnUnlessRunning
    CALL GetByte
    CP STREAMS
    JP NC,OpenChannel::InvalidStream
    CALL OpenChannel
    AND A
    RET
.endproc

;; The statement INPUT.
;; Errors: those of the expressions; STOP in INPUT
;; Also: INPUT (SPECROM)
.proc InputStatement
    CALL IsRunning
    JR Z,Start
    LD A,LOWER_CHANNEL_STREAM
    CALL OpenChannel
    CALL ClearLowerScreen
    ;; Also: INPUT_1 (SPECROM)
    Start:
    LD [IY+ScreenFlags-ErrorNumber],1<<LOWER_SCREEN ; and its other flags are clear
    CALL NextItem
    CALL EndOfStatement
    ;; 128 BASIC, in the other ROM, starts here.
    Finish:
    LD BC,[PrintColumn]
    LD A,[LowerLines]
    CP B
    JR C,SetPosition                    ; the PRINT position is above the lower screen
    LD C,COLUMN_0
    LD B,A
    ;; Also: INPUT_2 (SPECROM)
    SetPosition:
    LD [PrintColumn],BC
    LD A,25
    SUB B
    LD [ScrollCount],A                  ; lines to scroll before it asks
    RES LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    CALL SetPlace
    JP ClearLowerScreen
    ;; Does the items of an INPUT.
    ;; Also: IN_ITEM_1 (SPECROM)
    NextItem:
    CALL PrintSeparator
    JR Z,NextItem
    CP '('
    JR NZ,TestLine
    RST $20
    CALL PrintItems
    RST $18
    CP ')'
    JP NZ,GetNumber::Nonsense
    RST $20
    JP AfterItem
    ;; Also: IN_ITEM_2 (SPECROM)
    TestLine:
    CP Token::LINE
    JR NZ,TestVariable
    RST $20
    CALL VariableToAssign
    SET INPUT_LINE,[IY+AssignmentFlags-ErrorNumber]
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JP NZ,GetNumber::Nonsense           ; LINE is for strings only
    JR Prompt
    ;; Also: IN_ITEM_3 (SPECROM)
    TestVariable:
    CALL IsLetter
    JP NC,PrintIt                       ; it isn't a variable: it prints
    CALL VariableToAssign
    RES INPUT_LINE,[IY+AssignmentFlags-ErrorNumber]
    ;; Also: IN_PROMPT (SPECROM)
    Prompt:
    CALL IsRunning
    JP Z,AfterItem
    CALL ClearWorkspace
    LD HL,AssignmentFlags
    RES 6,[HL]                          ; a string, so far
    SET 5,[HL]
    LD BC,1
    BIT 7,[HL]
    JR NZ,AddRoom
    LD A,[Flags]
    AND 1<<IS_NUMBER
    JR NZ,SetType
    LD C,3                              ; two quotes
    ;; Also: IN_PR_1 (SPECROM)
    SetType:
    OR [HL]
    LD [HL],A                           ; INPUT_NUMERIC has the same place
    ;; Also: IN_PR_2 (SPECROM)
    AddRoom:
    RST $30
    LD [HL],Control::ENTER
    LD A,C
    RRCA
    RRCA                                ; carry = set for 3
    JR NC,Edit
    LD A,'"'
    LD [DE],A
    DEC HL
    LD [HL],A
    ;; Also: IN_PR_3 (SPECROM)
    Edit:
    LD [Cursor],HL
    BIT INPUT_LINE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,EditLine
    LD HL,[TextPointer]
    PUSH HL
    LD HL,[ErrorStack]
    PUSH HL
    ;; The error's return: an error in what was typed only shows its place, and the editing goes on.
    ;; Also: IN_VAR_1 (SPECROM)
    Again:
    LD HL,Again
    PUSH HL
    BIT USING_K_CHANNEL,[IY+MoreFlags-ErrorNumber]
    JR Z,EditValue                      ; another channel's errors aren't caught
    LD [ErrorStack],SP
    ;; Also: IN_VAR_2 (SPECROM)
    EditValue:
    LD HL,[WorkspaceStart]
    CALL RemoveNumbers
    LD [IY],$FF
    CALL EditText
    RES RUNNING,[IY+Flags-ErrorNumber]
    CALL AssignInput                    ; checks it first
    JR Typed
    ;; Also: IN_VAR_3 (SPECROM)
    EditLine:
    CALL EditText
    ;; Also: IN_VAR_4 (SPECROM)
    Typed:
    LD [IY+Cursor+1-ErrorNumber],0
    CALL TestKeyboardChannel
    JR NZ,AssignValue                   ; the line was typed to another channel
    CALL ShowInput
    LD BC,[EditColumn]
    CALL SetPlace
    ;; Also: IN_VAR_5 (SPECROM)
    AssignValue:
    LD HL,AssignmentFlags
    RES 5,[HL]
    BIT 7,[HL]
    RES 7,[HL]
    JR NZ,AssignLine
    POP HL                              ; the return to Again, and the errors' address
    POP HL
    LD [ErrorStack],HL
    POP HL
    LD [ErrorPosition],HL
    SET RUNNING,[IY+Flags-ErrorNumber]
    CALL AssignInput
    LD HL,[ErrorPosition]
    LD [IY+ErrorPosition+1-ErrorNumber],0
    LD [TextPointer],HL
    JR AfterItem
    ;; Also: IN_VAR_6 (SPECROM)
    AssignLine:
    LD HL,[CalculatorStack]
    LD DE,[WorkspaceStart]
    SCF                                 ; without the ENTER
    SBC HL,DE
    LD B,H
    LD C,L
    CALL PushPart::PushString
    CALL Assign
    JR AfterItem
    ;; Also: IN_NEXT_1 (SPECROM)
    PrintIt:
    CALL PrintItem
    ;; Also: IN_NEXT_2_ (SPECROM)
    AfterItem:
    CALL PrintSeparator
    JP Z,NextItem
    RET
.endproc

;; Checks what was typed as an expression, or assigns it if the program runs.
;; Errors: Nonsense in BASIC, STOP in INPUT
;; Also: IN_ASSIGN (SPECROM)
.proc AssignInput
    LD HL,[WorkspaceStart]
    LD [TextPointer],HL
    RST $18
    CP Token::STOP
    JR Z,Stop
    LD A,[AssignmentFlags]
    CALL AssignExpression::WithType
    RST $18
    CP Control::ENTER
    RET Z
    RST $08
    .byte ErrorCode::NONSENSE
    ;; Also: IN_STOP (SPECROM)
    Stop:
    CALL IsRunning
    RET Z
    ;; Also: REPORT_H (SPECROM)
    StopInInput:
    RST $08
    .byte ErrorCode::STOP_IN_INPUT
.endproc

;; Tests whether the current channel is the keyboard's.
;; Out: zero = set if it is
;; Also: IN_CHAN_K (SPECROM)
.proc TestKeyboardChannel
    LD HL,[CurrentChannel]
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    CP 'K'
    RET
.endproc
