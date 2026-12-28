; retrocore: style=strict

;; The interpreter: checks the syntax of a line, and runs its statement. A line has only one, but for the one after
;; THEN.
;;
;; The same routines do both. <RUNNING> of <Flags> is clear while a line is checked: expressions are read then but give
;; no value, and <EndOfStatement> ends the check before the routine does anything.

;; Checks the syntax of the edited line, or the answer to INPUT.
;;
;; Numbers in it get their hidden forms as they are read. An error goes to where <ErrorStack> says.
;; Errors: Nonsense, Out of memory
;; Also: LINE_SCAN (ZX81ROM)
.proc CheckLine
    LD [IY+Flags-ErrorNumber],1<<NO_LEADING_SPACE ; <RUNNING> is clear
    CALL GetEditedLineNumber
    ;; Runs or checks a line's statement, or assigns the answer to INPUT.
    ;; In: A = the first character
    ;; Also: LINE_RUN (ZX81ROM)
    RunLine:
    CALL ClearCalculator
    LD HL,ErrorNumber
    LD [HL],ErrorCode::OK
    LD HL,AssignmentFlags
    BIT 5,[HL]
    JR Z,RunStatement
    CP Token::STOP
    LD A,[HL]                           ; the type that is asked for
    JP NZ,ExpressionToAssign::WithType
    CALL IsRunning
    RET Z
    RST $08                             ; STOP as the answer ends the program
    .byte ErrorCode::BREAK
    ;; The statement STOP.
    ;; Errors: STOP
    ;; Also: STOP (ZX81ROM)
    StopStatement:
    RST $08
    .byte ErrorCode::STOP_STATEMENT
    ;; Runs or checks the statement at <TextPointer>, for IF too.
    ;; Also: LINE_NULL (ZX81ROM)
    RunStatement:
    RST $18
    LD B,0
    CP NEWLINE
    RET Z
    LD C,A
    RST $20
    LD A,C
    SUB Token::LPRINT
    JR C,EndOfStatement::Error          ; it isn't a statement's keyword
    LD C,A
    LD HL,SyntaxOffsets
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    JR NextItem::GetItem
.endproc

;; Reads the next item of a statement's syntax: an operand or a character. Each operand's routine returns to it.
;; Also: SCAN_LOOP (ZX81ROM)
.proc NextItem
    LD HL,[SyntaxPointer]
    ;; Reads the item at HL.
    ;; Also: GET_PARAM (ZX81ROM)
    GetItem:
    LD A,[HL]
    INC HL
    LD [SyntaxPointer],HL
    LD BC,NextItem
    PUSH BC
    LD C,A
    CP '"'                              ; below the characters are the kinds of operands
    JR NC,Separator
    LD HL,OperandOffsets
    LD B,0
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    PUSH HL
    RST $18                             ; zero = clear
    RET                                 ; goes to the operand's routine
    ;; Also: SEPARATOR (ZX81ROM)
    Separator:
    RST $18
    CP C
    JR NZ,EndOfStatement::Error
    RST $20
    RET
.endproc
