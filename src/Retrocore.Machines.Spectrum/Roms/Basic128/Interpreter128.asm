; retrocore: style=strict

;; The interpreter of 128 BASIC: checks a line's syntax, and runs a program, statement by statement.

;; Checks the edited line's syntax. An error goes to the address at <ErrorStack>.
;; Errors: Nonsense in BASIC, and those of the operands' routines
.proc CheckSyntax
    RES RUNNING,[IY+Flags-ErrorNumber]
    CallBasic Basic48::GetEditedLineNumber
    XOR A
    LD [StatementNumber],A
    DEC A
    LD [ErrorNumber],A
    JR NextStatement::Statement
.endproc

;; Goes through the statement after a colon.
.proc NextStatement
    RST $20
    Statement:
    CallBasic Basic48::ClearWorkspace
    INC [IY+StatementNumber-ErrorNumber]
    JP M,GetNumber::Nonsense            ; more than 127 statements
    RST $18
    LD B,0
    CP Control::ENTER
    JP Z,RemStatement::EndOfLine
    CP ':'
    JR Z,NextStatement                  ; an empty one
    LD HL,StatementDone
    PUSH HL
    LD C,A
    RST $20
    LD A,C
    SUB Token::DEF_FN
    JR NC,Keyword

    ; The two words of 128 BASIC are before the others.
    ADD A,Token::DEF_FN
    LD HL,SpectrumSyntax
    CP Token::SPECTRUM
    JR Z,ReadOperands::FromHl
    LD HL,PlaySyntax
    CP Token::PLAY
    JR Z,ReadOperands::FromHl
    JP GetNumber::Nonsense
    Keyword:
    LD C,A
    LD HL,SyntaxOffsets
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    JR ReadOperands::FromHl
.endproc

;; Goes through a statement's syntax: compares characters, and calls the routines of the operands.
;;
;; Every routine comes back here, up to the one that runs the statement.
.proc ReadOperands
    LD HL,[SyntaxPointer]
    FromHl:
    LD A,[HL]
    INC HL
    LD [SyntaxPointer],HL
    LD BC,ReadOperands
    PUSH BC
    LD C,A
    CP ' '
    JR NC,Character
    LD HL,OperandOffsets
    LD B,0
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    PUSH HL
    RST $18
    DEC B
    RET                                 ; goes to the operand's routine, with zero = clear
    Character:
    RST $18
    CP C
    JP NZ,GetNumber::Nonsense
    RST $20
    RET
.endproc

;; Where a statement's routine returns to.
;; Errors: BREAK into program, Statement lost
.proc StatementDone
    CALL TestBreak
    JR C,EndStatement                   ; always: <TestBreak> makes the error itself
    CALL RaiseError
    .byte ErrorCode::BREAK_INTO_PROGRAM
    ;; Ends a statement: goes on after it, or where <NewLineNumber> and <NewStatement> say. On the 128 and +2 the
    ;; other ROM comes here too.
    EndStatement:
    BIT NO_JUMP,[IY+NewStatement-ErrorNumber]
    JP NZ,EndOfStatement::NextOne
    LD HL,[NewLineNumber]
    BIT 7,H                             ; it isn't the edited line
    JR Z,JumpToLine
.endproc

;; Runs the edited line, from the statement in <NewStatement> on.
.proc RunLine
    LD HL,EDITED_LINE_NUMBER
    LD [LineNumber],HL
    LD HL,[WorkspaceStart]
    DEC HL                              ; HL = the line's end
    LD DE,[EditLine]
    DEC DE                              ; DE = the byte before the line
    LD A,[NewStatement]
    JR RemStatement::FromStatement
.endproc

;; Goes to a line of the program.
;; In: HL = its number
;; Errors: OK at the program's end, Statement lost
.proc JumpToLine
    CallBasic Basic48::FindLine
    LD A,[NewStatement]
    JR Z,RemStatement::AtLine           ; it is there
    AND A
    JR NZ,RemStatement::StatementLost   ; a statement of a line that isn't there
    LD B,A
    LD A,[HL]
    AND %11000000
    LD A,B
    JR Z,RemStatement::AtLine
    CALL RaiseError                     ; the program is at its end
    .byte ErrorCode::OK
.endproc

;; The statement REM: goes on with the next line.
.proc RemStatement
    POP BC                              ; the return to <StatementDone>
    ;; Goes on at the end of a line.
    EndOfLine:
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET Z                               ; the syntax is right
    LD HL,[NextLine]
    LD A,%11000000
    AND [HL]
    RET NZ                              ; the program's end
    XOR A
    ;; Runs a line.
    ;; In: HL = its address; A = the statement, 0 for the first
    AtLine:
    CP 1                                ; 0 is 1 too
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
    INC HL                              ; HL = the line's end, DE = the byte before its text
    ;; Runs a line from a statement on.
    ;; In: HL = its end; DE = the byte before its text; A = the statement
    FromStatement:
    LD [NextLine],HL
    EX DE,HL
    LD [TextPointer],HL
    LD D,A
    LD E,0
    LD [IY+NewStatement-ErrorNumber],$FF
    DEC D
    LD [IY+StatementNumber-ErrorNumber],D
    JP Z,NextStatement
    INC D
    CallBasic Basic48::FindStatement
    JR Z,EndOfStatement::NextOne
    StatementLost:
    CALL RaiseError
    .byte ErrorCode::STATEMENT_LOST
.endproc

;; Ends a statement's operands: goes on only if the program runs, and otherwise checks the next statement.
.proc EndOfStatement
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET NZ
    POP BC                              ; the returns to the statement's routine, and to <StatementDone>
    POP BC
    ;; Goes on after a statement's operands. On the 128 and +2 the other ROM comes here too.
    NextOne:
    RST $18
    CP Control::ENTER
    JR Z,RemStatement::EndOfLine
    CP ':'
    JP Z,NextStatement
    JP GetNumber::Nonsense
.endproc

;; The routines of the operands, by <SyntaxClass>, each as the distance to it from here.
OperandOffsets:
    .byte RunThere::NoOperand - *
    .byte GetVariable - *
    .byte GetExpression - *
    .byte RunThere - *
    .byte GetLetter - *
    .byte RunThere::Special - *
    .byte GetNumber - *
    .byte SetPermanentColor - *
    .byte GetTwoNumbers - *
    .byte GetColorsAndPoint - *
    .byte GetString - *
    .byte GetFileOperands - *
    .byte RunHere::NoOperand - *
    .byte RunHere - *
    .byte RunHere::Special - *

;; Runs a statement that has a routine in this ROM, whose address follows in the syntax. The first entry reads a number
;; first, or gives 0.
.proc RunHere
    CallBasic Basic48::GetNumberOrZero
    NoOperand:
    CP A                                ; zero = set
    Special:
    POP BC                              ; the return to <ReadOperands>
    CALL Z,EndOfStatement
    EX DE,HL
    LD HL,[SyntaxPointer]
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    PUSH BC
    RET
.endproc

;; Runs a statement that has its routine in the other ROM. The first entry reads a number first, or gives 0.
.proc RunThere
    CallBasic Basic48::GetNumberOrZero
    NoOperand:
    CP A                                ; zero = set
    Special:
    POP BC                              ; the return to <ReadOperands>
    CALL Z,EndOfStatement
    EX DE,HL
    LD HL,[SyntaxPointer]
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    PUSH HL
    LD HL,Done
    LD [ReturnAddress],HL
    .if MODEL = MODEL_PLUS3
    LD HL,ReturnToSyntaxRom
    .else
    LD HL,ReturnFromBasicRom
    .endif
    EX [SP],HL
    PUSH HL
    LD H,B
    LD L,C
    EX [SP],HL
    .if MODEL = MODEL_PLUS3
    PUSH AF
    PUSH BC
    DI
    JP SwapSyntaxRom
    .else
    JP SwapRom
    .endif
    Done:
    RET
.endproc

;; <SyntaxClass::VARIABLE>.
.proc GetVariable
    CallBasic Basic48::VariableToAssign
    RET
.endproc

;; <SyntaxClass::EXPRESSION>.
.proc GetExpression
    POP BC                              ; the return to <ReadOperands>
    CallBasic Basic48::AssignExpression
    CALL EndOfStatement
    RET
.endproc

;; <SyntaxClass::LETTER>.
.proc GetLetter
    CallBasic Basic48::LoopVariable
    RET
.endproc

;; Reads two numbers after the next character. It isn't used.
.proc NextTwoNumbers
    RST $20
.endproc

;; <SyntaxClass::TWO_NUMBERS>.
.proc GetTwoNumbers
    CallBasic Basic48::GetTwoNumbers
    RET
.endproc

;; <SyntaxClass::NUMBER>.
.proc GetNumber
    CallBasic Basic48::GetNumber
    RET
    ;; Reports the error Nonsense in BASIC.
    Nonsense:
    CALL RaiseError
    .byte ErrorCode::NONSENSE
.endproc

;; <SyntaxClass::STRING>.
.proc GetString
    CallBasic Basic48::GetString
    RET
.endproc

;; <SyntaxClass::COLOR>: does the statements INK to OVER, which set the permanent colors.
.proc SetPermanentColor
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RES LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    JR Z,OnlySyntax
    CallBasic Basic48::SetTemporaryColors
    OnlySyntax:
    POP AF                              ; the return to <ReadOperands>
    LD A,[SyntaxPointer]
    SUB InkSyntax+1-Token::INK & $FF
    CallBasic Basic48::TakeTemporaryColorSend
    CALL EndOfStatement
    LD HL,[TemporaryColors]
    LD [PermanentColors],HL             ; and <PermanentMask>
    LD HL,PrintFlags
    LD A,[HL]
    RLCA
    XOR [HL]
    AND %10101010                       ; the odd bits are the permanent ones
    XOR [HL]
    LD [HL],A
    RET
.endproc

;; <SyntaxClass::COLORS_AND_POINT>.
.proc GetColorsAndPoint
    CallBasic Basic48::ColorsAndPoint
    RET
.endproc

;; <SyntaxClass::TAPE>: does SAVE, LOAD, VERIFY and MERGE.
.proc GetFileOperands
    .if MODEL = MODEL_PLUS3
    JP FileStatement
    .else
    POP AF                              ; the return to <ReadOperands>
    LD A,[MachineFlags]
    AND %1111                           ; the statement isn't known yet
    LD [MachineFlags],A

    ; The low byte of the place in the syntax tells the statement: they are one byte apart.
    LD A,[SyntaxPointer]
    SUB <(SaveSyntax+1)
    LD [SyntaxPointer],A
    JP Z,SaveFlagged
    DEC A
    JP Z,LoadFlagged
    DEC A
    JP Z,VerifyFlagged
    JP MergeFlagged
    .endif
.endproc
