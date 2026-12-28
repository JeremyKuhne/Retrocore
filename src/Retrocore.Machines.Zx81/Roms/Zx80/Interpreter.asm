; retrocore: style=strict

;; The interpreter: checks the syntax of a line, and runs its statement. A line has only one, but for the one after
;; THEN.
;;
;; The same routines do both. <RUNNING> of <Flags> is clear while a line is checked: expressions are read then but give
;; no value, and <EndOfStatement> ends the check before the routine does anything.
;;
;; An error doesn't leave the routine. <Restart08> keeps a code, and <GetNumber::Nonsense> the place of the first
;; character that BASIC doesn't understand; then they go on, and what would do harm tests <NO_ERROR>.

;; Checks the line that is typed, or runs a line's statement, or assigns the answer to INPUT.
;; In: HL = the text's first character
;; Out: ErrorPosition = the character that isn't BASIC, or 0
;; Errors: those of the statement
.proc CheckLine
    DEC HL
    LD [TextPointer],HL                 ; so that the next character is the first
    ;; The syntax of NEW is in here too: the three bytes of 0 from the first instruction's operand on are
    ;; <SyntaxClass::NONE> and the address of <Start>.
    NoError:
    LD HL,0
    NOP                                 ; only for NEW
    LD [ErrorPosition],HL
    LD HL,InputFlags
    BIT INPUT_MODE,[HL]
    JR Z,Statement
    RES KEYWORD_PLACE,[HL]
    LD B,[HL]                           ; bit 6 is <INPUT_NUMERIC>, the type that is asked for
    RST $18
    JP ExpressionToAssign::WithType
    Statement:
    SET KEYWORD_PLACE,[HL]              ; a cursor before the statement is a K
    RST $20
    CALL ReadNumber                     ; in the program a line's text has no number any more
    JR C,Error
    EXX
    LD DE,-10000 & $FFFF
    ADD HL,DE                           ; carry = set for a number above 9999
    EXX
    Error:
    CALL C,GetNumber::Nonsense
    ;; Runs or checks the statement at <TextPointer>, for IF too.
    RunStatement:
    CALL GetCharacter
    RES KEYWORD_PLACE,[IY+InputFlags-ErrorNumber]
    LD BC,0
    LD [Value],BC                       ; for a statement whose number is left out
    CP NEWLINE
    RET Z                               ; there is no statement
    LD C,A
    RST $20
    LD A,C
    SUB Token::LIST
    JR C,Error                          ; it isn't a statement's keyword
    LD C,A
    LD HL,SyntaxOffsets
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    JR NextItem::GetItem
.endproc

;; Reads the next item of a statement's syntax: an operand or a token. Each operand's routine returns to it.
.proc NextItem
    LD HL,[SyntaxPointer]
    ;; Reads the item at HL.
    GetItem:
    LD A,[HL]
    INC HL
    LD [SyntaxPointer],HL
    LD BC,NextItem
    PUSH BC
    LD C,A
    RLA
    JR C,Separator                      ; it is a token
    LD HL,OperandOffsets
    LD B,0
    ADD HL,BC
    LD C,[HL]
    ADD HL,BC
    PUSH HL
    CALL GetCharacter
    RET                                 ; goes to the operand's routine, with A = the character
    Separator:
    CALL GetCharacter
    CP Token::THEN
    JR NZ,Compare
    SET KEYWORD_PLACE,[IY+InputFlags-ErrorNumber] ; a statement follows
    Compare:
    CP C
    JR NZ,GetNumber::Nonsense
    RST $20
    RET
.endproc
