; retrocore: style=strict

;; DATA, READ and RESTORE.

.scope Data continued

;; RESTORE: makes READ go on with a line, or with the first one.
.proc RestoreStatement
    JR Z,Restore
    CALL Arguments::GetLineNumber
    PUSH HL
    CALL Program::FindLine
    DEC HL
    JR SetNext
.endproc

;; Makes READ start with the first line.
;; Keeps: HL
.proc Restore
    PUSH HL
    LD HL,[Memory::BeforeProgram]
    JR SetNext
.endproc

;; READ: gives the program's data to variables.
.proc Read
    PUSH HL
    LD HL,[Data::Next]
    Next:
    CALL FindItem
    EX [SP],HL
    CALL Variables::GetOrMake
    EX [SP],HL
    INC HL
.if MODEL = 464
    LD A,':'
    CALL Input::AssignItem
    DEC HL
.else
    LD A,Token::END_OF_STATEMENT        ; a colon ends an item too
    CALL Input::AssignItem
    LD A,[HL]
    CP Token::END_OF_STATEMENT+1
    JR C,IsRead
    CP ','
.endif
    JR Z,IsRead
    LD HL,[Line]                        ; the error is in the line with the data
    CALL Statements::SetLine
.if MODEL = 464
    LD E,Error::SYNTAX
    JP Errors::Raise
.else
    JP Errors::RaiseSyntaxError
.endif
    IsRead:
    EX [SP],HL
    CALL Statements::SkipComma
    EX [SP],HL
    JR C,Next                           ; more variables
    ; Falls into SetNext.
.endproc

;; In: HL = where READ goes on; on the stack: HL for the caller
.proc SetNext
    LD [Next],HL
    POP HL
    RET
.endproc

;; Goes to the next item.
;; In: HL = where READ is
;; Out: HL = the character before the item: a comma or DATA
;; Keeps: C, D, IX, IY
.proc FindItem
    LD A,[HL]
    CP ','
    RET Z
    NextStatement:
    CALL Program::SkipStatement
    OR A
    JR NZ,IsInLine
    INC HL
    LD A,[HL]
    INC HL
    OR [HL]
    INC HL
.if MODEL = 464
    LD E,Error::DATA_EXHAUSTED
.else
    LD A,4
.endif
    JP Z,Errors::Raise
    LD [Line],HL
    INC HL
    IsInLine:
    CALL Statements::GetNext
    CP Token::DATA
    JR NZ,NextStatement
    RET
.endproc

.endscope
