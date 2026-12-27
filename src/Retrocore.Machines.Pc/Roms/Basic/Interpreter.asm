; retrocore: style=strict

;; The statement loop, the reader that every statement gets its text from, and the statements that steer a program:
;; `FOR`, `RUN`, `GOSUB`, `GOTO`, `RETURN` and `ON`, with `DEFINT` and its kin, `DATA`, `REM` and `LET`.

;; Runs `FOR`: puts the loop's entry on the stack, then goes on in `NEXT`'s code, which gives the variable its first
;; value and skips the loop if it is past the limit already.
;;
;; The entry, from its lowest address: a word with <TOKEN_FOR> in its high byte, the loop variable's address, the text
;; after the loop's `NEXT`, the step's sign (1, 0 or $FF) and the variable's type less 3 (a byte each), 8 bytes for the
;; step and the limit, the line number of the `FOR`, and the text after the `FOR` statement. An integer loop has 4
;; unused bytes, then a word for the step and one for the limit. A single precision loop has 4 bytes for each.
;;
;; In: BX = the text, at the variable
;; Errors: Syntax error, Type mismatch for a string or double precision variable, FOR without NEXT, Out of memory, and
;;     the errors of the expressions
;; Also: FOR (GWBAS)
.proc ForStatement
    mov al, $64
    mov [SubscriptMode], al             ; not zero: the variable takes no subscript
    call FindVariable
    call CheckCharacter
    .byte TOKEN_EQUAL
    push dx                             ; the variable's address
    mov [Work], dx
    mov al, [ValueType]
    push ax
    call EvaluateExpression
    pop ax
    push bx
    call ConvertToType                  ; make the start value the variable's type
    mov bx, ForStart                    ; NEXT's code stores it in the variable
    call StoreSingle
    pop bx
    pop dx
    pop cx                              ; drop the return to NextStatement
    push bx
    call DataStatement                  ; BX = the end of the statement
    mov [LoopText], bx
    mov bx, 2                           ; skip the text pointer
    add bx, sp
    ; Falls into <FindSameFor>.
.endproc

;; Looks for a FOR entry on the loop variable DX made by this same `FOR`, and drops it with everything above it.
;;
;; In: DX = the variable's address, BX = the first entry to look at, the stack = the text
;; Also: LPFORM (GWBAS)
.proc FindSameFor
    call NextFrame                      ; the next FOR entry on the variable in DX
    jne PushFor
    add bx, cx                          ; BX = past the matching entry
    push dx                             ; keep the variable's address
    dec bx
    mov dh, [bx]                        ; DX = the text after the FOR that made it, its last word
    dec bx
    mov dl, [bx]
    inc bx
    inc bx
    push bx
    mov bx, [LoopText]
    cmp bx, dx
    pop bx
    pop dx
    jne FindSameFor
    pop dx                              ; DX = the text pointer
    mov sp, bx                          ; drop the old entry and everything above it
    mov [StatementStack], bx
    .byte $B1                           ; MOV CL,NN: skips the next instruction
    ; Falls into <PushFor>.
.endproc

;; Puts a new FOR entry on the stack, from its highest address down, as far as the limit and the step.
;;
;; Here is the integer loop's part; <PushSingleLimit> has the single precision loop's.
;;
;; In: SP = at the stacked text at `TO`
;; Also: NOTOL (GWBAS)
.proc PushFor
    pop dx                              ; DX = the text pointer
    xchg bx, dx
    mov cl, 8                           ; room for 16 bytes
    call CheckStackRoom
    push bx
    mov bx, [LoopText]                  ; stack it, and keep the text in BX
    pop si
    xchg bx, si
    push si
    push bx
    mov bx, [CurrentLine]               ; and the line in the same way
    pop si
    xchg bx, si
    push si
    call CheckCharacter                 ; TO must follow
    .byte TOKEN_TO
    call TestValueType                  ; the loop variable's type
    jne NotString
    jmp TypeMismatchError               ; strings cannot be loop variables
    NotString:
    jb TypeFits
    jmp TypeMismatchError               ; nor can double precision
    TypeFits:
    pushf                               ; negative for an integer loop
    call EvaluateExpression             ; the limit
    popf
    push bx
    js IntegerLimit
    jmp PushSingleLimit                 ; single precision
    IntegerLimit:
    call CintFunction                   ; BX = the limit
    pop si                              ; stack it, and get the text back
    xchg bx, si
    push si
    mov dx, 1                           ; the default STEP of 1
    mov al, [bx]
    cmp al, TOKEN_STEP
    jne PushIntegerStep
    call SkipAndEvaluateInteger         ; DX = the step
    PushIntegerStep:
    push dx                             ; stack the step
    push bx
    xchg bx, dx
    call GetIntegerSign                 ; AL = the sign of the step
    jmps FinishFor
.endproc

;; Stacks the limit of a single precision FOR loop, and gets its step.
;;
;; In: SP = at the stacked text after the limit, which is in the accumulator
;; Also: SNGFOR (GWBAS)
.proc PushSingleLimit
    call CsngFunction
    call GetCxDx                        ; CX, DX = the limit
    pop bx                              ; BX = the text
    push cx                             ; stack the limit
    push dx
    mov cx, $8100                       ; CX, DX = 1.0, the default step
    mov dh, cl
    mov dl, dh
    int $94                             ; a hook for Disk and Advanced BASIC
    mov al, [bx]
    cmp al, TOKEN_STEP
    mov al, 1                           ; the default step's sign
    jne PushStep
    call AfterCharacter                 ; evaluate the step
    push bx
    call CsngFunction
    call GetCxDx                        ; CX, DX = the step
    call GetNumberSign                  ; AL = its sign
    ; Falls into <FinishFor>.
.endproc

;; Takes the text pointer off the stack and goes on with <PushStep>.
;;
;; In: AL = the step's sign, CX, DX = the 4 bytes to stack, the stack = the text
;; Also: STPSGN (GWBAS)
.proc FinishFor
    pop bx                              ; BX = the text
    ; Falls into <PushStep>.
.endproc

;; Finishes the FOR entry, finds the loop's `NEXT`, and goes on in `NEXT`'s code.
;;
;; In: AL = the step's sign, CX, DX = the single precision step, or anything for an integer loop, BX = the text after
;;     the statement
;; Errors: Syntax error, FOR without NEXT
;; Also: ONEON (GWBAS)
.proc PushStep
    push cx                             ; the step, or an integer loop's unused bytes
    push dx
    mov cl, al
    call TestValueType                  ; AL = the type less 3
    mov ch, al
    push cx                             ; the step's sign and the type
    dec bx
    call GetNextCharacter
    je StatementEnds
    jmp SyntaxError                     ; the FOR statement must end here
    StatementEnds:
    call FindNext                       ; BX = the text after the matching NEXT
    call GetNextCharacter               ; its variable, if it names one
    push bx                             ; the NEXT's text pointer
    push bx
    mov bx, [LoopEndLine]               ; go on in the NEXT's line
    mov [CurrentLine], bx
    mov bx, [Work]                      ; the variable's address, and the text back in BX
    pop si
    xchg bx, si
    push si
    mov ch, TOKEN_FOR
    push cx

    ; Two words of AL and the flags: the first stands in for the return to NextStatement, and NextLoopStatement's
    ; code takes the second.
    lahf
    xchg al, ah
    push ax
    xchg al, ah
    lahf
    xchg al, ah
    push ax
    xchg al, ah
    jmp StepFromFor
.endproc

;; Puts the FOR token back on the entry that `NEXT` keeps, and goes on to the next statement.
;;
;; In: BX = the text after the `FOR` statement, SP = at the entry past its token
;; Also: NXTCON (GWBAS)
.proc ContinueFor
    mov ch, TOKEN_FOR
    push cx
    jmps NextStatement
.endproc

;; Goes to <EndOfProgram>, for <NextLine>.
;; Also: GOPRGD (GWBAS)
.proc RunPastEnd
    jmp EndOfProgram
.endproc

;; Reports a `Syntax error`, for <CheckLineEnd>.
;; Also: GOSNER (GWBAS)
.proc BadStatementEnd
    jmp SyntaxError
.endproc

;; Returns to <NextStatement>, which <BeginStatement> has put on the stack, for an empty statement.
;; Also: GORET (GWBAS)
.proc EmptyStatement
    ret
.endproc

;; Finishes fetching a statement's first character when it is below a colon, for <ExecuteStatement>.
;;
;; In: AL = the character, BX = the text at it
;; Also: GONCHR (GWBAS)
.proc FetchBelowColon
    call ReadBelowColon                 ; skip blanks; zero for the end of the line
    jmps BeginStatement
.endproc

;; Runs a statement that starts with a function's name: `MID$`, `PEN` or `STRIG`.
;;
;; In: AL = the token less <TOKEN_END>, BX = the text at it
.proc TryFunctionStatement
    int $95                             ; a hook for Disk and Advanced BASIC
    jmp RunFunctionStatement
.endproc

;; Runs an assignment without `LET`.
;; Also: GONLET (GWBAS)
.proc ImpliedLet
    jmp LetStatement
.endproc

;; Checks that a statement ended with the line, and goes on to the next line.
;;
;; In: AL = the character after the statement, BX = the text at it
;; Errors: Syntax error if it is not a zero
;; Also: GONZER (GWBAS)
.proc CheckLineEnd
    or al, al
    jne BadStatementEnd                 ; only a colon or a zero may end a statement
    inc bx
    ; Falls into <NextLine>.
.endproc

;; Starts the program line at BX: makes it the current line, prints its number under `TRON`, and runs it.
;;
;; <ReportOrTrap> comes here to run the line of an ON ERROR GOTO handler.
;;
;; In: BX = the line, at its link
;; Also: GONE4 (GWBAS)
.proc NextLine
    mov al, [bx]
    inc bx
    or al, [bx]
    je RunPastEnd                       ; a zero link: the program has run out
    inc bx
    mov dx, [bx]                        ; DX = the line number
    inc bx
    mov [CurrentLine], dx
    test byte [TraceMode], $FF
    je ExecuteStatement
    push bx
    mov al, '['                         ; the line number is shown in brackets
    call PrintCharacter
    xchg bx, dx
    call PrintInteger
    mov al, ']'
    call PrintCharacter
    pop bx
    jmps ExecuteStatement
.endproc

;; Runs the next statement, or goes on to the next line when this one ends.
;;
;; Every statement returns here. First <CheckForBreak> sees whether Control-Break was pressed, and stops the program
;; then. <StatementStack> and <StatementText> keep where the statement starts, for errors, `RESUME` and `CONT`. At the
;; end of the program it ends through <EndOfProgram>.
;;
;; In: BX = the text, at the colon or zero that ended the last statement
;; Errors: Syntax error if there is anything else
;; Also: NEWSTT (GWBAS)
.proc NextStatement
    int $96                             ; a hook for Disk and Advanced BASIC
    call CheckForBreak                  ; stop at a Control-Break
    mov [StatementStack], sp
    mov [StatementText], bx             ; where the statement starts
    mov al, [bx]
    cmp al, ':'                         ; a colon: another statement on this line
    jne CheckLineEnd
    ; Falls into <ExecuteStatement>.
.endproc

;; Gets the first character of a statement and runs it, returning to <NextStatement> afterwards.
;;
;; In: BX = the text, just before the statement
;; Also: GONE (GWBAS)
.proc ExecuteStatement
    inc bx
    mov al, [bx]
    cmp al, ':'
    jb FetchBelowColon                  ; a blank, a digit or the end of the line
    ; Falls into <BeginStatement>.
.endproc

;; Runs the statement at BX with <NextStatement> as its return address.
;;
;; In: AL = the statement's first character, zero = set for an empty statement, BX = the text at it
;; Also: GONE0 (GWBAS)
.proc BeginStatement
    mov dx, NextStatement-ROM_BASE
    push dx
    je EmptyStatement
    ; Falls into <DispatchStatement>.
.endproc

;; Goes to the statement's routine in <StatementTable> by the token in AL. Other characters start an assignment without
;; `LET`.
;;
;; The routine is entered through <GetNextCharacter>'s RET, with the character after the token in AL and its flags.
;; Tokens past the statements go to <TryFunctionStatement>.
;;
;; In: AL = the statement's first character, BX = the text at it, the stack = the routine's return address
;; Also: GONE2 (GWBAS)
.proc DispatchStatement
    sub al, TOKEN_END
    jb ImpliedLet                       ; not a token: a variable's name
    cmp al, TOKEN_LOCATE-TOKEN_END+1    ; LOCATE is the last statement
    jae TryFunctionStatement
    xor ah, ah
    add al, al
    mov si, ax
    int $97                             ; a hook for Disk and Advanced BASIC
    cs
    push word [si+StatementTable-ROM_BASE] ; GetNextCharacter returns to it
    ; Falls into <GetNextCharacter>.
.endproc

;; Fetches the next character of the program text, skipping spaces, tabs and line feeds and taking in constants.
;;
;; A constant comes back as its token, with BX at <ConstantStandIn>, a stand-in text whose next fetch goes on after the
;; constant (<ConstantText>). The constant itself is in <ConstantLow>, and <LoadConstant> moves it into the accumulator.
;;
;; In: BX = the text, just before the character
;; Out: BX = the text at the character, AL = the character, carry = set for a digit, zero = set for the end of a
;;     statement (a colon or zero)
;; Keeps: CX, DX
;; Also: CHRGTR (GWBAS)
.proc GetNextCharacter
    inc bx
    ; Falls into <CurrentCharacter>.
.endproc

;; Fetches the character at BX as <GetNextCharacter> does.
;;
;; In: BX = the text, at the character
;; Out: BX, AL, carry, zero = as <GetNextCharacter> gives them
;; Keeps: CX, DX
;; Also: CHRGT2 (GWBAS)
.proc CurrentCharacter
    mov al, [bx]
    cmp al, ':'
    jb ReadBelowColon
    ret                                 ; a colon gives zero, and anything above it neither flag
.endproc

;; Finishes <GetNextCharacter> for characters below the colon: skips blanks, takes in constants, and flags digits and
;; the end.
;;
;; In: AL = the character, BX = the text at it
;; Out: BX, AL, carry, zero = as <GetNextCharacter> gives them
;; Keeps: CX, DX
;; Also: CHRCON (GWBAS)
.proc ReadBelowColon
    cmp al, ' '
    je GetNextCharacter
    jb ControlCharacter
    cmp al, '0'                         ; carry for a digit
    cmc
    inc al                              ; zero is clear: AL is not 0
    dec al
    Return:
    ret
    ;; Also: LOWCHR (GWBAS)
    ControlCharacter:
    or al, al
    je Return                           ; zero, and no carry
    cmp al, OCTAL_CONSTANT
    jb SkipLayout
    cmp al, CONSTANT_REREAD             ; the stand-in text: give the last constant again
    jne ReadConstant
    mov al, [ConstantToken]
    or al, al                           ; no carry, and zero only if TakeConstant cleared the token
    ret
.endproc

;; Takes in the constant whose token is in AL, or goes on after one that has been read (<CONSTANT_SCANNED>).
;;
;; In: AL = the token, BX = the text at it
;; Out: BX, AL, carry, zero = as <GetNextCharacter> gives them
;; Also: NTRSCC (GWBAS)
.proc ReadConstant
    cmp al, CONSTANT_SCANNED
    je ResumeText                       ; the stand-in text's second byte
    push ax                             ; keep the token to return
    inc bx                              ; BX = the constant's value
    mov [ConstantToken], al
    sub al, INTEGER_CONSTANT
    jae SaveEmbedded                    ; an integer, single or double constant
    sub al, $F5                         ; SMALL_INTEGER less INTEGER_CONSTANT
    jae SmallInteger                    ; AL = 0 to 9
    cmp al, $FE                         ; SHORT_INTEGER less SMALL_INTEGER
    jne ReadTwoBytes
    mov al, [bx]                        ; a one-byte integer
    inc bx
    ; Falls into <SmallInteger>.
.endproc

;; Takes in a constant from 0 to 255.
;;
;; In: AL = the constant, BX = the text after it, the stack = the token
;; Also: ONEI (GWBAS)
.proc SmallInteger
    mov [ConstantText], bx              ; the text after the constant
    mov bh, 0
    ; Falls into <StoreSmallInteger>.
.endproc

;; Stores an integer constant in <ConstantLow>, and returns its token.
;;
;; In: AL = the low byte, BH = the high byte, the stack = the token
;; Out: BX, AL, carry, zero = as <GetNextCharacter> gives them
;; Also: ONEI2 (GWBAS)
.proc StoreSmallInteger
    mov bl, al
    mov [ConstantLow], bx
    mov al, 2                           ; an integer
    mov [ConstantType], al
    mov bx, ConstantStandIn
    pop ax                              ; AL = the token
    or al, al                           ; neither zero nor carry
    ret
.endproc

;; Takes in a constant of two bytes: an octal, hexadecimal or line number, or a line pointer.
;;
;; In: BX = the text at the two bytes, the stack = the token
;; Also: FRCINC (GWBAS)
.proc ReadTwoBytes
    mov al, [bx]                        ; the low byte
    inc bx
    inc bx
    mov [ConstantText], bx              ; the text after the constant
    dec bx
    mov bh, [bx]                        ; the high byte
    jmps StoreSmallInteger
.endproc

;; Moves the constant last read into the accumulator, and fetches the character after it.
;;
;; Out: BX = the text at the character after the constant, AL, carry, zero = as <GetNextCharacter> gives them
;; Also: CONFAC (GWBAS)
.proc LoadSavedConstant
    call LoadConstant
    ; Falls into <ResumeText>.
.endproc

;; Fetches the character after the constant that was read last.
;;
;; Out: BX, AL, carry, zero = as <GetNextCharacter> gives them
;; Also: CONSCN (GWBAS)
.proc ResumeText
    mov bx, [ConstantText]
    jmps CurrentCharacter
.endproc

;; Takes in an integer, single or double constant: copies it into <ConstantLow> and sets <ConstantType>.
;;
;; In: AL = the token less <INTEGER_CONSTANT>: 0, 1 or 3, BX = the text at the constant's bytes, the stack = the token
;; Out: BX, AL, carry, zero = as <GetNextCharacter> gives them
;; Keeps: CX, DX
;; Also: MAKTKN (GWBAS)
.proc SaveEmbedded
    inc al                              ; 0, 1 and 3 become the type: 2, 4 and 8
    rol al, 1
    mov [ConstantType], al
    push dx
    push cx
    mov dx, ConstantLow
    xchg bx, dx
    mov ch, al                          ; the type is the length too
    call CopyFewBytes                   ; copy it from the text, DX
    xchg bx, dx                         ; BX = the text after the constant
    pop cx
    pop dx
    mov [ConstantText], bx
    pop ax                              ; AL = the token
    mov bx, ConstantStandIn
    or al, al                           ; neither zero nor carry
    ret
.endproc

;; Skips tabs and line feeds, and goes on to <ClassifyCharacter> for other control characters.
;;
;; In: AL = the character, 1 to 10, BX = the text at it
;; Also: NOTCON (GWBAS)
.proc SkipLayout
    cmp al, 9
    jb ClassifyCharacter
    jmp GetNextCharacter                ; a tab or line feed
.endproc

;; Sets carry for a digit and zero for a zero byte.
;;
;; In: AL = the character, below a colon
;; Out: carry = set for a digit, zero = set for a zero byte
;; Keeps: AL, BX, CX, DX
;; Also: NOTLFT (GWBAS)
.proc ClassifyCharacter
    cmp al, '0'
    cmc                                 ; carry for a digit
    inc al
    dec al                              ; zero for the zero byte
    ret
.endproc

;; Moves the constant last read by <GetNextCharacter> into the accumulator, a line number or pointer as a single
;; precision line number.
;;
;; Out: ValueType = the constant's type, the accumulator = its value
;; Also: CONFC1 (GWBAS)
.proc LoadConstant
    mov al, [ConstantToken]
    cmp al, $0F                         ; SHORT_INTEGER and up: a number
    jae MoveConstant
    cmp al, LINE_POINTER
    jb MoveConstant
    mov bx, [ConstantLow]
    jne FloatLine                       ; LINE_NUMBER: the number itself
    inc bx                              ; LINE_POINTER: get the number from the line
    inc bx
    inc bx
    mov dl, [bx]
    inc bx
    mov dh, [bx]
    xchg bx, dx

    ;; Also: FLTLIN (GWBAS)
    FloatLine:
    jmp UnsignedToSingle                ; float the unsigned line number
.endproc

;; Moves a numeric constant from <ConstantLow> into the accumulator.
;; Also: NTLINE (GWBAS)
.proc MoveConstant
    mov al, [ConstantType]
    mov [ValueType], al
    cmp al, 8
    je MoveDouble
    mov bx, [ConstantLow]
    mov [AccumulatorLow], bx
    mov bx, [ConstantHigh]
    mov [AccumulatorHigh], bx
    ; Falls into <ConstantLoaded>.
.endproc

;; Returns, for <MoveConstant> and the routines after it.
.proc ConstantLoaded
    ret
.endproc

;; Moves a double precision constant from <ConstantLow> into the accumulator.
;; Also: CONFDB (GWBAS)
.proc MoveDouble
    mov bx, ConstantLow
    jmp LoadNumber
.endproc

;; Runs `DEFSTR`: makes names that start with the letters given strings.
;;
;; In: BX = the text, at the first letter
;; Also: DEFSTR (GWBAS)
.proc DefStrStatement
    mov dl, 3                           ; the type of a string
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <DefIntStatement>.
.endproc

;; Runs `DEFINT`: makes names that start with the letters given integers.
;;
;; In: BX = the text, at the first letter
;; Also: DEFINT (GWBAS)
.proc DefIntStatement
    mov dl, 2                           ; the type of an integer
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <DefSngStatement>.
.endproc

;; Runs `DEFSNG`: makes names that start with the letters given single precision.
;;
;; In: BX = the text, at the first letter
;; Also: DEFREA (GWBAS)
.proc DefSngStatement
    mov dl, 4                           ; the type of a single
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <DefDblStatement>.
.endproc

;; Runs `DEFDBL`: makes names that start with the letters given double precision.
;;
;; In: BX = the text, at the first letter
;; Also: DEFDBL (GWBAS)
.proc DefDblStatement
    mov dl, 8                           ; the type of a double
    ; Falls into <DefineRange>.
.endproc

;; Sets the default type of each letter or letter range in the list to the type in DL.
;;
;; In: DL = the type: 2 integer, 3 string, 4 single, 8 double, BX = the text, at the first letter
;; Out: BX = the text after the list
;; Errors: Syntax error
;; Also: DEFCON (GWBAS)
.proc DefineRange
    call IsTextLetter                   ; carry when not a letter
    mov cx, SyntaxError-ROM_BASE        ; a return from here reports an error
    push cx
    jb ConstantLoaded
    sub al, 'A'
    mov cl, al                          ; CL = the first letter, from 0 for A
    mov ch, al                          ; CH = the last one, the same for one letter
    call GetNextCharacter
    cmp al, TOKEN_MINUS                 ; makes a range
    jne StoreLetter
    call GetNextCharacter
    call IsTextLetter                   ; a letter must end the range
    jb ConstantLoaded
    sub al, 'A'
    mov ch, al                          ; CH = the last letter
    call GetNextCharacter
    ; Falls into <StoreLetter>.
.endproc

;; Stores the type in DL for the letters from CL to CH in <DefaultTypes>.
;;
;; In: CL = the first letter, from 0 for A, CH = the last one, DL = the type, BX = the text, the stack = the address of
;;     <SyntaxError>, where it returns if CH is below CL
;; Also: NOTRNG (GWBAS)
.proc StoreLetter
    mov al, ch
    sub al, cl
    jb ConstantLoaded
    inc al                              ; AL = how many letters to set
    pop si                              ; the text takes the place of SyntaxError's address
    xchg bx, si
    push si
    mov bx, DefaultTypes
    mov ch, 0                           ; CX = the first letter
    add bx, cx
    ; Falls into <FillLetters>.
.endproc

;; Stores DL in AL entries of <DefaultTypes>, then goes on with the next letter range after a comma.
;;
;; In: BX = the first entry, AL = how many, DL = the type, the stack = the text
;; Also: LPDCHG (GWBAS)
.proc FillLetters
    mov [bx], dl
    inc bx
    dec al
    jne FillLetters
    pop bx                              ; BX = the text
    mov al, [bx]
    cmp al, ','                         ; brings another range
    jne ConstantLoaded
    call GetNextCharacter
    jmps DefineRange
.endproc

;; Evaluates the expression after the character at BX as <EvaluateNonNegative> does. An array's subscripts are read
;; here.
;;
;; In: BX = the text, at the character before the expression
;; Out: DX, BX = as <EvaluateNonNegative> gives them
;; Errors: as <EvaluateNonNegative>
.proc SkipAndEvaluateNonNegative
    call GetNextCharacter
    ; Falls into <EvaluateNonNegative>.
.endproc

;; Evaluates the expression at BX as an integer from 0 to 32767.
;;
;; In: BX = the text, at the expression
;; Out: DX = the integer, BX = the text after it
;; Errors: Illegal function call if it is negative, Overflow past 32767, and the errors of <EvaluateExpression>
.proc EvaluateNonNegative
    call EvaluateInteger
    jns ConstantLoaded
    ; Falls into <IllegalFunctionCall>.
.endproc

;; Reports `Illegal function call` (5) through <ReportError>.
;; Also: FCERR (GWBAS)
.proc IllegalFunctionCall
    mov dl, 5
    jmp ReportError
.endproc

;; Reads a line number at BX as <ReadLineNumber> does, taking a period for the current line (<DotLine>).
;;
;; In: BX = the text, at the line number
;; Out: DX = the line number, BX = the text at the character after it, AL = that character, zero = set for the end of
;;     the statement
;; Also: LINSPC (GWBAS)
.proc ReadLineOrDot
    mov al, [bx]
    cmp al, '.'
    mov dx, [DotLine]
    jne ReadLineNumber
    jmp GetNextCharacter                ; skip the period
.endproc

;; Reads a line number into DX: a constant in a program line, or digits as typed.
;;
;; Digits are read up to 65529. One that would take the number further is left in the text, for the caller to give a
;; syntax error. After a constant, <ConstantToken> holds its token: <LINE_NUMBER>, or <LINE_POINTER>, for which DX is
;; the line's address less one. After digits, <ConstantToken> is zero. Without a digit DX is 0.
;;
;; In: BX = the text, at the line number
;; Out: DX = the line number, or the address less one for <LINE_POINTER>, BX = the text at the character after it, AL =
;;     that character, zero = set for the end of the statement, carry = set when it is a digit that was left
;; Keeps: CX
;; Also: LINGET (GWBAS)
.proc ReadLineNumber
    dec bx
    ; Falls into <SkipAndReadLineNumber>.
.endproc

;; Reads the line number after the character at BX, as <ReadLineNumber> does.
;;
;; In: BX = the text, at the character before the line number
;; Out: DX, BX, AL, carry, zero, ConstantToken = as <ReadLineNumber> gives them
;; Keeps: CX
;; Also: LINGT2 (GWBAS)
.proc SkipAndReadLineNumber
    call GetNextCharacter
    cmp al, LINE_NUMBER
    je TakeConstant
    cmp al, LINE_POINTER                ; zero set: a constant either way
    ; Falls into <TakeConstant>.
.endproc

;; Takes the line number or line pointer that <GetNextCharacter> has just read, and otherwise reads digits.
;;
;; In: zero = set for a constant in <ConstantLow>, clear for digits at BX
;; Out: DX, BX, AL, carry, zero, ConstantToken = as <ReadLineNumber> gives them
;; Keeps: CX
;; Also: LINGT3 (GWBAS)
.proc TakeConstant
    mov dx, [ConstantLow]
    jne ReadDigits
    jmp GetNextCharacter                ; fetch the character after it
    ReadDigits:
    xor al, al
    mov [ConstantToken], al             ; no constant, so GotoLine will not take it for one
    dec bx
    mov dx, 0                           ; the number so far
    ; Falls into <AddDigit>.
.endproc

;; Reads digits and adds them to the line number in DX.
;;
;; In: DX = the number so far, BX = the text before the next digit
;; Out: DX, BX, AL, carry, zero, ConstantToken = as <ReadLineNumber> gives them
;; Also: MORLIN (GWBAS)
.proc AddDigit
    call GetNextCharacter
    jb IsDigit
    ret                                 ; not a digit: done
    IsDigit:
    push bx
    lahf
    push ax                             ; keep the digit and its carry
    mov bx, $1998                       ; 6552: another digit could pass 65529
    cmp bx, dx
    jb FinishLineNumber
    mov bh, dh
    mov bl, dl
    add bx, dx                          ; BX = the number times 2
    add bx, bx                          ; times 4
    add bx, dx                          ; times 5
    add bx, bx                          ; times 10
    pop ax
    sahf
    sub al, '0'                         ; the digit's value
    mov dl, al
    mov dh, 0
    add bx, dx
    xchg bx, dx                         ; DX = the new number
    pop bx
    jmps AddDigit
.endproc

;; Ends the line number before a digit that would take it past 65529, with that digit in AL and carry set.
;; Also: POPHSR (GWBAS)
.proc FinishLineNumber
    pop ax
    sahf
    pop bx
    ; Falls into <LineNumberDone>.
.endproc

;; Returns, for <FinishLineNumber> and <GotoLine>.
.proc LineNumberDone
    ret
.endproc

;; Runs `RUN`: runs the program from its start, from a line number, or from a file.
;;
;; In: BX = the text, AL = its character, zero = set when nothing follows
;; Also: RUN (GWBAS)
.proc RunStatement
    jne HasOperand
    jmp ResetProgramState               ; run from the start
    HasOperand:
    cmp al, LINE_NUMBER
    je ClearAndGoto
    cmp al, LINE_POINTER
    je ClearAndGoto
    jmp RunFile                         ; a file name
.endproc

;; Clears the variables and the stack, then goes to the line number at BX.
;;
;; In: BX = the text, at the line number
;; Also: CONRUN (GWBAS)
.proc ClearAndGoto
    call ClearVariables                 ; resets the stack, and keeps BX
    mov cx, NextStatement-ROM_BASE
    jmps PushAndGoto
.endproc

;; Runs `GOSUB`: puts an entry on the stack for `RETURN`, then goes to the line.
;;
;; The entry, from its lowest address: a word with <TOKEN_GOSUB> in its high byte, the line number of the `GOSUB`, and
;; the text after its line number.
;;
;; In: BX = the text, at the line number
;; Also: GOSUB (GWBAS)
.proc GosubStatement
    mov cl, 3                           ; room for 6 bytes
    call CheckStackRoom
    call ReadLineNumber                 ; DX = the line number
    pop cx                              ; CX = the return to NextStatement
    push bx                             ; the text, where RETURN goes on
    push bx
    mov bx, [CurrentLine]               ; the line under it, and the text back in BX
    pop si
    xchg bx, si
    push si
    mov al, TOKEN_GOSUB
    lahf
    xchg al, ah
    push ax                             ; the token goes in the high byte
    xchg al, ah
    push cx                             ; the return to NextStatement again
    jmps GotoLine
.endproc

;; Goes to the line number in the text, with CX as the return address.
;;
;; In: CX = the return address, BX = the text, at the line number
;; Also: RUNC2 (GWBAS)
.proc PushAndGoto
    push cx
    ; Falls into <GotoStatement>.
.endproc

;; Runs `GOTO`.
;;
;; In: BX = the text, at the line number
;; Errors: Syntax error, Undefined line number
;; Also: GOTO (GWBAS)
.proc GotoStatement
    call ReadLineNumber                 ; DX = the line number
    ; Falls into <GotoLine>.
.endproc

;; Goes to the line DX, searching from the next line when it lies ahead, and makes the text's number a pointer.
;;
;; A line pointer is used at once. A line number is looked up, and the text then gets a pointer to the line in its place
;; (<StoreConstant>), so that the next `GOTO` there needs no search.
;;
;; In: DX = the line number, or the line's address less one for <LINE_POINTER>, ConstantToken = the constant's token,
;;     BX = the text after it
;; Out: BX = the zero byte before the line, for <NextStatement>
;; Errors: Syntax error when no constant was read, Undefined line number
;; Also: GOTO2 (GWBAS)
.proc GotoLine
    mov al, [ConstantToken]             ; what ReadLineNumber read
    cmp al, LINE_POINTER
    xchg bx, dx                         ; BX = the address less one
    je LineNumberDone
    cmp al, LINE_NUMBER
    je LookUp
    jmp SyntaxError
    LookUp:
    xchg bx, dx
    push bx
    mov bx, [ConstantText]              ; put it on the stack, and get the text back in BX
    pop si
    xchg bx, si
    push si
    call RemStatement                   ; BX = the end of this line, keeping DX
    inc bx                              ; BX = the next line
    push bx
    mov bx, [CurrentLine]
    cmp bx, dx
    pop bx
    jae SearchFromStart                 ; the line lies behind, or is this one
    call NextProgramLine                ; it lies ahead: search from the next line
    SearchFromStart:
    jb Searched
    call FindLine                       ; behind, or not found ahead
    Searched:
    jae UndefinedLine
    dec cx                              ; CX = the zero ending the line before
    mov al, LINE_POINTER
    mov [LinePointers], al              ; not zero: the program has line pointers
    pop bx                              ; BX = just after the constant
    call StoreConstant                  ; change the constant to a pointer
    mov bx, cx                          ; BX = the zero before the line
    ; Falls into <ScanDone>.
.endproc

;; Returns, for <GotoLine>, <ReturnStatement> and <ScanToTerminator>.
.proc ScanDone
    ret
.endproc

;; Reports `Undefined line number` (8) through <ReportError>.
;; Also: USERR (GWBAS)
.proc UndefinedLine
    mov dl, ERROR_UNDEFINED_LINE
    jmp ReportError
.endproc

;; Runs `RETURN`: drops the stack's entries down to the last `GOSUB`'s, and goes on after that `GOSUB`.
;;
;; With an operand it returns at once, and <CheckLineEnd> then gives a `Syntax error`.
;;
;; In: BX = the text, zero = set when nothing follows
;; Errors: RETURN without GOSUB
;; Also: RETURN (GWBAS)
.proc ReturnStatement
    int $98                             ; a hook for Disk and Advanced BASIC
    jne ScanDone
    mov dh, $FF                         ; a variable no FOR entry matches
    call FindForFrame                   ; pass over all the FOR and WHILE entries
    mov sp, bx                          ; drop them, with this one's token
    mov [StatementStack], bx
    cmp al, TOKEN_GOSUB
    mov dl, ERROR_RETURN_WITHOUT_GOSUB
    je IsGosub
    jmp ReportError                     ; no GOSUB is active
    IsGosub:
    pop bx                              ; BX = the line of the GOSUB
    mov [CurrentLine], bx
    mov bx, NextStatement-ROM_BASE
    pop si                              ; BX = the text after the GOSUB
    xchg bx, si
    push si
    .byte $B0                           ; MOV AL,NN: skips the next instruction
    pop bx                              ; nothing goes here
    ; Falls into <DataStatement>.
.endproc

;; Runs `DATA`, which does nothing: finds the end of the statement. `READ` finds the values itself.
;;
;; Colons in quotation marks do not end the statement. Each `IF` on the way adds one to DH, for <BranchOnCondition>,
;; which looks for the `ELSE` that belongs to its own `IF`.
;;
;; In: BX = the text
;; Out: BX = the text at the colon or the zero that ends the statement, AL = that character
;; Also: DATA (GWBAS)
.proc DataStatement
    mov cl, ':'
    jmps ScanToTerminator
.endproc

;; Runs `REM`, and `ELSE` when the part before it has run: finds the end of the line.
;;
;; In: BX = the text
;; Out: BX = the text at the zero that ends the line, AL = 0
;; Also: REM (GWBAS)
.proc RemStatement
    mov cl, 0
    ; Falls into <ScanToTerminator>.
.endproc

;; Finds the terminator in CL outside quotation marks, or the end of the line.
;;
;; In: CL = the terminator, BX = the text
;; Out: BX = the text at the terminator or the zero, AL = that character
;; Also: REMZER (GWBAS)
.proc ScanToTerminator
    mov ch, 0                           ; inside quotation marks only a zero ends it
    ; Falls into <SwapQuote>.
.endproc

;; Trades the terminators in CH and CL, at a quotation mark, and goes on with the scan.
;;
;; In: CL = the terminator from here on, CH = the one until now, BX = the text at the character to look at
;; Also: EXCHQT (GWBAS)
.proc SwapQuote
    mov al, cl
    mov cl, ch
    mov ch, al

    ;; Also: REMER (GWBAS)
    StepBack:
    dec bx                              ; undo GetNextCharacter's step

    ;; Also: REMER1 (GWBAS)
    NextRemarkByte:
    call GetNextCharacter
    or al, al
    je ScanDone
    cmp al, ch
    je ScanDone
    inc bx
    cmp al, '"'
    je SwapQuote
    inc al                              ; TOKEN_FUNCTION: skip the function's number too
    je NextRemarkByte
    sub al, TOKEN_IF+1
    jne StepBack
    cmp al, ch                          ; carry when CH is a colon: DATA's scan, outside quotation marks
    adc al, dh                          ; so DH counts the IFs
    mov dh, al
    jmps StepBack
.endproc

;; Assigns the accumulator to the variable whose address is on the stack, for `LINE INPUT #`, which stacks this address
;; and returns to it.
;;
;; In: BX = the text, the stack = the variable's type less 3, then its address
;; Also: LETCON (GWBAS)
.proc AssignFromStack
    pop ax
    add al, 3                           ; AL = the variable's type
    jmps AssignValue
.endproc

;; Runs `LET`: evaluates the expression after the equals sign and assigns it to the variable.
;;
;; In: BX = the text, at the variable's name
;; Out: BX = the text after the expression
;; Errors: Syntax error, Type mismatch, and the expression's errors
;; Also: LET (GWBAS)
.proc LetStatement
    call FindVariable                   ; DX = the variable's address
    call CheckCharacter                 ; an equals sign must follow
    .byte TOKEN_EQUAL
    mov [Work], dx
    push dx                             ; keep the variable's address
    mov al, [ValueType]                 ; and its type
    push ax
    call EvaluateExpression             ; the value to assign
    pop ax
    ; Falls into <AssignValue>.
.endproc

;; Assigns the accumulator to the variable whose address is on the stack, converting it to the type in AL.
;;
;; A string's text is copied into string space when it lies below the program, in a buffer, or belongs to another
;; variable. A literal in the program and a temporary string are used where they are.
;;
;; In: AL = the variable's type, BX = the text, the stack = the variable's address
;; Out: BX = the text
;; Errors: Type mismatch, Overflow, Out of string space
;; Also: LETCN2 (GWBAS)
.proc AssignValue
    pop si                              ; BX = the variable's address, and the text goes on the stack
    xchg bx, si
    push si
    ; Falls into <ConvertAndAssign>.
.endproc

;; Assigns the accumulator to the variable at BX, converting it to the type in AL. `INPUT` and `READ` come here.
;;
;; In: AL = the variable's type, BX = its address, the stack = the text
;; Out: BX = the text
;; Errors: Type mismatch, Overflow, Out of string space
;; Also: INPCOM (GWBAS)
.proc ConvertAndAssign
    mov ch, al
    mov al, [ValueType]                 ; the value's type
    cmp al, ch
    mov al, ch
    je AssignFromAccumulator            ; the same type
    call ConvertToType
    ; Falls into <AssignAccumulator>.
.endproc

;; Assigns the accumulator to the variable at BX, without conversion.
;;
;; In: BX = the variable's address, the stack = the text
;; Out: BX = the text
;; Also: LETCN4 (GWBAS)
.proc AssignAccumulator
    mov al, [ValueType]
    ; Falls into <AssignFromAccumulator>.
.endproc

;; Assigns the accumulator, whose type is in AL, to the variable at BX.
;;
;; In: AL = the type, as in <ValueType>, BX = the variable's address, the stack = the text
;; Out: BX = the text
;; Also: LETCN5 (GWBAS)
.proc AssignFromAccumulator
    mov dx, AccumulatorLow              ; where integers and singles are
    cmp al, 5
    jb AssignTyped
    mov dx, AccumulatorDoubleLow        ; where doubles are

    ;; Also: LETCN6 (GWBAS)
    AssignTyped:
    push bx                             ; keep the variable's address
    cmp al, 3                           ; a string?
    jne CopyBytes
    mov bx, [AccumulatorLow]            ; the string's descriptor
    push bx
    inc bx
    mov dx, [bx]                        ; DX = where its text is
    mov bx, [ProgramStart]
    cmp bx, dx
    jae CopyBufferString                ; below the program: in a buffer
    mov bx, [ArraysEnd]
    cmp bx, dx
    pop dx                              ; DX = the descriptor
    jae FinishString                    ; in the program: a literal
    mov bx, NewDescriptor
    cmp bx, dx
    jae FinishString                    ; a temporary's string: no variable has it
    .byte $B0                           ; MOV AL,NN: skips the next instruction
    ; Falls into <CopyBufferString>.
.endproc

;; Copies a string's text to string space, for text in a buffer or another variable's string.
;;
;; In: SP = at the stacked descriptor, the variable's address, the text
;; Also: INBUFC (GWBAS)
.proc CopyBufferString
    pop dx                              ; DX = the descriptor
    call FreeTemporary                  ; free it, if it is the last temporary
    xchg bx, dx
    call CopyString                     ; DX = the copy's descriptor
    ; Falls into <FinishString>.
.endproc

;; Frees the temporary descriptor and stores it in the variable.
;;
;; In: DX = the descriptor, the stack = the variable's address, the text
;; Also: DNTCPY (GWBAS)
.proc FinishString
    call FreeTemporary                  ; free it, if it is the last temporary, and keep its text
    pop si                              ; BX = the variable's address
    xchg bx, si
    push si
    ; Falls into <CopyBytes>.
.endproc

;; Copies the value or descriptor at DX into the variable at BX, and gets back the text pointer.
;;
;; In: DX = the value, BX = the variable's address, the stack = a word to drop, the text
;; Out: BX = the text
;; Also: COPNUM (GWBAS)
.proc CopyBytes
    call CopyNumber                     ; ValueType bytes from DX to BX
    pop dx                              ; drop the word that AssignFromAccumulator left
    pop bx                              ; BX = the text
    ; Falls into <AssignDone>.
.endproc

;; Returns, for <CopyBytes>, <SetTrap> and <OnNumber>.
.proc AssignDone
    ret
.endproc

;; Runs `ON`: `ON ERROR GOTO` here, and `ON n GOTO` and `ON n GOSUB` in <OnNumber>.
;;
;; In: AL = the character after `ON`, BX = the text at it
;; Errors: Syntax error, Undefined line number
;; Also: ONGOTO (GWBAS)
.proc OnStatement
    cmp al, TOKEN_ERROR
    jne OnNumber
    call GetNextCharacter
    call CheckCharacter                 ; GOTO must follow ON ERROR
    .byte TOKEN_GOTO
    call ReadLineNumber                 ; DX = the handler's line
    or dx, dx
    je SetTrap                          ; ON ERROR GOTO 0: no handler, and carry clear
    call PushAndFindLine                ; CX = the line, carry when it exists
    mov dh, ch                          ; DX = the line's address
    mov dl, cl
    pop bx                              ; BX = the text
    jb SetTrap
    jmp UndefinedLine
.endproc

;; Stores the ON ERROR GOTO line. `ON ERROR GOTO 0` in a running handler reports the error that the handler was given.
;;
;; In: DX = the line's address, or 0, carry = set when it is a line, BX = the text
;; Also: RESTRP (GWBAS)
.proc SetTrap
    mov [ErrorTrap], dx
    jb AssignDone
    mov al, [InErrorHandler]            ; does a handler run?
    or al, al
    mov al, dl
    je AssignDone
    mov al, [LastError]                 ; report its error, now without a handler
    mov dl, al
    jmp ReportKeepingLine
.endproc

;; Runs `ON n GOTO` and `ON n GOSUB`: goes to the nth line number. When there are fewer, or n is 0, the next statement
;; runs.
;;
;; In: BX = the text, at the expression
;; Errors: Syntax error, Illegal function call for n below 0 or above 255
;; Also: NTONGS (GWBAS)
.proc OnNumber
    call EvaluateByte                   ; DL = n
    mov al, [bx]
    mov ch, al                          ; CH = the GOTO or GOSUB token
    cmp al, TOKEN_GOSUB
    je CountLine
    call CheckCharacter                 ; otherwise it must be GOTO
    .byte TOKEN_GOTO
    dec bx                              ; back before the first line number

    ;; Also: ISGOSU (GWBAS)
    CountLine:
    mov cl, dl                          ; CL counts down to the line number

    ;; Also: LOOPON (GWBAS)
    NextOnLine:
    dec cl
    mov al, ch
    jne SkipNumber
    jmp DispatchStatement               ; the nth one: run the GOTO or GOSUB from here
    SkipNumber:
    call SkipAndReadLineNumber
    cmp al, ','
    jne AssignDone                      ; no more line numbers
    jmps NextOnLine
.endproc
