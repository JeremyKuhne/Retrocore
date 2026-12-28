; retrocore: style=strict

;; Variables and functions: finds them by their names.
;;
;; In memory a variable starts with its name's first letter in bits 4 to 0 and its kind in bits 7 to 5, as
;; <VARIABLE_KIND> says.

;; Reads a variable, an array's element or a function, and its value if the program runs.
;; In: HL = <TextPointer>, a letter
;; Out: Value = the value; Flags = <IS_NUMBER> has its type
;; Errors: Nonsense, Variable not found, Subscript wrong, and those of the functions
.proc ReadVariable
    PUSH HL                             ; the name
    LD HL,Flags
    RES WITH_BRACKETS,[HL]
    SET IS_NUMBER,[HL]
    RST $18
    CP '$'
    JP Z,String
    CP Token::OPEN_BRACKET
    JP Z,Array
    NextLetter:
    CALL IsLetterOrDigit
    JR NC,AfterName
    RST $18
    JR NextLetter
    AfterName:
    CP Token::OPEN_BRACKET              ; a longer name, and a bracket: a function
    JR Z,Function
    CP '$'
    JP NZ,Look
    RST $18
    CP Token::OPEN_BRACKET
    JR NZ,Error                         ; a string's name has one letter
    Function:
    LD DE,Functions-1
    CompareName:
    POP HL
    PUSH HL
    NextCharacter:
    LD C,[HL]
    CALL AdvanceText::SkipCursor
    INC DE
    LD A,[DE]
    CP C
    JR Z,NextCharacter
    AND $3F                             ; the last character has flags
    CP C
    JR NZ,Skip
    LD A,Token::OPEN_BRACKET
    CP [HL]
    JR Z,Found
    Skip:
    LD A,[DE]
    AND A
    JR Z,Error                          ; the end of the table: there is no such function
    INC DE
    RLA                                 ; bit 7 is set in the last character
    JR NC,Skip
    INC DE                              ; past the first byte of the routine's address
    JR CompareName
    Found:
    PUSH DE
    CALL EvaluateInBrackets
    POP DE
    EX [SP],HL                          ; the address after the brackets takes the name's place on the stack
    LD HL,Flags
    LD A,[DE]
    XOR [HL]
    AND 1<<IS_NUMBER                    ; the argument's type, which is bit 6 of the last character
    JR NZ,Error
    SET WITH_BRACKETS,[HL]
    SET IS_NUMBER,[HL]
    LD A,[DE]
    AND $3F
    CP '$'                              ; a function whose name ends so gives a string
    JR NZ,TestRunning
    RES IS_NUMBER,[HL]
    TestRunning:
    BIT RUNNING,[HL]
    POP HL
    RET Z
    LD HL,FindVariable::Store
    PUSH HL                             ; the function returns there, with HL = its value
    EX DE,HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,[Value]
    RET                                 ; goes to the function, with HL = the argument
    Error:
    POP HL
    JP GetNumber::Nonsense
    Array:
    CALL EvaluateInBrackets
    JR Look
    String:
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    RST $18
    Look:
    POP HL                              ; the name
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET Z
.endproc

;; Looks for a variable, or an array's element.
;; In: HL = the name in the text
;; Out: Value = HL = the value; DE = the address of a number's high byte; after an error Value is as it was, or an
;; array's subscript
;; Errors: Variable not found, and Subscript wrong, also for any error in the subscript
.proc FindVariable
    LD C,[HL]
    INC HL
    LD A,[HL]
    PUSH HL
    CP Token::OPEN_BRACKET
    JR NZ,NoArray
    PUSH BC
    LD BC,[TextPointer]                 ; BASIC's place in the text
    PUSH BC
    CALL EvaluateAfter                  ; the subscript
    POP HL
    LD [TextPointer],HL
    POP BC
    LD HL,ErrorNumber
    BIT NO_ERROR,[HL]
    JR NZ,Search
    LD [HL],ErrorCode::BAD_SUBSCRIPT    ; whatever it was
    POP HL
    RET
    NoArray:
    RES 5,C                             ; kind 000, a string
    CP '$'
    JR Z,Search
    SET 6,C                             ; kind 010, a longer name
    CALL IsLetterOrDigit
    JR C,Search
    SET 5,C                             ; kind 011, a name of one letter
    ;; Here C has the kind that is looked for, without bit 7: an array has kind 001.
    Search:
    LD HL,[VariablesStart]
    NextVariable:
    LD A,[HL]
    AND $7F
    JP Z,FinishVariable::NoVariable     ; the variables' end
    CP C
    JR NZ,GoOn
    RLA
    ADD A,A                             ; carry = bit 6 of the kind, and sign = bit 5
    JP M,ArrayOrNumber                  ; an array, or a name of one letter
    JR NC,String                        ; a string
    POP DE                              ; a longer name: DE = its second letter in the text
    PUSH DE
    PUSH HL
    CompareName:
    INC HL
    LD A,[DE]
    INC DE
    CP [HL]
    JR Z,CompareName
    OR LAST_CHARACTER
    CP [HL]
    JR NZ,Different
    LD A,[DE]
    CALL IsLetterOrDigit
    JR NC,SameName                      ; the name in the text ends here too
    Different:
    POP HL
    GoOn:
    PUSH BC
    CALL FindNext
    EX DE,HL
    POP BC
    JR NextVariable
    SameName:
    POP DE
    DropName:
    POP DE
    GetValue:
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    JR Store
    ArrayOrNumber:
    JR C,DropName
    EX [SP],HL                          ; HL = the address after the name in the text, which isn't needed
    LD HL,[Value]
    RLC H                               ; zero = set if it is from 0 to 255
    POP DE
    JR NZ,BadSubscript
    INC DE
    LD A,[DE]
    CP L
    JR C,BadSubscript                   ; above the highest one
    ADD HL,HL
    ADD HL,DE
    JR GetValue
    String:
    POP DE
    INC HL
    Store:
    LD [Value],HL
    RET
    BadSubscript:
    RST $08
    .byte ErrorCode::BAD_SUBSCRIPT
.endproc
