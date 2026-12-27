; retrocore: style=strict

;; An expression that is typed without a statement, in the editor or its calculator: its value is printed, and put where
;; the cursor is.

;; Calculates the edited line as an expression, and types its value.
;; Errors: Parameter error, for a string or anything after the expression, and those of the expression
.proc ShowExpression
    LD HL,EDITED_LINE_NUMBER
    LD [LineNumber],HL
    RES RUNNING,[IY+Flags-ErrorNumber]  ; only the syntax first
    CALL GoToLineStart
    CallBasic Basic48::Evaluate
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Z,Wrong                          ; it is a string
    RST $18
    CP Control::ENTER
    JR NZ,Wrong
    SET RUNNING,[IY+Flags-ErrorNumber]
    CALL GoToLineStart
    LD HL,Report
    LD [ErrorRoutine],HL
    CallBasic Basic48::Evaluate
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Z,Wrong
    LD DE,LastValue
    LD HL,[CalculatorTop]
    LD BC,NUMBER_SIZE
    OR A
    SBC HL,BC
    LDIR
    JP Print
    Wrong:
    CALL RaiseError
    .byte ErrorCode::PARAMETER_ERROR
    Print:
    LD A,Control::ENTER
    CALL TypeCharacter
    LD BC,1
    CallBasic Basic48::Restart30        ; HL = the workspace's end; what is printed goes before it
    LD [Cursor],HL
    PUSH HL
    LD HL,[CurrentChannel]
    PUSH HL
    LD A,WORKSPACE_STREAM
    CallBasic Basic48::OpenChannel
    CallBasic Basic48::PrintNumber
    POP HL
    CallBasic Basic48::OpenChannelSetChannel
    POP DE
    LD HL,[Cursor]
    AND A
    SBC HL,DE                           ; HL = the length, DE = the text
    Next:
    LD A,[DE]
    CALL TypeCharacter
    INC DE
    DEC HL
    LD A,H
    OR L
    JR NZ,Next
    RET
.endproc

;; Gives the editor a character, as if its key was pressed.
;; In: A = the character
;; Keeps: DE, HL
.proc TypeCharacter
    PUSH HL
    PUSH DE
    CALL UseEditorStack
    LD HL,EditorFlags
    RES LINE_CHANGED,[HL]
    PUSH AF
    LD A,SCREEN_STREAM
    CallBasic Basic48::OpenChannel
    POP AF
    .if MODEL = MODEL_PLUS3
    CallEditor EditorRom::DoKey
    .else
    CALL DoKey
    .endif
    LD HL,EditorFlags
    RES LINE_CHANGED,[HL]               ; the line isn't to be entered for this
    CALL UseBasicStack
    POP DE
    POP HL
    RET
.endproc

;; Goes to the first character of the edited line.
;; Out: A = the character
.proc GoToLineStart
    LD HL,[EditLine]
    DEC HL
    LD [TextPointer],HL
    RST $20
    RET
.endproc

;; Tests for a line with one statement, LET.
;; Out: zero = set if it is
.proc IsLetAlone
    CALL GoToLineStart
    CP Token::LET
    RET NZ
    LD HL,[TextPointer]
    Next:
    LD A,[HL]
    INC HL
    CP Control::ENTER
    RET Z
    CP ':'
    JR NZ,Next
    OR A                                ; more follows
    RET
.endproc

;; Tests for an operator, as <Operators> has them.
;; In: A = the character
;; Out: zero = set for one
.proc IsOperator
    LD B,A
    LD HL,Operators
    Next:
    LD A,[HL]
    INC HL
    OR A
    JR Z,NotFound
    CP B
    JR NZ,Next
    LD A,B                              ; zero = set
    RET
    NotFound:
    OR $FF
    LD A,B
    RET
.endproc

;; The operators that can follow a number.
Operators:
    .byte "+-*/^=><"
    .byte Token::LESS_EQUAL, Token::GREATER_EQUAL, Token::NOT_EQUAL, Token::OR, Token::AND
    .byte 0

;; Tests for a function's word.
;; In: A = the character
;; Out: zero = set for one
.proc IsFunction
    CP Token::RND
    JR C,No
    CP Token::BIN
    JR NC,No
    CP Token::AT
    JR Z,No
    CP Token::TAB
    JR Z,No
    CP A
    RET
    No:
    CP Token::RND                       ; zero = clear: RND itself doesn't come here
    RET
.endproc

;; Tests for a variable's letter, a number with a point or an exponent, or a whole number that an operator follows.
;;
;; So a whole number alone, or with other text after it, is a line for the program.
;; In: A = the line's first character
;; Out: zero = set if it is one
.proc IsNumberFirst
    LD B,A
    OR 1<<CASE_BIT
    CP 'a'
    JR C,NotLetter
    CP 'z'+1
    JR NC,NotLetter
    CP A
    RET
    NotLetter:
    LD A,B
    CP '.'
    RET Z
    CALL IsDigit128
    JR NZ,No
    NextDigit:
    RST $20
    CALL IsDigit128
    JR Z,NextDigit
    CP '.'
    RET Z
    CP 'E'
    RET Z
    CP 'e'
    RET Z
    JR IsOperator
    No:
    OR $FF
    RET
.endproc

;; Tests for a digit.
;; In: A = the character
;; Out: zero = set for one
.proc IsDigit128
    CP '0'
    JR C,No
    CP '9'+1
    JR NC,No
    CP A
    RET
    No:
    CP '0'
    RET
.endproc

;; The statement PLAY.
;;
;; There is no report for more than eight strings: the 128 and +2 show the copyright message, and the +2A and +3 `Bad
;; filename`.
;; Errors: Out of memory, the one for more than eight strings, and those of the strings
.proc PlayStatement
    LD B,0
    RST $18
    Next:
    PUSH BC
    CallBasic Basic48::GetString
    POP BC
    INC B
    CP ','
    JR NZ,HaveStrings
    RST $20
    JR Next
    HaveStrings:
    LD A,B
    CP MAX_STRINGS+1
    JR C,CountRight
    CALL RaiseError                     ; the text after that of the report `o`
    .byte $2B
    CountRight:
    CALL EndOfStatement
    JP PlayStrings
.endproc
