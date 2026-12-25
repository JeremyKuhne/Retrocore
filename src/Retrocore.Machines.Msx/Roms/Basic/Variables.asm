; retrocore: style=strict

;; DIM and the search for variables and arrays.

;; A variable is its type, the 2 characters of its name and its value, from <VariablesStart>. An array is its type, its
;; name, the length of the rest, the number of dimensions, the size of each, the last first, and the elements, from
;; <ArraysStart>.

;; Goes on to DIM's next array after a comma, or returns at the end of the statement.
;;
;; <DimStatement> pushes it as the return address of each array it makes.
;;
;; In: HL = the text after an array's dimensions
;; Errors: Syntax error for anything but a comma
.proc ContinueDim
    DEC HL
    RST $10                             ; GetNextCharacter
    RET Z                               ; the end of the statement
    RST $08                             ; CheckNextCharacter
    .byte ','                           ; CheckCharacter
.endproc

;; The DIM statement: makes each array in the list, with the sizes given.
;;
;; Returns to <ContinueDim> after each array.
;;
;; In: HL = the text after DIM
;; Errors: Syntax error for a bad name, Redimensioned array for an array that exists, Illegal function call for a
;;   negative size, Subscript out of range for an array too big, Out of memory
.proc DimStatement
    LD BC,ContinueDim                   ; back to ContinueDim after each array
    PUSH BC
    .byte $F6                           ; OR n: with the next byte, A isn't 0
.endproc

;; Reads a variable's name and type, and finds the variable, or makes it if it isn't there.
;;
;; <SubscriptFlag> says whether the name can be an array's.
;;
;; In: HL = the text of the name
;; Out: DE = the address of the value, ValueType = its type, HL = the text after the name
;; Entry: KeepDimFlag = with <DimFlag> already set
;; Errors: Syntax error, Subscript out of range, Out of memory
;; Also: PTRGET (GWBAS)
.proc FindVariable
    XOR A
    LD [DimFlag],A
    LD C,[HL]                           ; C = the first character

    ;; Also: PTRGT2 (GWBAS)
    KeepDimFlag:
    CALL HookFindVariable
    CALL IsTextLetter                   ; it must be a letter
    JP C,SyntaxError
    XOR A
    LD B,A                              ; B = the second character, none yet
    RST $10                             ; carry for a digit
    JR C,SecondCharacter
    CALL IsLetter                       ; a letter?
    JR C,ReadType                       ; neither: the name ends

    ;; Keeps the name's second character and skips the rest of the name.
    SecondCharacter:
    LD B,A                              ; B = the second character

    ; Skip the rest of the name.
    SkipNameRest:
    RST $10                             ; GetNextCharacter
    JR C,SkipNameRest
    CALL IsLetter
    JR NC,SkipNameRest

    ;; Also: NOSEC (GWBAS)
    ReadType:
    CP '%'+1                            ; a type character?
    JR NC,DefaultType
    LD DE,HaveType                      ; each match returns to FindVariable::HaveType with the type in D
    PUSH DE
    LD D,2                              ; % integer
    CP '%'
    RET Z
    INC D                               ; $ string
    CP '$'
    RET Z
    INC D                               ; ! single
    CP '!'
    RET Z
    LD D,8                              ; # double
    CP '#'
    RET Z
    POP AF                              ; none of them

    ;; Also: TABTYP (GWBAS)
    DefaultType:
    LD A,C                              ; the type DEFINT and the rest gave the first letter
    AND $7F                             ; without the user function bit
    LD E,A
    LD D,0
    PUSH HL
    LD HL,DefaultTypes-'A'
    ADD HL,DE
    LD D,[HL]                           ; D = the type
    POP HL
    DEC HL

    ;; Also: HAVTYP (GWBAS)
    HaveType:
    LD A,D
    LD [ValueType],A
    RST $10                             ; past the name
    LD A,[SubscriptFlag]
    DEC A
    JP Z,ReadSubscripts::FindArray      ; SubscriptFlag = 1: ERASE wants the array itself
    JP P,FindSimpleVariable             ; above 1: no arrays allowed
    LD A,[HL]
    SUB '('                             ; ( or [ starts the subscripts
    JP Z,ReadSubscripts
    SUB '3'
    JP Z,ReadSubscripts
.endproc

;; Searches for the simple variable whose name and type <FindVariable> has read, making it if it isn't there.
;;
;; In a user function its parameters, in <Parameters>, are searched first, with <ParametersSearched> set. <SearchEnd> is
;; where the table being searched ends.
;;
;; In: HL = the text after the name, C, B = the name, ValueType = the type
;; Out: DE = the value's address, HL = the text
;; Errors: Out of memory
;; Also: NOARYS (GWBAS)
.proc FindSimpleVariable
    XOR A                               ; allow arrays again
    LD [SubscriptFlag],A
    PUSH HL                             ; keep the text pointer
    LD A,[InFunction]                   ; in a user function?
    OR A
    LD [ParametersSearched],A           ; its parameters to search first
    JR Z,SearchVariables
    LD HL,[ParametersLength]
    LD DE,Parameters
    ADD HL,DE
    LD [SearchEnd],HL                   ; SearchEnd = the parameters' end
    EX DE,HL                            ; HL = the first parameter
    JR CheckEnd

    ;; Also: LOPTOP (GWBAS)
    CheckEntry:
    LD A,[DE]                           ; the entry's type, which is its value's size
    LD L,A
    INC DE
    LD A,[DE]                           ; the first character
    INC DE
    CP C
    JR NZ,SkipName
    LD A,[ValueType]                    ; the same type?
    CP L
    JR NZ,SkipName
    LD A,[DE]                           ; the second character
    CP B
    JP Z,FoundVariable                  ; this one

    ;; Also: NOTIT1 (GWBAS)
    SkipName:
    INC DE

    ;; Also: NOTIT0 (GWBAS)
    SkipValue:
    LD H,0                              ; HL = past the value: the next entry
    ADD HL,DE

    ;; Also: LOPFND (GWBAS)
    CheckEnd:
    EX DE,HL                            ; DE = the entry
    LD A,[SearchEnd]                    ; at SearchEnd, the table's end?
    CP E
    JP NZ,CheckEntry
    LD A,[SearchEnd+1]
    CP D
    JR NZ,CheckEntry
    LD A,[ParametersSearched]           ; were those the parameters?
    OR A
    JR Z,CreateVariable
    XOR A
    LD [ParametersSearched],A

    ;; Also: SNFUNS (GWBAS)
    SearchVariables:
    LD HL,[ArraysStart]                 ; now the variables, VariablesStart to ArraysStart
    LD [SearchEnd],HL
    LD HL,[VariablesStart]
    JR CheckEnd
.endproc

;; Looks a variable up as <FindVariable> does, but gives DE = 0 instead of making it, for VARPTR.
;;
;; <CreateVariable> tells this caller by the return address, <FindExistingVariable::AfterSearch>.
;;
;; In: HL = the text of the name
;; Out: DE = the value's address, or 0 with A = 0 if the variable doesn't exist, HL = the text after the name
;; Entry: AfterSearch = <FindVariable>'s return address here, which <CreateVariable> tests
;; Also: PTRGTN (GWBAS)
.proc FindExistingVariable
    CALL FindVariable

    ;; Also: PTRGTR (GWBAS)
    AfterSearch:
    RET
.endproc

;; Returns DE = 0 from <FindVariable>, for <FindExistingVariable>'s missing variable.
;;
;; Out: DE = 0, A = 0, HL = the text
;; Also: VARNOT (GWBAS)
.proc ReturnNoVariable
    LD D,A                              ; A = 0
    LD E,A
    POP BC                              ; drop the table's end
    EX [SP],HL                          ; the return address under the text goes on top
    RET
.endproc

;; Makes a new simple variable at the end of the variable table, moving the arrays up, and zeroes it.
;;
;; Called from <FindExistingVariable>, it returns DE = 0 instead (<ReturnNoVariable>); from
;; <LoadVariable::AfterSearch> in the expression evaluator, it gives zero, or an empty string, without making the
;; variable (<ReadMissingVariable>).
;;
;; In: DE = the table's end, the stack = the text, then the return address
;; Out: DE = the value's address, HL = the text
;; Errors: Out of memory
;; Also: SMKVAR (GWBAS)
.proc CreateVariable
    POP HL                              ; HL = the text
    EX [SP],HL                          ; HL = the return address, the text stacked
    PUSH DE
    LD DE,FindExistingVariable::AfterSearch ; from FindExistingVariable?
    RST $20                             ; CompareHlDe
    JR Z,ReturnNoVariable
    LD DE,LoadVariable::AfterSearch     ; from the expression evaluator?
    RST $20                             ; CompareHlDe
    POP DE
    JR Z,ReadMissingVariable
    EX [SP],HL                          ; the return address back, HL = the text
    PUSH HL
    PUSH BC                             ; keep the name
    LD A,[ValueType]
    LD C,A
    PUSH BC                             ; C = the type, kept
    LD B,0
    INC BC                              ; and the type and two characters
    INC BC
    INC BC
    LD HL,[ArraysEnd]
    PUSH HL
    ADD HL,BC                           ; HL = the new ArraysEnd
    POP BC
    PUSH HL
    CALL MoveBlockUpChecked             ; move the arrays up
    POP HL
    LD [ArraysEnd],HL
    LD H,B                              ; HL = the arrays' new start
    LD L,C
    LD [ArraysStart],HL

    ;; Also: ZEROER (GWBAS)
    ZeroByte:
    DEC HL                              ; zero the entry, down to DE
    LD [HL],0
    RST $20                             ; CompareHlDe
    JR NZ,ZeroByte
    POP DE                              ; D = the type
    LD [HL],E
    INC HL
    POP DE                              ; the name: E the first character, D the second
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
.endproc

;; Returns the address of the value, just after the name, in DE.
;;
;; In: DE = the entry's second character; the text on the stack
;; Out: DE = the value's address, HL = the text
.proc FoundVariable
    INC DE                              ; DE = the value
    POP HL                              ; found
    RET
.endproc

;; Reads a missing variable as zero, or as an empty string, without making it, for <LoadVariable>.
;;
;; In: A = 0, the stack = the text
;; Out: Accumulator = zero or an empty string's descriptor, HL = the text
;; Also: FINZER (GWBAS)
.proc ReadMissingVariable
    LD [Accumulator],A                  ; a zero exponent is zero
    LD H,A
    LD L,A
    LD [Accumulator+2],HL
    RST $28                             ; a string?
    JR NZ,PopText
    LD HL,EmptyText                     ; an empty string's descriptor
    LD [Accumulator+2],HL

    ;; Also: POPHR2 (GWBAS)
    PopText:
    POP HL                              ; HL = the text
    RET
.endproc

;; Evaluates an array's subscripts onto the stack, then looks the array up.
;;
;; <DimFlag> and <ValueType> are kept on the stack while each subscript is evaluated, since the subscript can use
;; <FindVariable> too.
;;
;; In: HL = the text, at the ( or [, A = 0, C, B = the name
;; Out: DE = the element's address, HL = the text after the subscripts
;; Entry: FindArray = <EraseStatement>'s, which gives BC = the address of the number of dimensions and DE = the length
;;   from there
;; Errors: Syntax error, Subscript out of range, Redimensioned array, Out of memory
;; Also: ISARY (GWBAS)
.proc ReadSubscripts
    PUSH HL
    LD HL,[DimFlag]                     ; kept for a subscript with an array of its own
    EX [SP],HL
    LD D,A                              ; D = the subscripts so far

    ;; Also: INDLOP (GWBAS)
    NextSubscript:
    PUSH DE
    PUSH BC                             ; keep the name
    CALL ReadIndex
    POP BC                              ; the name
    POP AF                              ; A = the subscripts so far
    EX DE,HL                            ; HL = the subscript, DE = the text
    EX [SP],HL                          ; stack it, HL = DimFlag and ValueType
    PUSH HL                             ; and them above it
    EX DE,HL
    INC A
    LD D,A
    LD A,[HL]
    CP ','                              ; another subscript?
    JP Z,NextSubscript
    CP ')'
    JR Z,Done
    CP ']'
    JP NZ,SyntaxError

    ;; Also: DOCHRT (GWBAS)
    Done:
    RST $10                             ; GetNextCharacter
    LD [Scratch2],HL                    ; keep the text pointer
    POP HL
    LD [DimFlag],HL                     ; DimFlag and ValueType back
    LD E,0                              ; popped as AF: A = the count, zero clear
    PUSH DE
    .byte $11                           ; LD DE,nn: skips the next two bytes
    FindArray:
    PUSH HL
    PUSH AF
    LD HL,[ArraysStart]
    CheckArrays:
    .byte $3E                           ; LD A,n: skips the next byte
    NextArray:
    ADD HL,DE
    LD DE,[ArraysEnd]                   ; past the array before
    RST $20                             ; CompareHlDe
    JR Z,CreateArray
    LD E,[HL]                           ; E = the type
    INC HL
    LD A,[HL]                           ; the first character
    INC HL
    CP C
    JR NZ,SkipName
    LD A,[ValueType]
    CP E
    JR NZ,SkipName
    LD A,[HL]                           ; the second character
    CP B

    ;; Also: NMARY1 (GWBAS)
    SkipName:
    INC HL                              ; HL = the array's length
    LD E,[HL]                           ; DE = the length
    INC HL
    LD D,[HL]
    INC HL
    JR NZ,NextArray
    LD A,[DimFlag]                      ; DIM of an array that exists
    OR A
    JP NZ,DuplicateDefinitionError
    POP AF                              ; A = the subscript count
    LD B,H                              ; BC = the address of the number of dimensions
    LD C,L
    JP Z,PopHlAndReturn                 ; that is all for ERASE
    SUB [HL]                            ; the same number of dimensions?
    JP Z,FindElement
.endproc

;; Gives a BS error, a subscript out of range.
;; Also: BSERR (GWBAS)
.proc SubscriptOutOfRangeError
    LD DE,9                             ; Subscript out of range
    JP ReportError
.endproc

;; Makes a new array at the end of the arrays, zeroes it, and finds the element unless DIM is making it.
;;
;; Each dimension's size is its subscript plus one if DIM gave it, otherwise 11 (10 in OPTION BASE 1).
;;
;; In: HL = <ArraysEnd>, C, B = the name, the stack = the subscript count, the
;;   subscripts
;; Out: DE = the element's address, HL = the text
;; Errors: Out of memory
;; Also: NOTFDD (GWBAS)
.proc CreateArray
    LD A,[ValueType]                    ; the type
    LD [HL],A
    INC HL
    LD E,A                              ; DE = an element's size
    LD D,0
    POP AF                              ; A = the subscript count
    JP Z,IllegalFunctionCall            ; ERASE: there is no such array
    LD [HL],C                           ; the name
    INC HL
    LD [HL],B
    INC HL
    LD C,A                              ; C = the number of dimensions
    CALL CheckStackRoom                 ; room on the stack
    INC HL                              ; skip the size, stored last
    INC HL
    LD [Scratch3],HL                    ; where the dimension count goes
    LD [HL],C
    INC HL
    LD A,[DimFlag]                      ; carry = set for DIM: bit 7
    RLA
    LD A,C

    ;; Stores each dimension's size, multiplying the array's size by it.
    NextDimension:
    LD BC,11                            ; 11 elements, 0 to 10
    JR NC,StoreSize
    POP BC                              ; BC = DIM's subscript
    INC BC                              ; plus element zero

    ;; Also: NOTDIM (GWBAS)
    StoreSize:
    LD [HL],C                           ; this dimension's size
    PUSH AF
    INC HL
    LD [HL],B
    INC HL
    CALL MultiplyUnsigned               ; DE = the elements' size so far
    POP AF
    DEC A
    JR NZ,NextDimension
    PUSH AF                             ; keep the DIM carry
    LD B,D
    LD C,E
    EX DE,HL
    ADD HL,DE                           ; HL = the end
    JP C,OutOfMemoryError
    CALL CheckMemoryRoom
    LD [ArraysEnd],HL

    ;; Also: ZERITA (GWBAS)
    ZeroByte:
    DEC HL                              ; zero the elements
    LD [HL],0
    RST $20                             ; CompareHlDe
    JR NZ,ZeroByte
    INC BC
    LD D,A                              ; D = 0
    LD HL,[Scratch3]
    LD E,[HL]                           ; E = the number of dimensions
    EX DE,HL
    ADD HL,HL                           ; two bytes for each
    ADD HL,BC
    EX DE,HL                            ; DE = the array's size
    DEC HL
    DEC HL
    LD [HL],E                           ; store it
    INC HL
    LD [HL],D
    INC HL                              ; HL = the dimension count
    POP AF
    JR C,FindElement::Done
.endproc

;; Works out the address of the element the stacked subscripts give.
;;
;; The offset is built a dimension at a time, then multiplied by the element's size: 2, 3, 4 or 8. A pointer to the
;; next dimension takes each subscript's place on the stack, and after the last one it points at the first element.
;;
;; In: HL = the array's dimension count, A = 0, the stack = the subscripts
;; Out: DE = the element's address, HL = <Scratch2>, the text after the subscripts
;; Errors: Subscript out of range for a subscript too large
;; Also: GETDEF (GWBAS)
.proc FindElement
    LD B,A                              ; BC = the offset, 0
    LD C,A
    LD A,[HL]                           ; A = the number of dimensions
    INC HL
    .byte $16                           ; LD D,n: skips the next byte
    NextDimension:
    POP HL
    LD E,[HL]                           ; DE = the dimension's size
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL                          ; keep the pointer, HL = the subscript
    PUSH AF
    RST $20                             ; below the size?
    JP NC,SubscriptOutOfRangeError
    CALL MultiplyUnsigned               ; DE = the offset times the size
    ADD HL,DE                           ; plus the subscript
    POP AF
    DEC A
    LD B,H                              ; BC = the offset
    LD C,L
    JR NZ,NextDimension
    LD A,[ValueType]                    ; the element's size
    LD B,H
    LD C,L
    ADD HL,HL                           ; times 2
    SUB 4
    JR C,SmallValue
    ADD HL,HL                           ; times 4 for a single
    JR Z,AddStart
    ADD HL,HL                           ; times 8 for a double

    ;; Also: SMLVAL (GWBAS)
    SmallValue:
    OR A                                ; odd parity for an integer, even for a string
    JP PO,AddStart
    ADD HL,BC                           ; times 3 for a string

    ;; Also: DONMUL (GWBAS)
    AddStart:
    POP BC
    ADD HL,BC
    EX DE,HL

    ;; Also: FINNOW (GWBAS)
    Done:
    LD HL,[Scratch2]                    ; the text after the subscripts
    RET
.endproc
