; retrocore: style=strict

;; Expressions: reads them, checks their types, and works out their values if the program runs.
;;
;; A number is a word. A string is the address of its text, which ends with <END_OF_STRING>.

;; Reads an expression.
;;
;; Each operator waits on the machine's stack, with its priority and the value before it, until one of the same or a
;; lower priority follows; then its routine runs.
;; In: B = 0, the priority that ends the expression; A = the first character; HL = <TextPointer>, its address
;; Out: Flags = <IS_NUMBER> is set for a number; Value = the value, if the program runs; A = 0; HL = the address of the
;; character after it
;; Errors: Nonsense, and those of the operators and functions
.proc Evaluate
    LD C,B                              ; only the priority counts at the end
    PUSH BC
    NextOperand:
    CALL IsLetterOrDigit                ; carry = set for a letter or digit
    JR C,NumberOrVariable
    LD BC,NEGATE_PRIORITY<<8            ; C = operator 0, subtraction: 0 - x
    LD D,C
    LD E,C
    SUB Token::MINUS
    JR Z,Wait
    DEC DE                              ; -1, so that it is -1 - x
    LD B,NOT_PRIORITY
    INC A                               ; NOT is one below
    JR Z,Wait
    INC A
    JR Z,Bracket                        ; an opening bracket
    CP <('"'-Token::OPEN_BRACKET)
    JR NZ,Error
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    INC HL                              ; the text
    LD [Value],HL
    NextQuoted:
    RST $18
    DEC A                               ; it is <END_OF_STRING>, the quote
    JR Z,QuoteEnd
    CP NEWLINE-1                        ; the line ends without one
    JR NZ,NextQuoted
    Error:
    CALL GetNumber::Nonsense
    EXX
    LD BC,0                             ; ends the expression
    JR Compare
    Wait:
    PUSH DE
    PUSH BC
    Advance:
    RST $20
    JR NextOperand
    Bracket:
    CALL EvaluateInBrackets
    JR AfterOperand
    QuoteEnd:
    RST $18
    JR AfterOperand
    NumberOrVariable:
    CP 'A'
    JR C,Number
    CALL ReadVariable
    JR AfterOperand
    Number:
    CALL ReadNumber
    CALL C,GetNumber::Nonsense
    SET IS_NUMBER,[IY+Flags-ErrorNumber]
    AfterOperand:
    CALL GetCharacter
    EXX
    LD BC,0                             ; priority 0 ends the expression
    SUB Token::MINUS
    JR C,Compare
    CP OPERATORS
    JR NC,Compare
    LD C,A
    LD HL,Priorities
    ADD HL,BC
    LD B,[HL]
    Compare:
    POP DE                              ; DE = the operator that waits
    LD A,D
    CP B
    JR C,PushNew                        ; it waits on: the new one goes first
    AND A
    EXX
    RET Z                               ; both are 0: the end
    EXX
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,CheckType
    LD D,0
    LD HL,OperatorRoutines
    ADD HL,DE
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,Evaluate::Store
    EX [SP],HL                          ; HL = the value before the operator, and the routine returns to Store
    PUSH DE
    LD DE,[Value]
    RET                                 ; goes to the routine
    CheckType:
    LD A,E
    CP FIRST_STRING_OPERATOR            ; carry = set for an operator for numbers
    RRA
    RRA                                 ; to the place of <IS_NUMBER>
    XOR [IY+Flags-ErrorNumber]
    AND 1<<IS_NUMBER
    EXX
    CALL NZ,GetNumber::Nonsense
    EXX
    POP HL                              ; the value before it
    Store:
    LD [Value],HL
    SET IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Compare
    PushNew:
    PUSH DE
    LD A,C
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR NZ,Push                          ; after a number
    ADD A,FIRST_STRING_OPERATOR-(Token::EQUAL-Token::MINUS) ; after a string, `=` becomes the one for strings
    LD C,A
    CP FIRST_STRING_OPERATOR
    EXX
    CALL C,GetNumber::Nonsense          ; the ones before `=` aren't for strings
    EXX
    Push:
    LD HL,[Value]
    PUSH HL
    PUSH BC
    EXX
    JP Advance
.endproc

;; The operators' priorities, from <Token::MINUS> on. An operator with a higher one goes first.
Priorities:
    .byte 6                             ; -
    .byte 6                             ; +
    .byte 8                             ; *
    .byte 7                             ; /
    .byte 3                             ; AND
    .byte 2                             ; OR
    .byte 10                            ; **
    .byte 5                             ; =
    .byte 5                             ; >
    .byte 5                             ; <
