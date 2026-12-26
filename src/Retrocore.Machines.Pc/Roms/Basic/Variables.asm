; retrocore: style=strict

;; `EDIT`, the printing of listed characters, `DIM`, and the search for a variable or array element by name, which
;; creates it when it does not exist.
;;
;; A simple variable's entry is its type (which is also its value's size), the first two characters of its name, a
;; count of the name's other characters, those characters with bit 7 set, and the value. An array's entry has the same
;; type and name, then the size of the rest in two bytes, the number of dimensions, the size of each dimension in two
;; bytes with the last subscript's first, and the elements.

;; Runs `EDIT`: shows a line for the user to change on the screen.
;;
;; In: BX = the text after `EDIT`
;; Errors: Illegal function call if anything follows the line number, Undefined line number
;; Also: EDIT (GWBAS)
.proc EditStatement
    call ReadLineOrDot                  ; DX = the line number
    je EditProgramLine
    jmp IllegalFunctionCall
.endproc

;; Shows a program line, puts the cursor at its start and goes to the command loop, which reads it back from the screen.
;;
;; It drops the return address and never returns.
;;
;; In: DX = the line number, SP = at the return address
;; Errors: Undefined line number
;; Also: EREDIT (GWBAS)
.proc EditProgramLine
    pop bx
    mov [DotLine], dx                   ; the line that a period stands for
    call FindLine                       ; CX = the line, carry set if it exists
    jb ShowLine
    jmp UndefinedLine

    ShowLine:
    mov bx, cx
    inc bx                              ; past the link to the next line
    inc bx
    mov dx, [bx]                        ; the line number
    inc bx
    inc bx
    push bx
    xchg bx, dx
    call PrintInteger
    pop bx                              ; BX = the line's text
    mov al, [bx]
    cmp al, 9                           ; a tab after the number needs no space
    je ShowText
    mov al, ' '
    call PrintCharacter

    ShowText:
    call ExpandLine                     ; make it text in <InputBuffer>
    mov bx, InputBuffer
    call PrintExpandedLine
.if VERSION >= 2
    call EndListedLine                  ; without a blank line when the text fills its last screen line
.else
    call PrintNewLine
.endif

    ; Go back up to the first screen line of the text.
    mov bx, [CursorLine]
    dec bl                              ; the text's last screen line
    je SetCursorThere

    LineAbove:
    dec bl
    je SetCursorThere
    call GetLineEnd                     ; does the text go on from this line?
    je LineAbove

    SetCursorThere:
    inc bl
    call MoveCursor
    jmp CommandLoop
.endproc

;; Prints a character of a listing, turning a line feed into a new line.
;;
;; On the screen a line feed is printed as a Return. In a file it is followed by one, and AL returns the line feed.
;;
;; In: AL = the character
;; Out: AL = the character
;; Also: OUTCH1 (GWBAS)
.proc PrintListedCharacter
    cmp al, $0A
    je LineFeed
    jmp PrintCharacter

    LineFeed:
    push bx
    mov bx, [ActiveFile]                ; the file in use, 0 for none
    mov al, bh
    or al, bl
    pop bx
    mov al, $0A
    jne ToFile
    push ax
    mov al, $0D
    call PrintCharacter
    pop ax
    ret

    ;; Also: OUTCH2 (GWBAS)
    ToFile:
    call PrintCharacter
    mov al, $0D
    call PrintCharacter
    mov al, $0A
    ret
.endproc

;; Goes on to the next array of a `DIM` after a comma, or returns at the end of the statement.
;;
;; <DimStatement> pushes this address, so that <FindVariable>'s code returns here after each array.
;;
;; In: BX = the text after an array's dimensions
;; Errors: Syntax error for anything but a comma
;; Also: DIMCON (GWBAS)
.proc ContinueDim
    dec bx
    call GetNextCharacter
    jne NextDim

    Return:
    ret
.endproc

;; Checks for the comma between the arrays of a `DIM`.
.proc NextDim
    call CheckCharacter
    .byte ','
    ; Falls into <DimStatement>.
.endproc

;; Runs `DIM`: creates each array in the list with the sizes given.
;;
;; In: BX = the text after `DIM`
;; Out: BX = the end of the statement
;; Errors: Syntax error for a bad name, Duplicate Definition for an array that exists already, Subscript out of range,
;;     Out of memory
;; Also: DIM (GWBAS)
.proc DimStatement
    mov cx, ContinueDim-ROM_BASE        ; where each array returns to
    push cx
    mov al, $C8                         ; for <Dimensioning>: nonzero, and bit 7 set for <CreateArray>
    jmps FindWithDimFlag
.endproc

;; Finds the variable or array element named at BX, creating it if it does not exist.
;;
;; A subscript can hold variables too, so what this needs to keep meanwhile is on the stack.
;;
;; In: BX = the text, at the name
;; Out: DX = the value's address, BX = the text after the name and any subscripts, ValueType = the type: 2 integer, 3
;;     string, 4 single, 8 double
;; Errors: Syntax error for a name that doesn't start with a letter or has over 40 characters, Subscript out of range,
;;     Out of memory
;; Also: PTRGET (GWBAS)
.proc FindVariable
    xor al, al                          ; not `DIM`
    ; Falls into <FindWithDimFlag>.
.endproc

;; Finds a variable as <FindVariable> does, or creates an array for `DIM`.
;;
;; In: AL = the value for <Dimensioning>, BX = the text, at the name
;; Also: PTRGT1 (GWBAS)
.proc FindWithDimFlag
    mov [Dimensioning], al
    mov cl, [bx]                        ; the first character
    ; Falls into <FindNamedVariable>.
.endproc

;; Finds a variable as <FindVariable> does, given its first character. A user function's name has bit 7 set in it.
;;
;; In: CL = the first character for the entry, BX = the text, at the name, Dimensioning = 0, or nonzero for `DIM`
;; Also: PTRGT2 (GWBAS)
.proc FindNamedVariable
    int $B3                             ; a hook for Disk and Advanced BASIC
    call IsTextLetter
    jae ReadSecond
    jmp SyntaxError

    ReadSecond:
    xor al, al
    mov ch, al                          ; CH = the second character, none yet
    mov [NameLength], al                ; no further characters
    inc bx
    mov al, [bx]
    cmp al, '.'                         ; anything below it ends the name
    jb ReadType
    je SecondCharacter
    cmp al, '9'+1
    jae CheckLetter
    cmp al, '0'
    jae SecondCharacter

    ;; Also: PTRGT3 (GWBAS)
    CheckLetter:
    call IsLetter
    jb ReadType

    ;; Also: ISSEC (GWBAS)
    SecondCharacter:
    mov ch, al                          ; CH = the second character 
    push cx
    mov ch, $FF                         ; CH counts the characters after the second
    mov dx, NameLength                  ; the second goes there too, and the count replaces it below

    ;; Also: VMORCH (GWBAS)
    StoreCharacter:
    or al, $80                          ; bit 7 lets `ERASE` scan a name backwards
    inc ch
    mov di, dx
    stosb
    inc dx
    inc bx
    mov al, [bx]
    cmp al, '9'+1
    jae CheckNextLetter
    cmp al, '0'
    jae StoreCharacter

    ;; Also: VMORC1 (GWBAS)
    CheckNextLetter:
    call IsLetter
    jae StoreCharacter
    cmp al, '.'
    je StoreCharacter
    mov al, ch
    cmp al, 39                          ; at most 38 more, 40 in all
    jb StoreCount
    jmp SyntaxError

    StoreCount:
    pop cx
    mov [NameLength], al
    mov al, [bx]                        ; the character after the name

    ;; Also: NOSEC (GWBAS)
    ReadType:
    cmp al, '%'+1                       ; the characters for types are below this
    jae DefaultType
    mov dx, ChooseSearch-ROM_BASE       ; a match returns there, with the type in DH
    push dx
    mov dh, 2                           ; % integer
    cmp al, '%'
    je ContinueDim::Return
    inc dh                              ; $ string
    cmp al, '$'
    jne TrySingle

    TypeFound:
    ret

    TrySingle:
    inc dh                              ; ! single
    cmp al, '!'
    je TypeFound
    mov dh, 8                           ; # double
    cmp al, '#'
    je TypeFound
    pop ax                              ; none of them: drop the address

    ;; Also: TABTYP (GWBAS)
    DefaultType:
    mov al, cl                          ; the first letter's own type, from `DEFINT` and the like
    and al, $7F                         ; without a user function's bit
    mov dl, al
    mov dh, 0
    push bx
    mov bx, DefaultTypes-'A'
    add bx, dx
    mov dh, [bx]
    pop bx
    dec bx                              ; there is no type character to step over
    ; Falls into <ChooseSearch>.
.endproc

;; Goes on to look for a simple variable, an array element or the array that `ERASE` names.
;;
;; In: DH = the type, BX = the text, at the last character of the name with its type character, CL, CH = the name's
;;     first two characters (CH = 0 for one), <NameLength> and the bytes after it = the rest of the name
;; Out: DX = the value's address, BX = the text after the name, as for <FindVariable>
;; Also: HAVTYP (GWBAS)
.proc ChooseSearch
    mov al, dh
    mov [ValueType], al
    call GetNextCharacter               ; past the name
    mov al, [SubscriptMode]
    dec al
    jne CheckMode
    jmp FindArrayToErase                ; 1: `ERASE` wants the array as a whole

    CheckMode:
    js CheckSubscripts
    jmp FindSimpleVariable              ; 2 to $80: no subscripts here

    CheckSubscripts:
    mov al, [bx]
    sub al, '('                         ; ( or [ starts the subscripts
    jne CheckBracket
    jmp ReadSubscripts                  ; AL = 0: no subscripts so far

    CheckBracket:
    sub al, '['-'('
    jne FindSimpleVariable
    jmp ReadSubscripts
.endproc

;; Searches for the simple variable whose name and type have been read, creating it if it does not exist.
;;
;; While a user function is evaluated (<NoFunctions> nonzero), its parameters in <ActiveParameters> are searched first.
;;
;; In: BX = the text after the name, CL, CH = the name's first two characters, NameLength = the count of the others,
;;     with them after it, ValueType = the type
;; Out: DX = the value's address, BX = the text
;; Errors: Out of memory
;; Also: NOARYS (GWBAS)
.proc FindSimpleVariable
    xor al, al                          ; subscripts are allowed again
    mov [SubscriptMode], al
    push bx                             ; keep the text pointer
    mov al, [NoFunctions]
    or al, al
    mov [SearchingParameters], al       ; nonzero while the parameters are searched
    je SearchVariables
    mov bx, [ParameterLength]
    mov dx, ActiveParameters
    add bx, dx
    mov [SearchLimit], bx               ; the end of the parameters
    xchg bx, dx                         ; BX = the first one
    jmp FindInVariables
.endproc

;; Goes on when a search has reached <SearchLimit>: after the parameters it searches the simple variables, and after
;; those it creates the variable.
;;
;; In: DX = the end of the table searched, CL, CH = the name's first two characters, SP = at the text pointer
;; Also: NOTFNS (GWBAS)
.proc VariableNotFound
    mov al, [SearchingParameters]
    or al, al
    je CreateVariable
    xor al, al
    mov [SearchingParameters], al
    ; Falls into <SearchVariables>.
.endproc

;; Searches the simple variables, from <VariablesStart> to <ArraysStart>.
;;
;; In: CL, CH = the name's first two characters, NameLength = the count of the others, with them after it, ValueType =
;;     the type, SP = at the text pointer
;; Also: SNFUNS (GWBAS)
.proc SearchVariables
    mov bx, [ArraysStart]
    mov [SearchLimit], bx
    mov bx, [VariablesStart]
    jmp FindInVariables
.endproc

;; Finds a variable as <FindVariable> does, but returns DX = 0 for a simple variable that does not exist, instead of
;; creating it. A new array is created.
;;
;; <CreateVariable> knows this caller by the return address, <FindExistingVariable::LoadFoundVariable>.
;;
;; In: BX = the text, at the name
;; Out: DX = the value's address, or 0 with AL = 0 if there is no such variable, BX = the text after the name
;; Also: PTRGTN (GWBAS)
.proc FindExistingVariable
    call FindVariable

    ;; Also: PTRGTR (GWBAS)
    LoadFoundVariable:
    ret
.endproc

;; Returns DX = 0 from <FindVariable>, for <FindExistingVariable>.
;;
;; In: BX = the return address, SP = at a word to drop, then the text pointer
;; Out: DX = 0, AL = 0, BX = the text
;; Also: VARNOT (GWBAS)
.proc ReturnNoVariable
    xor al, al
    mov dh, al
    mov dl, al
    pop cx                              ; drop the table's end
    pop si
    xchg bx, si
    push si                             ; stack the return address, with BX = the text
    ret
.endproc

;; Makes a new simple variable at the end of the variables, moving the arrays up, with zero as its value.
;;
;; Two callers get something else. <FindExistingVariable> gets DX = 0, through <ReturnNoVariable>. The expression
;; evaluator, at <LoadFoundVariable>, gets zero or an empty string in the accumulator, and no variable is made.
;;
;; In: DX = the end of the variables, CL, CH = the name's first two characters, NameLength = the count of the
;;     others, with them after it, ValueType = the type, SP = at the text pointer, then the return address
;; Out: DX = the value's address, BX = the text
;; Errors: Out of memory
;; Also: SMKVAR (GWBAS)
.proc CreateVariable
    pop bx                              ; BX = the text
    pop si
    xchg bx, si
    push si                             ; stack it, with BX = the return address
    push dx
    mov dx, FindExistingVariable::LoadFoundVariable-ROM_BASE
    cmp bx, dx
    je ReturnNoVariable                 ; from <FindExistingVariable>
    mov dx, LoadFoundVariable-ROM_BASE
    cmp bx, dx
    pop dx                              ; the end of the table
    je Missing                          ; from the evaluator
    pop si
    xchg bx, si
    push si                             ; the return address goes back, under the text
    push bx
    push cx                             ; the name's first two characters
    mov al, [ValueType]
    mov ch, al
    mov al, [NameLength]
    add al, ch
    inc al
    mov cl, al                          ; the value's size, the other characters and their count
    push cx                             ; CH = the type
    mov ch, 0
    inc cx                              ; and the type and the first two characters
    inc cx
    inc cx
    mov bx, [ArraysEnd]
    push bx
    add bx, cx                          ; the new end of the arrays
    pop cx
    push bx
    call MoveBlockUp                    ; move the arrays up. CX = where they start now.
    pop bx
    mov [ArraysEnd], bx
    mov bx, cx
    mov [ArraysStart], bx

    ;; Also: ZEROER (GWBAS)
    ZeroByte:
    dec bx                              ; zero the entry, down to DX
    mov byte [bx], 0
    cmp bx, dx
    jne ZeroByte
    pop dx
    mov [bx], dh                        ; the type
    inc bx
    pop dx
    mov [bx], dx                        ; the first two characters
    inc bx
    call StoreRestOfName
    xchg bx, dx
    inc dx                              ; DX = the value
    pop bx                              ; BX = the text
    ret

    ; Return zero to the evaluator's caller. Its own return address has been dropped.
    Missing:
.if VERSION >= 2
    call SetDoubleZero                  ; the whole accumulator = 0
    jmps ReturnMissingValue
.else
    xor al, al
    mov [Fac], al                       ; a zero exponent makes a single or a double zero
    mov bh, al
    mov bl, al
    mov [AccumulatorLow], bx
    ; Falls into <ReturnMissingValue>.
.endif
.endproc

.if VERSION >= 2
;; Ends the error trap and closes all files, for `END`.
.proc CloseFilesForEnd
    mov byte [InErrorHandler], 0
    jmp CloseAllFiles
.endproc
.endif

;; Returns the value of a variable that does not exist, whose accumulator is zero already: a string becomes empty.
;;
;; In: SP = at the text pointer, then the return address of the evaluator's caller
;; Out: BX = the text
.proc ReturnMissingValue
    call TestValueType
    jne PopText
    mov bx, FakeLineEnd                 ; a zero byte serves as an empty string's descriptor
    mov [AccumulatorLow], bx

    ;; Also: POPHR2 (GWBAS)
    PopText:
    pop bx
    ret
.endproc

;; Evaluates an array's subscripts onto the stack, then looks the array up.
;;
;; Each subscript can use <FindVariable> too, so <Dimensioning>, <ValueType> and the name go on the stack meanwhile.
;; With `OPTION BASE 1`, a subscript is made one less.
;;
;; In: BX = the text, at the ( or [, AL = 0, CL, CH = the name's first two characters, NameLength = the count of the
;;     others, with them after it
;; Out: DX = the element's address except for `DIM`, BX = the text after the subscripts
;; Errors: Syntax error for a bad list, Subscript out of range, Duplicate Definition when `DIM` names an array that
;;     exists, Out of memory
;; Also: ISARY (GWBAS)
.proc ReadSubscripts
    push bx
    mov bx, [Dimensioning]              ; BL = it, BH = <ValueType>
    pop si
    xchg bx, si
    push si                             ; stack them, with BX = the text
    mov dh, al                          ; no subscripts so far

    ;; Also: INDLOP (GWBAS)
    NextSubscript:
    push dx                             ; the number of subscripts so far
    push cx                             ; the name's first two characters
    mov dx, NameLength
    mov si, dx
    lodsb
    or al, al
    je ShortName

    ; Keep the rest of a long name on the stack: (<NameLength> + 2) / 2 words for the count and the characters.
    xchg bx, dx                         ; BX = NameLength's address, DX = the text
    add al, 2
    rcr al, 1
    mov cl, al
    call CheckStackRoom
    mov al, cl

    ;; Also: LPPSNM (GWBAS)
    PushName:
    mov cl, [bx]
    inc bx
    mov ch, [bx]
    inc bx
    push cx
    dec al
    jne PushName
    push bx                             ; the end of the bytes pushed
    mov al, [NameLength]
    push ax
    xchg bx, dx                         ; BX = the text
    call SkipAndEvaluateNonNegative     ; DX = the subscript
    pop ax
    mov [NameWork], bx                  ; keep the text pointer
    pop bx
    add al, 2
    rcr al, 1

    ;; Also: LPLNAM (GWBAS)
    PopName:
    pop cx                              ; put the name back, from its end
    dec bx
    mov [bx], ch
    dec bx
    mov [bx], cl
    dec al
    jne PopName
    mov bx, [NameWork]
    jmps ApplyBase

    ;; Also: SHTNAM (GWBAS)
    ShortName:
    call SkipAndEvaluateNonNegative     ; DX = the subscript
    xor al, al
    mov [NameLength], al                ; as it was

    ;; Also: LNGNAM (GWBAS)
    ApplyBase:
    mov al, [OptionBase]
    or al, al
    je StackSubscript
    or dx, dx
    jne LessOne
    jmp SubscriptOutOfRangeError        ; 0 is not allowed with `OPTION BASE 1`

    LessOne:
    dec dx

    ;; Also: OPTB0 (GWBAS)
    StackSubscript:
    pop cx                              ; the name's first two characters
    pop ax
    xchg al, ah
    sahf                                ; AL = the subscripts so far
    xchg bx, dx                         ; BX = the subscript, DX = the text
    pop si
    xchg bx, si
    push si                             ; stack it below <Dimensioning> and <ValueType>
    push bx
    xchg bx, dx
    inc al
    mov dh, al                          ; count it
    mov al, [bx]
    cmp al, ','
    je NextSubscript
    cmp al, ')'
    je EndOfList
    cmp al, ']'
    je EndOfList
    jmp SyntaxError

    EndOfList:
    call GetNextCharacter
    mov [Work2], bx                     ; keep the text pointer
    pop bx
    mov [Dimensioning], bx              ; <ValueType> too
    mov dl, 0                           ; these flags, with zero clear, mean that there are subscripts
    push dx                             ; their number in the high byte
    jmps SearchArrays
.endproc

;; Finds the array that `ERASE` names, as a whole.
;;
;; In: BX = the text after the name, CL, CH = the name's first two characters, NameLength = the count of the others,
;;     with them after it, ValueType = the type, zero = set, AL = 0
;; Out: BX = the text; when the array exists, zero = set, AL = 0, CX = the address of its dimension count and DX = the
;;     number of bytes from there on; otherwise zero = clear, AL = $FF
;; Also: ERSFIN (GWBAS)
.proc FindArrayToErase
    push bx
    lahf
    xchg al, ah
    push ax                             ; zero set means that there are no subscripts
    xchg al, ah
    ; Falls into <SearchArrays>.
.endproc

;; Searches the arrays, from <ArraysStart> to <ArraysEnd>. It goes on in <ArrayFound> or <CreateArray>.
;;
;; In: CL, CH = the name's first two characters, NameLength = the count of the others, with them after it, ValueType =
;;     the type, SP = at the number of subscripts in the high byte and flags in the low one, then the subscripts
.proc SearchArrays
    mov bx, [ArraysStart]
    jmp FindInArrays
.endproc

;; Goes on when a search has found the array: finds the element, or returns the whole array for `ERASE`.
;;
;; In: BX = the array's dimension count, DX = the number of bytes from there on, SP = at the number of subscripts in
;;     the high byte and flags in the low one, then the subscripts
;; Errors: Duplicate Definition for `DIM`, Subscript out of range when the array has another number of dimensions
;; Also: ARYEXT (GWBAS)
.proc ArrayFound
    mov al, [Dimensioning]
    or al, al
    je CheckErase
    jmp DuplicateDefinition             ; `DIM` of an array that exists

    CheckErase:
    pop ax
    xchg al, ah
    sahf                                ; AL = the number of subscripts
    mov cx, bx
    jne CopyUpward
    jmp PopBxAndReturn                  ; for `ERASE`: BX = the text pointer

    CopyUpward:
    sub al, [bx]
    jne SubscriptOutOfRangeError
    jmp FindElement                     ; AL = 0
.endproc

;; Reports a `Subscript out of range` error.
;; Also: BSERR (GWBAS)
.proc SubscriptOutOfRangeError
    mov dx, ERROR_SUBSCRIPT_OUT_OF_RANGE
    jmp ReportError
.endproc

;; Makes a new array at the end of the arrays, with all elements zero, and finds the element unless `DIM` makes it.
;;
;; `DIM` gives the largest subscript of each dimension. For an array made without it, that is 10.
;;
;; In: BX = <ArraysEnd>, CL, CH = the name's first two characters, NameLength = the count of the others, with them
;;     after it, ValueType = the type, SP = at the number of subscripts in the high byte and flags in the low one, then
;;     the subscripts
;; Out: BX = the text, DX = the element's address except for `DIM`
;; Errors: Out of memory, Subscript out of range
;; Also: NOTFDD (GWBAS)
.proc CreateArray
    mov al, [ValueType]
    mov [bx], al                        ; the type
    inc bx
    mov dl, al
    mov dh, 0                           ; DX = an element's size, multiplied by each dimension below
    pop ax
    xchg al, ah
    sahf                                ; AL = the number of subscripts
    jne StoreName
    jmp ReturnNoArray                   ; zero set, for `ERASE`: there is no such array

    StoreName:
    mov [bx], cl                        ; the first two characters
    inc bx
    mov [bx], ch
    call StoreRestOfName
    inc bx
    mov cl, al
    call CheckStackRoom
    inc bx                              ; past the size, which is stored last
    inc bx
    mov [Work3], bx                     ; where the dimension count is
    mov [bx], cl
    inc bx
    mov al, [Dimensioning]
    rcl al, 1                           ; carry set for `DIM`
    mov al, cl

    ;; Also: LOPPTA (GWBAS)
    NextDimension:
    jb TakeSubscript
    lahf
    push ax
    mov al, [OptionBase]
    xor al, 11                          ; 11 elements, or 10 with `OPTION BASE 1`
    mov cl, al
    mov ch, 0
    pop ax
    sahf
    jae StoreSize                       ; always taken: carry is clear. The subscripts stay for <FindElement>.

    ;; Also: POPDIM (GWBAS)
    TakeSubscript:
    pop cx                              ; the largest subscript, from `DIM`
    lahf
    inc cx                              ; and element 0
    sahf

    ;; Also: NOTDIM (GWBAS)
    StoreSize:
    mov [bx], cl
    lahf
    push ax                             ; keep the count and carry
    inc bx
    mov [bx], ch
    inc bx
    call MultiplyUnsigned               ; DX = DX * CX: the size so far
    pop ax
    sahf
    dec al                              ; it keeps carry
    jne NextDimension
    lahf
    push ax                             ; carry set for `DIM`, and AL = 0
    mov ch, dh                          ; CX = the size of all elements
    mov cl, dl
    xchg bx, dx                         ; DX = the first element
    add bx, dx
    jae CheckRoom
    jmp OutOfMemoryError

    CheckRoom:
    call CheckMemoryRoom
    mov [ArraysEnd], bx

    ;; Also: ZERITA (GWBAS)
    ZeroByte:
    dec bx                              ; zero the elements
    mov byte [bx], 0
    cmp bx, dx
    jne ZeroByte

    ; The size to store counts the elements, the dimension count and two bytes for each dimension.
    xor al, al
    inc cx
    mov dh, al
    mov bx, [Work3]
    mov dl, [bx]                        ; DX = the number of dimensions
    xchg bx, dx
    add bx, bx
    add bx, cx
    xchg bx, dx
    dec bx
    dec bx
    mov [bx], dx
    inc bx
    inc bx                              ; BX = the dimension count
    pop ax
    sahf
    jb FindElement::ReturnText          ; `DIM` needs no element
    ; Falls into <FindElement>.
.endproc

;; Works out the address of an array's element from the stacked subscripts.
;;
;; The dimensions are stored in the order the subscripts come off the stack, the last one first. For each, the offset
;; so far is multiplied by the dimension's size and the subscript is added.
;;
;; In: BX = the array's dimension count, AL = 0, SP = at the subscripts, the last one on top
;; Out: DX = the element's address, BX = the text after the subscripts
;; Errors: Subscript out of range
;; Also: GETDEF (GWBAS)
.proc FindElement
    mov ch, al                          ; CX = the offset, 0
    mov cl, al
    mov al, [bx]                        ; AL = the number of dimensions
    inc bx
    .byte $B6                           ; MOV DH,NN: skips the next instruction

    ;; Also: INLPNM (GWBAS)
    NextSubscript:
    pop bx                              ; BX = the next dimension's size
    mov dx, [bx]
    inc bx
    inc bx
    pop si
    xchg bx, si
    push si                             ; stack its address, with BX = the subscript
    push ax
    cmp bx, dx
    jb InRange
    jmp SubscriptOutOfRangeError

    InRange:
    call MultiplyUnsigned               ; DX = the offset times the size
    add bx, dx
    pop ax
    dec al
    mov cx, bx
    jne NextSubscript

    ; Multiply the offset by an element's size: 2, 3, 4 or 8 bytes.
    mov al, [ValueType]
    mov cx, bx
    add bx, bx                          ; times 2
    sub al, 4
    jb SmallValue
    add bx, bx                          ; times 4
    or al, al
    je AddStart                         ; single precision
    add bx, bx                          ; times 8

    ; AL has an odd number of bits set for an integer ($FE) and a double (4), and an even number for a string ($FF).
    ;; Also: SMLVAL (GWBAS)
    SmallValue:
    or al, al
    jp TimesThree
    jmp AddStart

    TimesThree:
    add bx, cx

    ;; Also: DONMUL (GWBAS)
    AddStart:
    pop cx                              ; the address after the last size: the first element
    add bx, cx
    xchg bx, dx

    ;; Returns the text pointer, without an element for `DIM`.
    ;; Also: FINNOW (GWBAS)
    ReturnText:
    mov bx, [Work2]
    ret
.endproc

;; Tells `ERASE` that there is no such array.
;;
;; In: SP = at the text pointer that <FindArrayToErase> pushed, then the return address
;; Out: AL = $FF, carry = set, zero = clear, BX = the text
;; Also: PTRRNZ (GWBAS)
.proc ReturnNoArray
    stc
    sbb al, al
    pop bx
    ret
.endproc

;; Steps over a count and as many bytes after it: the rest of a name in a variable's or array's entry.
;;
;; In: BX = the count's address
;; Out: BX = the address after the bytes, AL = the count
;; Keeps: CX, DX
;; Also: IADAHL (GWBAS)
.proc SkipCountedName
    mov al, [bx]
    inc bx
    ; Falls into <AddToPointer>.
.endproc

;; Adds AL, unsigned, to BX.
;;
;; In: AL = the number, BX = the address
;; Out: BX = their sum
;; Keeps: AX, CX, DX
;; Also: ADDAHL (GWBAS)
.proc AddToPointer
    push cx
    mov ch, 0
    mov cl, al
    add bx, cx
    pop cx
    ret
.endproc

;; Stores a name's count of further characters, and those characters, in a new entry.
;;
;; In: BX = the byte before where they go
;; Out: BX = the last byte stored
;; Keeps: AL, CX, DX
;; Also: NPUTSB (GWBAS)
.proc StoreRestOfName
    push cx
    push dx
    lahf
    push ax
    mov dx, NameLength                  ; the count, and the characters after it
    mov si, dx
    lodsb
    mov ch, al
    inc ch                              ; count the count too

    ;; Also: SLPLNG (GWBAS)
    NextByte:
    mov si, dx
    lodsb
    inc dx
    inc bx
    mov [bx], al
    dec ch
    jne NextByte
    pop ax
    sahf
    pop dx
    pop cx
    ret
.endproc
