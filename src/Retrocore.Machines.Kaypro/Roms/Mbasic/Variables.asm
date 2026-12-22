; retrocore: style=strict
;; MBASIC 5.21: DIM AND THE VARIABLE SEARCH (PTRGET)
;;
;; Finds or creates the variable or array element named in the program text, Microsoft's DIMENSION AND
;; VARIABLE SEARCHING, GW-BASIC's BIPTRG.ASM (with the search loops GW-BASIC moved to MATH1.ASM).
;;
;; - <FindVariable> reads a name of up to 40 characters: the first in C, the second in B, any others in <NameBuffer>
;;   with their count in <NameLength>, each with bit 7 set. The type comes from a %, $, ! or # after it, or from
;;   <DefaultTypes> for its first letter. <DimStatement> enters it with <Dimensioning> set, so that each array is
;;   created.
;; - A simple variable is searched for by <FindSimpleVariable::CheckEnd>: first in a user function's parameters
;;   (<ActiveParameters>), then from <VariablesStart> to <ArraysStart>. Each entry is the type (2, 3, 4 or 8, the
;;   value's size), the first and second characters, the count of the others and the others, then the value. A missing
;;   variable is made by <CreateVariable>, except for VARPTR (through <FindExistingVariable>), which gets DE = 0, and
;;   an expression (<LoadVariable::AfterSearch>), which reads zero or "".
;; - <ReadSubscripts> evaluates an array's subscripts onto the stack, and <FindArray> searches <ArraysStart> to
;;   <ArraysEnd>. An array's entry has the same name bytes, then its size, the number of dimensions, each dimension's
;;   size, then the elements. <CreateArray> makes a missing array, with 11 elements a dimension (10 in OPTION BASE 1)
;;   unless DIM gave the sizes; <FindElement> works out the element's address.
;; - <FindArrayToErase> is ERASE's way in: it finds the array and returns the address of its dimension
;;   count instead of an element's.
;;
;; Runs at $397D-$3CD4. It starts with <ContinueDim>, where DIM returns for each array. The main entry points are
;; <DimStatement>, <FindVariable>, <FindVariable::HaveFirstCharacter>, <FindExistingVariable>, <FindSimpleVariable>,
;; <FindArrayToErase> and <SkipCountedName>.

;; Goes on to DIM's next array after a comma, or returns at the end of the statement.
;;
;; <DimStatement>, just below, pushes it as the return address of each array it dimensions.
;;
;; In:    HL = the text after an array's dimensions
;; Also: DIMCON (GWBAS)
.proc ContinueDim
    DEC HL
    CALL GetNextCharacter
    RET Z                           ; the end of the statement
    CALL CheckCharacter
    .byte ','
.endproc

;; Runs DIM, creating each array in the list with the sizes given.
;;
;; Returns to <ContinueDim> after each array, which goes on at a comma and returns at the end of the statement.
;;
;; In:    HL = the text after DIM
;; Errors: SN error for a bad name, DD error for an array that exists already, BS, OM error
;; Also: ST_DIM (L2BAS), DIM (GWBAS)
.proc DimStatement
    LD BC,ContinueDim               ; back to ContinueDim after each array
    PUSH BC
    .byte $F6                       ; OR $AF: A = nonzero for Dimensioning, skipping the XOR
.endproc

;; Finds the variable or array element named at HL, creating it if it does not exist.
;;
;; Evaluating subscripts can call <FindVariable> again, so everything it needs to keep is on the stack.
;;
;; In:    HL = the text, at the name
;; Out:   DE = the value's address, HL = the text after the name and any subscripts,
;;   ValueType = the type: 2 integer, 3 string, 4 single, 8 double
;; Errors: SN error for a name that doesn't start with a letter or is too long, BS error for a subscript out of
;;   range, OM error
;; Entry: HaveFirstCharacter = with <Dimensioning> set and the first character in C, bit 7 set for a user function's
;;   name
;; Also: PTRGET (GWBAS)
.proc FindVariable
    XOR A                           ; not DIM
    LD [Dimensioning],A
    LD C,[HL]                       ; C = the first character
    ;; Also: PTRGT2 (GWBAS)
    HaveFirstCharacter:
    CALL IsTextLetter               ; it must be a letter
    JP C,SyntaxError
    XOR A
    LD B,A                          ; B = the second character, none yet
    LD [NameLength],A               ; NameLength = no more characters
    INC HL
    LD A,[HL]
    CP '.'                          ; below the dot: the name ends
    JP C,ReadType
    JP Z,SecondCharacter            ; a dot is part of a name
    CP '9'+1
    JP NC,CheckLetter
    CP '0'
    JP NC,SecondCharacter           ; a digit
    ;; Also: PTRGT3 (GWBAS)
    CheckLetter:
    CALL IsLetter                   ; a letter?
    JP C,ReadType
    ;; Also: ISSEC (GWBAS)
    SecondCharacter:
    LD B,A                          ; B = the second character
    PUSH BC
    LD B,$FF                        ; B counts the characters after the second
    LD DE,NameLength                ; the second goes to NameLength and is overwritten there
    ;; Also: VMORCH (GWBAS)
    StoreCharacter:
    OR $80                          ; the rest have bit 7 set, so they can be scanned backwards
    INC B
    LD [DE],A
    INC DE
    INC HL
    LD A,[HL]
    CP '9'+1
    JP NC,CheckNextLetter
    CP '0'
    JP NC,StoreCharacter            ; a digit
    ;; Also: VMORC1 (GWBAS)
    CheckNextLetter:
    CALL IsLetter                   ; a letter?
    JP NC,StoreCharacter
    CP '.'
    JP Z,StoreCharacter
    LD A,B
    CP $27                          ; at most 38 more, 40 in all
    JP NC,SyntaxError
    POP BC
    LD [NameLength],A
    LD A,[HL]                       ; A = the character after the name
    ;; Also: NOSEC (GWBAS)
    ReadType:
    CP '%'+1                        ; a type character?
    JP NC,DefaultType
    LD DE,HaveType                  ; each match returns to FindVariable::HaveType with the type in D
    PUSH DE
    LD D,$02                        ; % integer
    CP '%'
    RET Z
    INC D                           ; $ string
    CP '$'
    RET Z
    INC D                           ; ! single
    CP '!'
    RET Z
    LD D,$08                        ; # double
    CP '#'
    RET Z
    POP AF                          ; none of them
    ;; Also: TABTYP (GWBAS)
    DefaultType:
    LD A,C                          ; the type DEFINT and the rest gave the first letter
    AND $7F                         ; without the user function bit
    LD E,A
    LD D,$00
    PUSH HL
    LD HL,DefaultTypes-'A'
    ADD HL,DE
    LD D,[HL]                       ; D = the type
    POP HL
    DEC HL                          ; no type character to pass
    ;; Also: HAVTYP (GWBAS)
    HaveType:
    LD A,D
    LD [ValueType],A
    CALL GetNextCharacter           ; past the name
    LD A,[SubscriptMode]
    DEC A
    JP Z,FindArrayToErase           ; SubscriptMode = 1: ERASE wants the array itself
    JP P,FindSimpleVariable         ; above 1: no arrays allowed
    LD A,[HL]
    SUB '('                         ; ( or [ starts the subscripts
    JP Z,ReadSubscripts
    SUB '['-'('
    JP Z,ReadSubscripts
.endproc

;; Searches for the simple variable whose name and type <FindVariable> has read, creating it if it does not exist.
;;
;; In a user function (<NoFunctions>, nonzero), its parameters in <ActiveParameters> are searched first,
;; <SearchingParameters> being set while they are. <SearchLimit> is where the table being searched ends.
;;
;; In:    HL = the text after the name, C, B, <NameLength> and <NameBuffer> = the name, ValueType = the type
;; Out:   DE = the value's address, HL = the text
;; Errors: OM error
;; Also: NOARYS (GWBAS)
.proc FindSimpleVariable
    XOR A                           ; allow arrays again
    LD [SubscriptMode],A
    PUSH HL                         ; keep the text pointer
    LD A,[NoFunctions]              ; in a user function?
    OR A
    LD [SearchingParameters],A      ; its parameters to search first
    JP Z,SearchVariables
    LD HL,[ParameterLength]
    LD DE,ActiveParameters
    ADD HL,DE
    LD [SearchLimit],HL             ; SearchLimit = the parameters' end
    EX DE,HL                        ; HL = the first parameter
    JP CheckEnd
    ;; Also: LOPTOP (GWBAS)
    CheckEntry:
    LD A,[DE]                       ; the entry's type, which is its value's size
    LD L,A
    INC DE
    LD A,[DE]                       ; the first character
    INC DE
    CP C
    JP NZ,SkipName
    LD A,[ValueType]                ; the same type?
    CP L
    JP NZ,SkipName
    LD A,[DE]                       ; the second character
    CP B
    JP Z,CheckVariableName          ; perhaps this one
    ;; Also: NOTIT1 (GWBAS)
    SkipName:
    INC DE                          ; DE = the count of the other characters
    SkipCounted:
    LD A,[DE]
    ;; Also: NOTIT0 (GWBAS)
    SkipValue:
    LD H,$00                        ; HL = DE + the count + 1 + the value's size: the next entry
    ADD A,L
    INC A
    LD L,A
    ADD HL,DE
    ;; Also: LOPFND (GWBAS)
    CheckEnd:
    EX DE,HL                        ; DE = the entry
    LD A,[SearchLimit]              ; at SearchLimit, the table's end?
    CP E
    JP NZ,CheckEntry
    LD A,[SearchLimit+1]
    CP D
    JP NZ,CheckEntry
    LD A,[SearchingParameters]      ; were those the parameters?
    OR A
    JP Z,CreateVariable             ; no: not found
    XOR A
    LD [SearchingParameters],A
    ;; Also: SNFUNS (GWBAS)
    SearchVariables:
    LD HL,[ArraysStart]             ; now the variables, VariablesStart to ArraysStart
    LD [SearchLimit],HL
    LD HL,[VariablesStart]
    JP CheckEnd
.endproc

;; Looks a variable up as <FindVariable> does, but gives DE = 0 instead of creating it, for VARPTR.
;;
;; <CreateVariable> tells this caller by the return address, <FindExistingVariable::AfterSearch>.
;;
;; In:    HL = the text, at the name
;; Out:   DE = the value's address, or 0 with A = 0 if the variable does not exist, HL = the text after the name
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
;; Out:   DE = 0, A = 0, HL = the text
;; Also: VARNOT (GWBAS)
.proc ReturnNoVariable
    LD D,A                          ; A = 0
    LD E,A
    POP BC                          ; drop the table's end
    EX [SP],HL                      ; the return address back, HL = the text
    RET
.endproc

;; Makes a new simple variable at the end of the variable table, moving the arrays up, and zeroes it.
;;
;; Called from <FindExistingVariable>, it returns DE = 0 instead (<ReturnNoVariable>); from
;; <LoadVariable::AfterSearch> in the expression evaluator, it gives zero, or an empty string, without making the
;; variable (<ReadMissingVariable>).
;;
;; In:    DE = the table's end, the stack = the text, then the return address
;; Out:   DE = the value's address, HL = the text
;; Errors: OM error
;; Also: SMKVAR (GWBAS)
.proc CreateVariable
    POP HL                          ; HL = the text
    EX [SP],HL                      ; HL = the return address, the text stacked
    PUSH DE
    LD DE,FindExistingVariable::AfterSearch ; from FindExistingVariable?
    CALL CompareHlDe
    JP Z,ReturnNoVariable
    LD DE,LoadVariable::AfterSearch ; from the expression evaluator?
    CALL CompareHlDe
    POP DE
    JP Z,ReadMissingVariable
    EX [SP],HL                      ; the return address back, HL = the text
    PUSH HL
    PUSH BC                         ; keep the name
    LD A,[ValueType]
    LD B,A
    LD A,[NameLength]
    ADD A,B
    INC A                           ; C = the value, the count and the other characters
    LD C,A
    PUSH BC                         ; B = the type, kept
    LD B,$00
    INC BC                          ; and the type and two characters
    INC BC
    INC BC
    LD HL,[ArraysEnd]
    PUSH HL
    ADD HL,BC                       ; HL = the new ArraysEnd
    POP BC
    PUSH HL
    CALL MoveBlockUp                ; move the arrays up
    POP HL
    LD [ArraysEnd],HL
    LD H,B                          ; HL = the arrays' new start
    LD L,C
    LD [ArraysStart],HL
    ;; Also: ZEROER (GWBAS)
    ZeroByte:
    DEC HL                          ; zero the entry, down to DE
    LD [HL],$00
    CALL CompareHlDe
    JP NZ,ZeroByte
    POP DE                          ; D = the type
    LD [HL],D
    INC HL
    POP DE                          ; the name: E the first character, D the second
    LD [HL],E
    INC HL
    LD [HL],D
    CALL StoreRestOfName            ; the count and the other characters
    EX DE,HL
    INC DE                          ; DE = the value
    POP HL                          ; HL = the text
    RET
.endproc

;; Checks the rest of a simple variable's name once its first two characters and type match.
;;
;; In:    DE = the entry's second character, L = its type, the stack = the text
;; Out:   DE = the value's address and HL = the text, returning from <FindVariable>, if it matches; otherwise goes on
;;   with the next entry
;; Also: ISIT (GWBAS)
.proc CheckVariableName
    INC DE                          ; DE = the entry's count of other characters
    LD A,[NameLength]               ; the same length?
    LD H,A
    LD A,[DE]
    CP H
    JP NZ,FindSimpleVariable::SkipCounted
    OR A
    JP NZ,CompareRest
    INC DE                          ; a two-character name: found
    POP HL
    RET
    ;; Also: LENMAT (GWBAS)
    CompareRest:
    EX DE,HL
    CALL CompareRestOfName
    EX DE,HL                        ; DE = past the name
    JP NZ,FindSimpleVariable::SkipValue ; A = $FF, so FindSimpleVariable::SkipValue skips just the value
    POP HL                          ; found
    RET
.endproc

;; Reads a missing variable as zero, or as an empty string, and returns past the expression evaluator's
;; <LoadVariable::AfterSearch> without making the variable.
;;
;; In:    A = 0, the stack = the text
;; Out:   FAC = zero, AccumulatorLow = zero or an empty string's descriptor, HL = the text
;; Also: FINZER (GWBAS)
.proc ReadMissingVariable
    LD [Fac],A                      ; a zero exponent is zero
    LD H,A
    LD L,A
    LD [AccumulatorLow],HL
    CALL TestValueType              ; a string?
    JP NZ,PopText
    LD HL,ReadyMessage-1            ; a zero byte (the end of " in "), an empty string
    LD [AccumulatorLow],HL
    ;; Also: POPHR2 (GWBAS)
    PopText:
    POP HL                          ; HL = the text
    RET
.endproc

;; Evaluates an array reference's subscripts onto the stack, then looks the array up.
;;
;; <Dimensioning> and <ValueType>, and a long name's characters, are kept on the stack while each subscript is
;; evaluated, since the subscript can use <FindVariable> too. In OPTION BASE 1, each subscript is made one less.
;;
;; In:    HL = the text, at the ( or [, A = 0, C, B, <NameLength> and <NameBuffer> = the name
;; Out:   DE = the element's address, HL = the text after the subscripts
;; Errors: SN error for a bad subscript list, BS error for a subscript out of range, DD error, OM error
;; Also: ISARY (GWBAS)
.proc ReadSubscripts
    PUSH HL
    LD HL,[Dimensioning]            ; Dimensioning and ValueType, kept for recursion
    EX [SP],HL
    LD D,A                          ; D = the subscripts so far
    ;; Also: INDLOP (GWBAS)
    NextSubscript:
    PUSH DE
    PUSH BC                         ; keep the name
    LD DE,NameLength
    LD A,[DE]
    OR A
    JP Z,ShortName                  ; a two-character name
    EX DE,HL                        ; HL = NameLength, DE = the text
    ADD A,$02                       ; (NameLength + 2) / 2 words hold the count and the characters
    RRA
    LD C,A
    CALL CheckStackRoom             ; room for them?
    LD A,C
    ;; Also: LPPSNM (GWBAS)
    PushName:
    LD C,[HL]                       ; push them
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC
    DEC A
    JP NZ,PushName
    PUSH HL                         ; where to put them back
    LD A,[NameLength]
    PUSH AF
    EX DE,HL                        ; HL = the text
    CALL ReadIndex                  ; DE = the subscript
    POP AF
    LD [NameWork],HL                ; NameWork = the text
    POP HL
    ADD A,$02
    RRA
    ;; Also: LPLNAM (GWBAS)
    PopName:
    POP BC                          ; put the name back
    DEC HL
    LD [HL],B
    DEC HL
    LD [HL],C
    DEC A
    JP NZ,PopName
    LD HL,[NameWork]
    JP ApplyBase
    ;; Also: SHTNAM (GWBAS)
    ShortName:
    CALL ReadIndex                  ; DE = the subscript
    XOR A
    LD [NameLength],A               ; NameLength = 0 again
    ;; Also: LNGNAM (GWBAS)
    ApplyBase:
    LD A,[OptionBase]
    OR A
    JP Z,StackSubscript
    LD A,D                          ; base 1: 0 is out of range
    OR E
    JP Z,SubscriptOutOfRangeError
    DEC DE
    ;; Also: OPTB0 (GWBAS)
    StackSubscript:
    POP BC                          ; the name
    POP AF                          ; A = the subscripts so far
    EX DE,HL                        ; HL = the subscript, DE = the text
    EX [SP],HL                      ; stack it, HL = Dimensioning and ValueType
    PUSH HL                         ; and them above it
    EX DE,HL
    INC A
    LD D,A
    LD A,[HL]
    CP ','                          ; another subscript?
    JP Z,NextSubscript
    CP ')'
    JP Z,Done
    CP ']'
    JP NZ,SyntaxError
    ;; Also: DOCHRT (GWBAS)
    Done:
    CALL GetNextCharacter
    LD [Work2],HL                   ; keep the text pointer
    POP HL
    LD [Dimensioning],HL            ; Dimensioning and ValueType back
    LD E,$00                        ; popped as AF: A = the count, zero clear
    PUSH DE
    .byte $11                       ; LD DE,n: skips FindArrayToErase's pushes
.endproc

;; Finds the array that ERASE names, with <SubscriptMode> = 1, giving the address of its dimension count.
;;
;; Pushes a zero flag in place of a subscript count; <FindArray>'s ending then returns through <PopHlAndReturn>.
;;
;; In:    HL = the text after the name, C, B, <NameLength> and <NameBuffer> = the name, ValueType = the type
;; Out:   BC = the array's dimension count's address, HL = the text; or A = $FF, carry = set if the array
;;   does not exist
;; Also: ERSFIN (GWBAS)
.proc FindArrayToErase
    PUSH HL
    PUSH AF                         ; zero set: no subscripts
    LD HL,[ArraysStart]
    .byte $3E                       ; LD A,n: skips the ADD
.endproc

;; Searches the arrays, <ArraysStart> to <ArraysEnd>, for the one named, then makes it or finds the element.
;;
;; A match with <Dimensioning> set is a DD error.
;;
;; In:    HL = the dimension count of the array before, DE = its size, which counts from there; past the ADD, HL = the
;;   first array; the stack = the subscript count, the subscripts
;; Also: LOPFDA (L2BAS)
.proc FindArray
    ADD HL,DE                       ; past the array before
    EX DE,HL
    LD HL,[ArraysEnd]
    EX DE,HL                        ; DE = ArraysEnd
    CALL CompareHlDe                ; the end?
    JP Z,CreateArray
    LD E,[HL]                       ; E = the type
    INC HL
    LD A,[HL]                       ; the first character
    INC HL
    CP C
    JP NZ,SkipName
    LD A,[ValueType]
    CP E
    JP NZ,SkipName
    LD A,[HL]                       ; the second character
    CP B
    JP Z,CheckArrayName
    ;; Also: NMARY1 (GWBAS)
    SkipName:
    INC HL                          ; HL = the count of the other characters
    ;; Also: NMARY2 (GWBAS)
    SkipCounted:
    LD E,[HL]                       ; skip them; INC E leaves zero clear
    INC E
    LD D,$00
    ADD HL,DE
    ;; Also: NMARY4 (GWBAS)
    CheckMatch:
    LD E,[HL]                       ; DE = the array's size
    INC HL
    LD D,[HL]
    INC HL
    JP NZ,FindArray                 ; not this one
    LD A,[Dimensioning]             ; DIM of an array that exists
    OR A
    JP NZ,DuplicateDefinitionError
    POP AF                          ; A = the subscript count
    LD B,H                          ; BC = the dimension count's address
    LD C,L
    JP Z,PopHlAndReturn             ; ERASE is done
    SUB [HL]                        ; the same number of dimensions?
    JP Z,FindElement
.endproc

;; Gives a BS error, a subscript out of range.
;; Also: BSERR (GWBAS)
.proc SubscriptOutOfRangeError
    LD DE,ERROR_SUBSCRIPT_OUT_OF_RANGE ; Subscript out of range
    JP ReportError
.endproc

;; Checks the rest of an array's name once its first two characters and type match, then goes on in <FindArray>.
;;
;; In:    HL = the entry's second character
;; Out:   zero = set at <FindArray::CheckMatch> if the names match
.proc CheckArrayName
    INC HL                          ; HL = the count of the other characters
    LD A,[NameLength]               ; the same length?
    CP [HL]
    JP NZ,FindArray::SkipCounted
    INC HL
    OR A
    JP Z,FindArray::CheckMatch      ; a two-character name: found, zero set
    DEC HL
    CALL CompareRestOfName
    JP FindArray::CheckMatch        ; zero = found
.endproc

;; Makes a new array at the end of the arrays, zeroes it, and finds the element unless DIM is making it.
;;
;; Each dimension's size is its subscript plus one if DIM gave it, otherwise 11 (10 in OPTION BASE 1).
;;
;; In:    HL = <ArraysEnd>, C, B, <NameLength> and <NameBuffer> = the name, the stack = the subscript count, the
;;   subscripts
;; Out:   DE = the element's address, HL = the text
;; Errors: OM error
;; Also: NOTFDD (GWBAS)
.proc CreateArray
    LD A,[ValueType]                ; the type
    LD [HL],A
    INC HL
    LD E,A                          ; DE = an element's size
    LD D,$00
    POP AF                          ; A = the subscript count
    JP Z,ReturnNoArray              ; zero set: from FindArrayToErase, nothing to make
    LD [HL],C                       ; the name
    INC HL
    LD [HL],B
    CALL StoreRestOfName            ; and the rest of it
    INC HL
    LD C,A                          ; C = the number of dimensions
    CALL CheckStackRoom
    INC HL                          ; skip the size, stored last
    INC HL
    LD [Work3],HL                   ; where the dimension count goes
    LD [HL],C
    INC HL
    LD A,[Dimensioning]             ; carry = set for DIM
    RLA
    LD A,C
    ;; Also: LOPPTA (GWBAS)
    NextDimension:
    JP C,TakeSubscript
    PUSH AF
    LD A,[OptionBase]               ; 0 gives 11 elements, 1 gives 10
    XOR $0B
    LD C,A
    LD B,$00
    POP AF
    JP NC,StoreSize
    ;; Also: POPDIM (GWBAS)
    TakeSubscript:
    POP BC                          ; BC = DIM's subscript
    INC BC                          ; plus element zero
    ;; Also: NOTDIM (GWBAS)
    StoreSize:
    LD [HL],C                       ; this dimension's size
    PUSH AF
    INC HL
    LD [HL],B
    INC HL
    CALL MultiplyUnsigned           ; DE = the size so far
    POP AF
    DEC A
    JP NZ,NextDimension
    PUSH AF                         ; keep the DIM carry
    LD B,D                          ; BC = the elements' size
    LD C,E
    EX DE,HL                        ; DE = the first element
    ADD HL,DE                       ; HL = the end
    JP C,OutOfMemoryError
    CALL CheckMemoryRoom            ; room for it?
    LD [ArraysEnd],HL
    ;; Also: ZERITA (GWBAS)
    ZeroByte:
    DEC HL                          ; zero the elements
    LD [HL],$00
    CALL CompareHlDe
    JP NZ,ZeroByte
    INC BC                          ; the size, with the dimension count
    LD D,A                          ; D = 0
    LD HL,[Work3]
    LD E,[HL]                       ; E = the number of dimensions
    EX DE,HL
    ADD HL,HL                       ; two bytes for each
    ADD HL,BC
    EX DE,HL                        ; DE = the array's size
    DEC HL
    DEC HL
    LD [HL],E                       ; store it
    INC HL
    LD [HL],D
    INC HL                          ; HL = the dimension count
    POP AF
    JP C,FindElement::Done          ; DIM only makes the array
.endproc

;; Works out the address of the element the stacked subscripts give.
;;
;; The offset is built a dimension at a time, then multiplied by the element's size: 2, 3, 4 or 8. A pointer to the
;; next dimension takes each subscript's place on the stack, and after the last one it points at the first element.
;;
;; In:    HL = the array's dimension count, A = 0, the stack = the subscripts
;; Out:   DE = the element's address, HL = <Work2>, the text after the subscripts
;; Errors: BS error for a subscript too large
;; Also: GETDEF (GWBAS)
.proc FindElement
    LD B,A                          ; BC = the offset, 0
    LD C,A
    LD A,[HL]                       ; A = the number of dimensions
    INC HL
    .byte $16                       ; LD D,n: skips the POP
    ;; Also: INLPNM (GWBAS)
    NextSubscript:
    POP HL                          ; HL = the next dimension's size
    LD E,[HL]                       ; DE = it
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL                      ; keep the pointer, HL = the subscript
    PUSH AF
    CALL CompareHlDe                ; below the size?
    JP NC,SubscriptOutOfRangeError
    CALL MultiplyUnsigned           ; DE = the offset times the size
    ADD HL,DE                       ; plus the subscript
    POP AF
    DEC A
    LD B,H                          ; BC = the offset
    LD C,L
    JP NZ,NextSubscript
    LD A,[ValueType]                ; the element's size
    LD B,H
    LD C,L
    ADD HL,HL                       ; times 2
    SUB $04
    JP C,SmallValue                 ; an integer or string
    ADD HL,HL                       ; times 4 for a single
    JP Z,AddStart
    ADD HL,HL                       ; times 8 for a double
    ;; Also: SMLVAL (GWBAS)
    SmallValue:
    OR A                            ; odd parity for an integer, even for a string
    JP PO,AddStart
    ADD HL,BC                       ; times 3 for a string
    ;; Also: DONMUL (GWBAS)
    AddStart:
    POP BC                          ; BC = the first element
    ADD HL,BC
    EX DE,HL
    ;; Also: FINNOW (GWBAS)
    Done:
    LD HL,[Work2]                   ; the text after the subscripts
    RET
.endproc

;; Returns nonzero to ERASE for an array that does not exist, popping the text pointer <FindArrayToErase> pushed.
;;
;; Out:   A = $FF, carry = set, zero = clear, HL = the text
;; Also: PTRRNZ (GWBAS)
.proc ReturnNoArray
    SCF
    SBC A,A
    POP HL
    RET
.endproc

;; Adds the count at HL, and one, to HL: skips a long name's count and characters.
;;
;; In:    HL = the count
;; Out:   HL = past the characters, A = the count
;; Keeps: BC, DE
;; Also: IADAHL (GWBAS)
.proc SkipCountedName
    LD A,[HL]
    INC HL
.endproc

;; Adds A to HL.
;;
;; In:    A = the number, HL = the address
;; Out:   HL = HL + A
;; Keeps: A, BC, DE
;; Also: ADDAHL (GWBAS)
.proc AddAToHl
    PUSH BC
    LD B,$00
    LD C,A
    ADD HL,BC
    POP BC
    RET
.endproc

;; Stores <NameLength> and the characters in <NameBuffer> after HL, in a new variable's or array's entry.
;;
;; In:    HL = the byte before where they go
;; Out:   HL = the last byte stored
;; Keeps: A, BC, DE
;; Also: NPUTSB (GWBAS)
.proc StoreRestOfName
    PUSH BC
    PUSH DE
    PUSH AF
    LD DE,NameLength                ; NameLength, then NameBuffer
    LD A,[DE]
    LD B,A                          ; B = the count, and the count itself
    INC B
    ;; Also: SLPLNG (GWBAS)
    NextCharacter:
    LD A,[DE]
    INC DE
    INC HL
    LD [HL],A
    DEC B
    JP NZ,NextCharacter
    POP AF
    POP DE
    POP BC
    RET
.endproc

;; Compares the characters after a table entry's count with those in <NameBuffer>.
;;
;; In:    HL = the entry's count of other characters, A = the count, the same as <NameLength>
;; Out:   zero = set if they match, HL = past the characters, A = $FF if they don't
;; Keeps: BC, DE
.proc CompareRestOfName
    PUSH DE
    PUSH BC
    LD DE,NameBuffer
    LD B,A
    INC HL
    INC B
    NextCharacter:
    DEC B
    JP Z,Done                       ; all match
    LD A,[DE]
    INC DE
    CP [HL]
    INC HL
    JP Z,NextCharacter
    LD A,B                          ; skip the rest
    DEC A
    CALL NZ,AddAToHl
    XOR A                           ; A = $FF, zero clear
    DEC A
    Done:
    POP BC
    POP DE
    RET
.endproc
