; retrocore: style=strict

;; The interpreter: goes from statement to statement, first to check their syntax and then to run them.
;;
;; The same routines do both. <RUNNING> of <Flags> is clear while a line is checked: expressions are read then but give
;; no value, and <EndOfStatement> goes on to the next statement before the routine does anything.

;; Checks the syntax of the edited line.
;;
;; Numbers in it get their hidden forms as they are read.
;; Out: ErrorNumber = the error, or $FF
;; Errors: Nonsense in BASIC, Out of memory
;; Also: LINE_SCAN (SPECROM)
.proc CheckLine
    RES RUNNING,[IY+Flags-ErrorNumber]
    CALL GetEditedLineNumber
    XOR A
    LD [StatementNumber],A
    DEC A
    LD [ErrorNumber],A
    JR NextStatement::RunOne
.endproc

;; Runs or checks the statement after the character at <TextPointer>.
;; Also: STMT_LOOP (SPECROM)
.proc NextStatement
    RST $20
    ;; Runs or checks the one at <TextPointer>.
    ;; Also: STMT_L_1 (SPECROM)
    RunOne:
    CALL ClearWorkspace
    INC [IY+StatementNumber-ErrorNumber]
    JP M,GetNumber::Nonsense            ; there are more than 127
    RST $18
    LD B,0
    CP Control::ENTER
    JR Z,EndOfLine
    CP ':'
    JR Z,NextStatement
    LD HL,StatementDone
    PUSH HL
    LD C,A
    RST $20
    LD A,C
    SUB Token::DEF_FN
    JP C,GetNumber::Nonsense            ; it isn't a statement's keyword
    LD C,A
    LD HL,SyntaxOffsets
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    JR GetItem
    ;; Also: SCAN_LOOP (SPECROM)
    NextItem:
    LD HL,[SyntaxPointer]
    ;; Also: GET_PARAM (SPECROM)
    GetItem:
    LD A,[HL]
    INC HL
    LD [SyntaxPointer],HL
    LD BC,NextItem                      ; each item's routine returns to it
    PUSH BC
    LD C,A
    CP ' '
    JR NC,Separator
    LD HL,OperandOffsets
    LD B,0
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    PUSH HL
    RST $18                             ; A = the character
    DEC B                               ; zero = clear; B = $FF
    RET                                 ; goes to the operand's routine
    ;; Also: SEPARATOR (SPECROM)
    Separator:
    RST $18
    CP C
    JP NZ,GetNumber::Nonsense
    RST $20
    RET
.endproc

;; Where a statement that has run returns to: goes on with the next one, or with where a jump goes.
;; Errors: BREAK into program
;; Also: STMT_RET (SPECROM)
.proc StatementDone
    CALL TestBreak
    JR C,TestJump
    ;; Also: REPORT_L (SPECROM)
    Break:
    RST $08
    .byte ErrorCode::BREAK_INTO_PROGRAM
    ;; Also: STMT_R_1 (SPECROM)
    TestJump:
    .if MODEL = MODEL_48K
    BIT NO_JUMP,[IY+NewStatement-ErrorNumber]
    .else
    CALL FinishStatement                ; in 128 BASIC it doesn't return
    NOP                                 ; only fills the place of the 48K's longer code
    .endif
    JR NZ,AfterStatement                ; there is no jump
    LD HL,[NewLineNumber]
    BIT 7,H
    JR Z,GoToLine                       ; it isn't to the edited line
.endproc

;; Runs the edited line, from the statement in <NewStatement>.
;; Also: LINE_RUN (SPECROM)
.proc RunEditedLine
    LD HL,EDITED_LINE_NUMBER
    LD [LineNumber],HL
    LD HL,[WorkspaceStart]
    DEC HL                              ; HL = the end of the line
    LD DE,[EditLine]
    DEC DE                              ; DE = the byte before it
    LD A,[NewStatement]
    JR StartLine
.endproc

;; Goes to the line in HL, and its statement in <NewStatement>.
;; Errors: OK, if it is past the program's end; Statement lost
;; Also: LINE_NEW (SPECROM)
.proc GoToLine
    CALL FindLine
    LD A,[NewStatement]
    JR Z,EndOfLine::UseLine             ; there is a line with this number
    AND A
    JR NZ,StartLine::StatementLost      ; its statement can't be there
    LD B,A
    LD A,[HL]
    AND $C0
    LD A,B
    JR Z,EndOfLine::UseLine             ; the line after it will do
    ;; Also: REPORT_0 (SPECROM)
    EndOfProgram:
    RST $08
    .byte ErrorCode::OK
.endproc

;; The statement REM: goes past the rest of the line.
;; Also: REM (SPECROM)
.proc RemStatement
    POP BC                              ; the return to StatementDone
.endproc

;; Goes on with the next line, or ends the check of one.
;; Also: LINE_END (SPECROM)
.proc EndOfLine
    CALL IsRunning
    RET Z
    LD HL,[NextLine]
    LD A,$C0
    AND [HL]
    RET NZ                              ; the program is at an end
    XOR A                               ; its first statement
    ;; Goes on with the line at HL, at the statement in A.
    ;; Also: LINE_USE (SPECROM)
    UseLine:
    CP 1                                ; 0 is the first, too
    ADC A,0
    LD D,[HL]
    INC HL
    LD E,[HL]
    LD [LineNumber],DE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    ADD HL,DE
    INC HL                              ; HL = the next line, DE = the byte before this one's text
.endproc

;; Starts a line that has been found.
;; In: DE = the byte before its text; HL = the line after it; A = the statement
;; Errors: Statement lost
;; Also: NEXT_LINE (SPECROM)
.proc StartLine
    LD [NextLine],HL
    EX DE,HL
    LD [TextPointer],HL
    LD D,A
    LD E,0
    LD [IY+NewStatement-ErrorNumber],$FF ; the jump is done
    DEC D
    LD [IY+StatementNumber-ErrorNumber],D
    JP Z,NextStatement
    INC D
    CALL FindStatement
    JR Z,AfterStatement
    ;; Also: REPORT_N (SPECROM)
    StatementLost:
    RST $08
    .byte ErrorCode::STATEMENT_LOST
.endproc

;; Checks that a statement ends here. While it runs, this only returns.
;;
;; While the syntax is checked, it goes on with the next statement, and doesn't return.
;; Errors: Nonsense in BASIC
;; Also: CHECK_END (SPECROM)
.proc EndOfStatement
    CALL IsRunning
    RET NZ
    POP BC                              ; this return, and the one to StatementDone
    POP BC
.endproc

;; Goes on after a statement, at its `:` or the line's end.
;; Errors: Nonsense in BASIC
;; Also: STMT_NEXT (SPECROM)
.proc AfterStatement
    .if MODEL = MODEL_48K
    RST $18
    CP Control::ENTER
    .else
    CALL GoToNextStatement              ; in 128 BASIC it doesn't return
    .endif
    JR Z,EndOfLine
    CP ':'
    JP Z,NextStatement
    JP GetNumber::Nonsense
.endproc
