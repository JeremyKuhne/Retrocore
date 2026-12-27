; retrocore: style=strict

;; Clearing programs, variables and the stack, and the statements that control a program and its memory: `NEW`,
;; `RESTORE`, `STOP`, `END`, `CONT`, `TRON`, `TROFF`, `SWAP`, `ERASE` and `CLEAR`.

;; Runs `NEW`: deletes the program and its variables.
;;
;; Anything after `NEW` makes it return at once, so that <NextStatement> reports a syntax error.
;;
;; In: BX = the text after `NEW`, zero = set at the end of the statement
;; Also: SCRATH (GWBAS)
.proc NewStatement
    jne CheckStackRoom::Return
    ; Falls into <ClearProgram>.
.endproc

;; Deletes the program and its variables, turns off the trace and ends `AUTO`. It empties the stack too.
;;
;; Out: BX = <ProgramStart> less 1, AL = 0
;; Also: SCRTCH (GWBAS)
.proc ClearProgram
    mov bx, [ProgramStart]
    call TroffStatement                 ; AL = 0
    mov [ProtectedProgram], al
    mov [AutoNumbering], al
    mov [LinePointers], al
    mov [bx], al                        ; an empty program: a zero word where the first line would be
    inc bx
    mov [bx], al
    inc bx
    mov [VariablesStart], bx
    ; Falls into <ResetProgramState>.
.endproc

;; Clears the variables and the stack, ready to run the program from its start.
;;
;; Out: BX = <ProgramStart> less 1, the text pointer before the first line, AL = 0
;; Also: RUNC (GWBAS)
.proc ResetProgramState
    int $AE                             ; a hook for Disk and Advanced BASIC
    mov bx, [ProgramStart]
    dec bx                              ; just before the first line, as <NextStatement> expects
    ; Falls into <ClearVariables>.
.endproc

;; Clears the variables, arrays and strings, the error trap and the `DATA` pointer, closes the files and empties the
;; stack.
;;
;; A `CHAIN MERGE` (<Merging>) keeps the default types, `OPTION BASE` and the open files, and a `CHAIN` (<Chaining>)
;; keeps the strings. The random numbers start over from their first seed.
;;
;; In: BX = the text pointer to return
;; Out: BX = the same text pointer, AL = 0
;; Also: CLEARC (GWBAS)
.proc ClearVariables
    int $AF                             ; a hook for Disk and Advanced BASIC
    mov [Work], bx                      ; <SetStack> returns it
    mov al, [Merging]
    or al, al
    jne ResetSeed
    xor al, al
    mov [OptionBaseSet], al
    mov [OptionBase], al

    ; Variables of all 26 letters are single precision by default.
    mov ch, 26
    mov bx, DefaultTypes
    int $B0                             ; a hook for Disk and Advanced BASIC

    ;; Also: LOPDFT (GWBAS)
    NextLetter:
    mov byte [bx], 4                    ; 4 = single precision
    inc bx
    dec ch
    jne NextLetter

    ResetSeed:
    mov dx, $0007                       ; the first seed, just before the last random number
    mov bx, LastRandomNumber
    call CopyFourBytes
    xor al, al
    mov [InErrorHandler], al            ; no trap routine runs
    mov bl, al
    mov bh, al
    mov [ErrorTrap], bx                 ; no `ON ERROR GOTO` line
    mov [ContinueText], bx              ; nothing for `CONT`
    mov bx, [StringsTop]
    mov al, [Chaining]
    or al, al
    jne EmptyTables                     ; a CHAIN keeps the strings
    mov [StringsBottom], bx             ; no strings: the lowest one is at the top

    ;; Also: GODFRE (GWBAS)
    EmptyTables:
    xor al, al                          ; zero set: `RESTORE` without a line number
    call RestoreStatement
    mov bx, [VariablesStart]
    mov [ArraysStart], bx               ; no simple variables
    mov [ArraysEnd], bx                 ; no arrays
    mov al, [Merging]
    or al, al
    jne CheckLoading
    call CloseAllFiles

    CheckLoading:
    mov al, [KeepFilesOpen]             ; bit 0 is set while a program is loaded
    and al, 1
    jne ResetStack
    mov [KeepFilesOpen], al             ; not loading: clear the other load flags too
    ; Falls into <ResetStack>.
.endproc

;; Empties the stack, so that loops and subroutines are forgotten, and frees the temporary strings.
;;
;; It puts the return address on the new stack, so it does return, but whatever else the caller had stacked is gone.
;;
;; In: Work = the value to return in BX
;; Out: BX = <Work>, AL = 0
;; Also: STKINI (GWBAS), CLRDS1 (GWBAS)
.proc ResetStack
    pop cx                              ; the return address
    mov bx, [StackTop]
    dec bx                              ; below the zero word that <SetStack> pushes
    dec bx
    mov [StatementStack], bx            ; the stack an error goes back to
    inc bx
    inc bx
    ; Falls into <SetStack>.
.endproc

;; Sets the stack pointer to BX, frees the temporary strings and forgets the user functions being evaluated.
;;
;; It also sends output to the screen again and allows subscripts. The new stack starts with a zero word, where
;; <FindForFrame> stops.
;;
;; In: BX = the new stack pointer, CX = the address to return to, Work = the value to return in BX
;; Out: BX = <Work>, AL = 0, SP = at a zero word
;; Also: STKERR (GWBAS)
.proc SetStack
    int $B1                             ; a hook for Disk and Advanced BASIC
    mov sp, bx
    mov bx, StringTemporaries
    mov [NextTemporary], bx             ; no temporary strings
    call ClearOverflowState             ; an overflow prints its message again
    call FinishPrint                    ; no file in use: output goes to the screen
    xor al, al
    mov bh, al
    mov bl, al
    mov [ParameterLength], bx           ; no function's parameters in use
    mov [FunctionsActive], al               ; no user function active
    mov [NewParameterLength], bx        ; no parameters being collected
    mov [ActiveFunctions], bx
    mov [PreviousParameters], bx        ; no parameters on the stack
    mov [SubscriptMode], al             ; allow subscripts
    push bx                             ; the zero word at the bottom of the stack
    push cx                             ; the return address
    LoadWork:
    mov bx, [Work]
    ret
.endproc

;; Compares BX with DX, unsigned.
;;
;; Out: zero = set if BX = DX, carry = set if BX < DX
;; Keeps: AX, BX, CX, DX
;; Also: DCOMPR (GWBAS)
.proc ComparePointers
    cmp bx, dx
    ret
.endproc

;; Checks that the text at BX is the character in the byte after the call, and fetches the next one.
;;
;; It returns past that byte.
;;
;; In: BX = the text, the byte after the call = the character expected
;; Out: BX = the next character's address, AL = that character, with the flags of <GetNextCharacter>
;; Errors: Syntax error if the character is not there
;; Also: SYNCHR (GWBAS)
.proc CheckCharacter
    pop si                              ; SI = the byte after the call
    mov di, bx
    cld
    cs
    cmpsb                               ; compare it with the text, and step past both
    push si                             ; return after the byte
    mov bx, di
    jne Mismatch
    mov al, [bx]
    cmp al, ':'
    jb BelowColon
    ret                                 ; a colon or above: carry clear, and zero set for a colon

    ;; Also: SYNCON (GWBAS)
    BelowColon:
    jmp ReadBelowColon                  ; <GetNextCharacter>'s treatment of spaces, digits and constants

    ;; Also: SYNERR (GWBAS)
    Mismatch:
    jmp SyntaxError
.endproc

;; Runs `RESTORE`: `READ` starts over from the program's first `DATA`, or from the line given.
;;
;; In: BX = the text after `RESTORE`, zero = set if no line number follows
;; Out: BX = the text after the statement
;; Errors: Undefined line number
;; Also: RESTORE (GWBAS)
.proc RestoreStatement
    xchg bx, dx                         ; DX = the text pointer
    mov bx, [ProgramStart]
    je SetDataLine
    xchg bx, dx
    call ReadLineNumber                 ; DX = the line number
    push bx
    call FindLine                       ; CX = the line, carry set if it exists
    mov bx, cx
    pop dx                              ; DX = the text pointer
    jb SetDataLine
    jmp UndefinedLine
.endproc

;; Makes `READ` start at the line at BX: points <DataPointer> just before it.
;;
;; In: BX = the line, DX = the text pointer
;; Out: BX = the text pointer
;; Also: BGNRST (GWBAS)
.proc SetDataLine
    dec bx
    ; Falls into <SetDataPointer>.
.endproc

;; Sets <DataPointer>, where `READ` goes on. A `READ` ends here too.
;;
;; In: BX = the place in the text, DX = the text pointer
;; Out: BX = the text pointer
;; Also: RESFIN (GWBAS)
.proc SetDataPointer
    mov [DataPointer], bx
    xchg bx, dx

    Return:
    ret
.endproc

;; Runs `STOP`: stops the program with the Break message. <CheckForBreak> comes here too.
;;
;; In: BX = the text after `STOP`, zero = set at the end of the statement
;; Also: STOP (GWBAS)
.proc StopStatement
    jne SetDataPointer::Return          ; something follows: <NextStatement> reports a syntax error
    inc al                              ; zero clear: print the Break message
    jmps StopProgram
.endproc

;; Runs `END`: closes the files and stops the program without a message.
;;
;; Since C1.10 it also ends the error trap, so that `END` in a trap routine leaves no trap running.
;;
;; In: BX = the text after `END`, zero = set at the end of the statement
;; Also: ENDST (GWBAS)
.proc EndStatement
    jne SetDataPointer::Return          ; something follows: <NextStatement> reports a syntax error
    pushf
    jne StopQuietly                     ; never taken, since zero is set here
.if VERSION >= 2
    call CloseFilesForEnd
.else
    call CloseAllFiles
.endif

    StopQuietly:
    popf                                ; zero set: no message
    ; Falls into <StopProgram>.
.endproc

;; Stops the program, keeping the text pointer for `CONT`.
;;
;; In: BX = the text pointer, zero = clear to print the Break message
;; Also: CONSTP (GWBAS)
.proc StopProgram
    mov [StatementText], bx             ; where `CONT` goes on
    mov bx, StringTemporaries
    mov [NextTemporary], bx             ; free the temporary strings
    .byte $BB                           ; MOV BX,NN: skips the next instruction
    ; Falls into <StopWithBreak>.
.endproc

;; Stops the program with the Break message. `CONT` starts the statement over, since its text pointer is unchanged.
;;
;; Ctrl+Break comes here from `INPUT`, `LINE INPUT` and the prompt of `RANDOMIZE`.
;;
;; In: SP = at the statement's return address to <NextStatement>
;; Also: STPEND (GWBAS)
.proc StopWithBreak
    or al, $FF                          ; zero clear: print the Break message
    pop cx                              ; drop the return address to <NextStatement>
    ; Falls into <FinishStop>.
.endproc

;; Goes back to the command loop, after noting where `CONT` goes on unless BASIC is in direct mode.
;;
;; In: CurrentLine = the line, StatementText = the text pointer, zero = clear to print Break and the line
;; Also: ENDCON (GWBAS)
.proc FinishStop
    mov bx, [CurrentLine]
    push bx                             ; the line for the message
    pushf
    mov al, bl
    and al, bh
    inc al                              ; zero for line $FFFF, direct mode
    je ShowMessage
    mov [ContinueLine], bx
    mov bx, [StatementText]
    mov [ContinueText], bx

    ShowMessage:
    call StartNewLine
    popf
    mov bx, BreakText-ROM_BASE          ; "Break"
    je Quiet
    jmp PrintErrorOrBreak               ; print it with the line's number, then Ok

    Quiet:
    jmp ShowReady                       ; drops the stacked line and prints Ok
.endproc

;; The instruction `mov al, $0F`, which would make <EchoControlCharacter> print ^O. Nothing in this ROM comes here.
;; Also: CTROPT (GWBAS)
EchoControlO:
    .byte $B0, $0F

;; Prints a control character as ^ and its letter, then a new line.
;;
;; In: AL = the control character
;; Out: AL = 0, zero = set
;; Also: CTRLPT (GWBAS)
.proc EchoControlCharacter
    push ax
    mov al, '^'
    call PrintCharacter
    pop ax
    add al, $40                         ; 3 becomes 'C'
    call PrintCharacter
    jmp PrintNewLine
.endproc

;; Runs `CONT`: goes on after `STOP`, `END`, Ctrl+Break or an error.
;;
;; Out: BX = where the program goes on, CurrentLine = its line
;; Errors: Can't continue
;; Also: CONT (GWBAS)
.proc ContStatement
    mov bx, [ContinueText]
    or bx, bx                           ; 0 when there is nothing to go on with
    mov dx, ERROR_CANT_CONTINUE
    jne Continue
    jmp ReportError

    Continue:
    mov dx, [ContinueLine]
    mov [CurrentLine], dx
    ret
.endproc

;; Runs `TRON`: turns on the trace of line numbers.
;;
;; Out: AL = $32, the nonzero value that <TraceMode> gets
;; Also: TON (GWBAS)
.proc TronStatement
    .byte $B8                           ; MOV AX,NN: skips the next instruction, and its $32 becomes AL
    ; Falls into <TroffStatement>.
.endproc

;; Runs `TROFF`: turns off the trace of line numbers.
;;
;; Out: AL = 0, or $32 when <TronStatement> comes in here
;; Keeps: BX, CX, DX
;; Also: TOFF (GWBAS)
.proc TroffStatement
    xor al, al
    mov [TraceMode], al
    ret
.endproc

;; Runs `SWAP`: exchanges the values of two variables of the same type.
;;
;; In: BX = the text after `SWAP`
;; Out: BX = the text after the second variable
;; Errors: Type mismatch if the types differ, Illegal function call if the second one is a new simple variable, since
;;     making it moves the arrays
;; Also: SWAP (GWBAS)
.proc SwapStatement
    call FindVariable                   ; DX = the first variable's value
    push dx
    push bx
    mov bx, SwapValue
    call CopyNumber                     ; keep the first value
    mov bx, [ArraysStart]               ; to notice when the arrays move
    pop si
    xchg bx, si
    push si                             ; stack it, with BX = the text
    call TestValueType
    push ax                             ; the first variable's type
    call CheckCharacter
    .byte ','
    call FindVariable                   ; DX = the second variable's value
    pop ax
    mov ch, al
    call TestValueType
    cmp al, ch
    je SameType
    jmp TypeMismatchError

    SameType:
    pop si
    xchg bx, si
    push si                             ; stack the text, with BX = where the arrays started
    xchg bx, dx
    push bx                             ; the second value's address
    mov bx, [ArraysStart]
    cmp bx, dx
    jne ToIllegalFunctionCall           ; they moved
    pop dx                              ; DX = the second value
    pop bx                              ; BX = the text
    pop si
    xchg bx, si
    push si                             ; stack the text, with BX = the first value
    push dx
    call CopyNumber                     ; the first variable = the second value
    pop bx
    mov dx, SwapValue
    call CopyNumber                     ; the second variable = the first value
    pop bx

    Return:
    ret
.endproc

;; Gives an `Illegal function call` error.
;; Also: GFCERR (GWBAS)
.proc ToIllegalFunctionCall
    jmp IllegalFunctionCall
.endproc

;; Runs `ERASE`: deletes the arrays named, moving the arrays after each one down.
;;
;; In: BX = the text after `ERASE`
;; Out: BX = the text after the last array
;; Errors: Illegal function call if an array does not exist
;; Also: ERASE (GWBAS)
.proc EraseStatement
    mov al, 1
    mov [SubscriptMode], al             ; have <FindVariable> look for an array as a whole
    call FindVariable                   ; CX = the address of the array's dimension count, DX = the bytes from there
    jne ToIllegalFunctionCall           ; no such array
    push bx
    mov [SubscriptMode], al             ; AL = 0: subscripts again
    mov bh, ch
    mov bl, cl                          ; BX = the dimension count's address
    dec cx                              ; back over the array's size to the end of its name
    dec cx
    dec cx

    ; The name's characters after the second have bit 7 set, and the count before them has not.
    ;; Also: LPBKNM (GWBAS)
    BackOverName:
    mov si, cx
    lodsb
    dec cx
    or al, al
    js BackOverName
    dec cx                              ; over the first two characters, to the type: the array's first byte
    dec cx
    add bx, dx                          ; BX = the end of the array
    xchg bx, dx
    mov bx, [ArraysEnd]

    ; Move the bytes from DX to <ArraysEnd> down to CX. The flags of the comparison stay until the jump.
    ;; Also: ERSLOP (GWBAS)
    MoveDown:
    cmp bx, dx                          ; is this the last byte?
    mov si, dx
    lodsb
    mov di, cx
    stosb
    lahf
    inc dx
    sahf
    lahf
    inc cx
    sahf
    jne MoveDown
    dec cx
    mov bx, cx
    mov [ArraysEnd], bx                 ; the arrays end lower now
    pop bx
    mov al, [bx]
    cmp al, ','                         ; another array?
    jne SwapStatement::Return
    call GetNextCharacter
    jmps EraseStatement
.endproc

;; Pops AX and the flags, pushed as AL in the high byte and the flags in the low one, then BX, and returns.
;; Also: POPAHT (GWBAS)
.proc PopFlagsAndPointer
    pop ax
    xchg al, ah
    sahf
    pop bx

    Return:
    ret
.endproc

;; Tests whether the character at BX is a capital letter.
;;
;; In: BX = the character's address
;; Out: AL = the character, carry = clear for a letter
;; Keeps: BX, CX, DX
;; Also: ISLET (GWBAS)
.proc IsTextLetter
    mov al, [bx]
    ; Falls into <IsLetter>.
.endproc

;; Tests whether AL is a capital letter.
;;
;; In: AL = the character
;; Out: carry = clear for a letter
;; Keeps: AL, BX, CX, DX
;; Also: ISLET2 (GWBAS)
.proc IsLetter
    cmp al, 'A'
    jb PopFlagsAndPointer::Return       ; below A: carry set
    cmp al, 'Z'+1
    cmc                                 ; carry set above Z
    ret
.endproc

;; Goes on to <ClearVariables>, for `CLEAR`.
;; Also: GCLERC (GWBAS)
.proc ToClearVariables
    jmp ClearVariables
.endproc

;; Runs `CLEAR [n][,[m][,s]]`: clears the variables, and sets the highest address BASIC may use (m) and the size of
;; the stack (s).
;;
;; The first argument, once the size of string space, is evaluated and ignored.
;;
;; In: BX = the text after `CLEAR`, AL = the character there, zero = set at the end of the statement
;; Out: BX = the text after the statement
;; Errors: Out of memory if the stack, the program and 20 bytes don't fit, Illegal function call for an m or s of zero
;; Also: CLEAR (GWBAS)
.proc ClearStatement
    je ToClearVariables
    cmp al, ','
    je ReadTop
    call EvaluateNonNegative            ; the first argument
    dec bx
    call GetNextCharacter
    je ToClearVariables

    ;; Also: CSKPCM (GWBAS)
    ReadTop:
    call CheckCharacter
    .byte ','
    je ToClearVariables
    mov dx, [StackTop]                  ; when it is left out, the top stays
    cmp al, ','
    je ReadStackSize
    call ReadMemorySize                 ; DX = the new top

    ;; Also: CLEARS (GWBAS)
    ReadStackSize:
    dec bx
    call GetNextCharacter
    push dx                             ; the new top
    je UsePresentStackSize
    call CheckCharacter
    .byte ','
    je UsePresentStackSize
    call ReadMemorySize                 ; DX = the stack's size
    dec bx
    call GetNextCharacter
    je SetMemoryLimits
    jmp SyntaxError                     ; nothing may follow
.endproc

;; Checks the new top of memory and stack size for `CLEAR`, sets them and clears the variables.
;;
;; In: DX = the stack's size, BX = the text pointer, SP = at the new top of memory
;; Out: BX = the text pointer, AL = 0
;; Also: CLEART (GWBAS)
.proc SetMemoryLimits
    pop si
    xchg bx, si
    push si                             ; stack the text pointer, with BX = the new top
    push bx
    mov bx, $EE                         ; the stack must be larger than 238 bytes
    cmp bx, dx
    jae ToOutOfMemory
    pop bx
    call SubtractPointers               ; DX = the top less the size: the stack's lowest address
    jb ToOutOfMemory
    push bx
    mov bx, [VariablesStart]
    mov cx, 20                          ; bytes to spare after the program
    add bx, cx
    cmp bx, dx
    jae ToOutOfMemory
    xchg bx, dx
    mov [StringsTop], bx                ; strings go below the stack
    pop bx
    mov [StackTop], bx
    pop bx                              ; the text pointer
    jmps ToClearVariables
.endproc

;; Evaluates an address or size for `CLEAR`, which may not be zero.
;;
;; In: BX = the text
;; Out: DX = the number, BX = the text after it
;; Errors: Illegal function call for zero
;; Also: GETMPM (GWBAS)
.proc ReadMemorySize
    call EvaluateAddress
    or dx, dx
    jne NotZero
    jmp IllegalFunctionCall

    NotZero:
    ret
.endproc

;; Gives an `Out of memory` error.
;; Also: GOMERR (GWBAS)
.proc ToOutOfMemory
    jmp OutOfMemoryError
.endproc

;; Keeps the stack's present size, for a `CLEAR` that does not give one.
;;
;; In: BX = the text pointer, SP = at the new top of memory
;; Also: CDFSTK (GWBAS)
.proc UsePresentStackSize
    mov dx, [StackTop]
    sub dx, [StringsTop]
    jmps SetMemoryLimits
.endproc

;; Subtracts DX from BX, leaving the result in DX.
;;
;; In: BX, DX = the numbers
;; Out: DX = AX = BX less DX, carry = set if DX was greater
;; Keeps: BX, CX
;; Also: SUBDE (GWBAS)
.proc SubtractPointers
    mov ax, bx
    sub ax, dx
    mov dx, ax
    ret
.endproc

;; Tests whether a file is in use, for output or for input, instead of the screen and the keyboard.
;;
;; Out: zero = clear if a file is in use (<ActiveFile> is not zero)
;; Also: ISFLIO (GWBAS)
.proc IsFileActive
    int $B2                             ; a hook for Disk and Advanced BASIC
    push bx
    mov bx, [ActiveFile]
    or bx, bx
    pop bx
    ret
.endproc
