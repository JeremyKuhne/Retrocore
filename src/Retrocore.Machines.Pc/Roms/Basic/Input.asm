; retrocore: style=strict

;; The statements `LINE INPUT`, `INPUT` and `READ`, which assign values to a list of variables.
;;
;; `INPUT` goes over the reply twice. The first pass (<NextVariable>) only checks it, so that a wrong reply can ask
;; again before any variable changes. The second one is the code of `READ` (<AssignInput>): it takes the values one
;; after another, each after a comma, with <InputComma> in front of the first. <NextData> finds the next `DATA`
;; statement for `READ`.

;; Opens file 0 as an output file on the printer and selects it in <ActiveFile>, for `LPRINT` and `LLIST`.
;;
;; In: BX = the text
;; Out: BX = the text
;; Errors: File already open, when file 0 is in use
.proc OpenFileToPrinter
    ; The device's open routine takes the flags and the text pointer off the stack.
    push bx
    xor al, al                          ; file 0
    lahf
    xchg al, ah
    push ax
    xchg al, ah
    call FindFile                       ; BX = its control block, zero = set when it is closed
    je OpenIt
    jmp FileAlreadyOpenError
    OpenIt:
    push bx
    mov cx, FILE_DEVICE
    mov dl, 2                           ; an output file
    mov dh, $FD                         ; the number of the device LPT1:
    add bx, cx
    mov [bx], dh
    mov al, DEVICE_OPEN
    pop bx
    jmp CallDevice
.endproc

;; Tests whether the file in use is on a device, and not a file on a disk.
;;
;; In: ActiveFile = the file's control block, not zero
;; Out: AL = the number of the device, $FC to $FF, sign = set for a device
;; Keeps: BX, CX, DX
.proc TestActiveDevice
    call GetActiveDevice
    or al, al
    ret
.endproc

;; Runs `LINE INPUT`, which reads a whole line into a string variable, or goes to the `LINE` statement of the graphics.
;;
;; In: BX = the text after `LINE`, AL = its first character
;; Out: BX = the text after the statement
;; Errors: Syntax error, Type mismatch unless the variable is a string
.proc LineStatement
    cmp al, TOKEN_INPUT
    je LineInput
    jmp DrawLineStatement
    LineInput:
    call CheckCharacter
    .byte TOKEN_INPUT
    cmp al, '#'                         ; `LINE INPUT #` reads a file
    jne FromKeyboard
    jmp LineInputFromFile
    FromKeyboard:
    call CheckSemicolon                 ; skip a semicolon before the prompt
    call PrintPrompt
    call FindVariable                   ; DX = the variable
    call CheckString
    push dx
    push bx
    call ReadInputLine                  ; read the line, carry = set for Ctrl+Break
    pop dx
    pop cx
    jae AssignLine
    jmp StopWithBreak
    ;; Also: RELINE (GWBAS)
    AssignLine:
    push cx
    push dx

    ; Make the whole line a string: only the zero at its end stops it.
    mov ch, 0
    call ScanToDelimiter
    pop bx
    mov al, 3                           ; the variable's type, a string
    jmp AssignValue
.endproc

;; What `INPUT` prints before it asks again, because the reply does not fit its variables.
RedoMessage:
    .byte "?Redo from start"
    .byte $0D, $00

;; Skips a string in quotes in a subscript, for the first pass of `INPUT`, and goes on at <NextSubscriptCharacter>.
;;
;; In: BX = the text at the opening quote, CH = the number of open parentheses
;; Errors: Syntax error if the line ends in the string
;; Also: SCNSTR (GWBAS)
.proc SkipQuotedSubscript
    inc bx
    mov al, [bx]
    or al, al
    jne CheckQuote
    jmp SyntaxError
    CheckQuote:
    cmp al, '"'
    jne SkipQuotedSubscript
    jmp NextSubscriptCharacter
.endproc

;; Asks for the whole reply of `INPUT` again, from the middle of the first pass.
;;
;; In: SP = at the place in the variable list, then the second pass's data pointer and the start of the variable list
;; Also: INPBAK (GWBAS)
.proc DropPointersAndRedo
    pop bx                              ; the place in the variable list
    pop bx                              ; the second pass's data pointer
    jmps AskAgain
.endproc

;; Handles a value that something other than a comma or the end of the data follows.
;;
;; In: SP = at the place in the variable list
.proc RejectValue
    int $9C                             ; a hook for Disk and Advanced BASIC
    ; Falls into <BadValue>.
.endproc

;; Gives a syntax error in the `DATA` line for `READ`, or asks for the reply of `INPUT` again.
;;
;; In: ReadingData = not zero for `READ`, a pointer into the variable list on the stack
;; Errors: Syntax error, for `READ`
;; Also: TRMNOK (GWBAS)
.proc BadValue
    mov al, [ReadingData]
    or al, al
    je AskAgain
    jmp DataSyntaxError
.endproc

;; Prints "?Redo from start" and runs the `INPUT` statement again.
;;
;; In: SP = at a pointer into the variable list
;; Out: BX = the text before the `INPUT` statement, for <NextStatement>
;; Also: RDOIN2 (GWBAS)
.proc AskAgain
    pop cx                              ; drop the variable list
    mov bx, RedoMessage-ROM_BASE
    call PrintText
    mov bx, [StatementText]             ; where this statement starts
    ; Falls into <InputReturn>.
.endproc

;; Returns to <NextStatement>, or to the caller of <PrintPrompt> when there is no prompt.
.proc InputReturn
    ret
.endproc

;; Runs `INPUT #`: reads the values from a file. Each value is read when its turn comes, so there is no first pass.
;;
;; In: BX = the text at the #
;; Also: FILSTI (GWBAS)
.proc InputFromFile
    call SelectFileOperand              ; select the file
    push bx                             ; the variable list
    mov bx, InputComma                  ; the data starts with this comma
    jmp StartAssigning
.endproc

;; Runs `INPUT`: prints the prompt, reads a line, checks it against the variables, and assigns its values.
;;
;; In: BX = the text after `INPUT`, AL = its first character
;; Out: BX = the text after the statement
;; Also: INPUT (GWBAS)
.proc InputStatement
    cmp al, '#'                         ; `INPUT #` reads a file
    je InputFromFile
    call CheckSemicolon                 ; skip a semicolon before the prompt

    ; <PrintPrompt> returns to the code that reads the reply.
    mov cx, ReadAndCheck-ROM_BASE
    push cx
    ; Falls into <PrintPrompt>.
.endproc

;; Prints the prompt in quotes at BX, if there is one, and steps past the semicolon or comma after it.
;;
;; In: BX = the text, AL = the character there
;; Out: BX = the text after the prompt, QuestionPrompt = 0 when a comma followed it, else $FF
;; Errors: Syntax error if neither a comma nor a semicolon follows the prompt
;; Also: QTINP (GWBAS)
.proc PrintPrompt
    cmp al, '"'                         ; is there a prompt?
    mov al, 0                           ; has no effect: the next instruction loads AL again
    mov al, $FF                         ; print "? " after the prompt
    mov [QuestionPrompt], al
    jne InputReturn
    call ScanQuotedString               ; make it a string, BX = the text after it
    mov al, [bx]
    cmp al, ','                         ; a comma: no "? "
    jne RequireSemicolon
    xor al, al
    mov [QuestionPrompt], al
    call GetNextCharacter               ; skip the comma
    jmps PrintThePrompt
.endproc

;; Checks for the semicolon after a prompt, then prints the prompt.
;;
;; In: BX = the text after the prompt, AccumulatorLow = the prompt's descriptor
;; Out: BX = the text after the semicolon
;; Errors: Syntax error without the semicolon
;; Also: NTICMA (GWBAS)
.proc RequireSemicolon
    call CheckCharacter
    .byte ';'
    ; Falls into <PrintThePrompt>.
.endproc

;; Prints the prompt in the accumulator.
;;
;; In: AccumulatorLow = the prompt's descriptor
;; Keeps: BX
;; Also: INPCMA (GWBAS)
.proc PrintThePrompt
    push bx
    call PrintStringValue
    pop bx
    ret
.endproc

;; Prints "? " unless the prompt ended in a comma, then reads the reply and checks it.
;;
;; In: BX = the variable list
;; Also: NOTQTI (GWBAS)
.proc ReadAndCheck
    push bx                             ; keep the variable list
    mov al, [QuestionPrompt]
    or al, al
    je ReadWithoutQuestion
    mov al, '?'
    call PrintCharacter
    mov al, ' '
    call PrintCharacter
    ; Falls into <ReadWithoutQuestion>.
.endproc

;; Reads the reply of `INPUT`, and starts the first pass over the variables.
;;
;; In: SP = at the variable list
;; Also: SUPPRS (GWBAS)
.proc ReadWithoutQuestion
    call ReadInputLine                  ; BX = the byte before the reply, carry = set for Ctrl+Break
    pop cx
    jae StartChecking
    jmp StopWithBreak
    StartChecking:
    push cx
    xor al, al
    mov [ReadingData], al               ; zero: not `READ`

    ; Put a comma in front of the reply, so that each value has one before it.
    mov byte [bx], ','
    xchg bx, dx                         ; DX = the data pointer
    pop bx
    push bx                             ; the variable list, for the second pass
    push dx                             ; the data pointer, for the second pass
    push dx                             ; and for this one
    dec bx
    ; Falls into <NextVariable>.
.endproc

;; Skips the next variable of the list of `INPUT`, and then its subscript, if it has one.
;;
;; This is the first pass. It evaluates no subscripts, because they may use variables that this same `INPUT` assigns.
;;
;; In: BX = the text just before the variable, on the stack this pass's data pointer, the second pass's, and the start
;;     of the variable list
;; Errors: Syntax error for a bad name
;; Also: VARLOP (GWBAS)
.proc NextVariable
    mov al, $80                         ; stop at the parenthesis of a subscript
    mov [SubscriptMode], al
    call GetNextCharacter
    call FindExistingVariable           ; ValueType = the variable's type
    mov al, [bx]
    dec bx                              ; the next step reads the character again
    cmp al, '('
    jne AfterVariable
    ; Falls into <SkipSubscript>.
.endproc

;; Skips the subscript of a variable, for the first pass of `INPUT`, and goes on at <AfterVariable>.
;;
;; In: BX = the text just before the opening parenthesis
;; Also: SCNBKT (GWBAS)
.proc SkipSubscript
    inc bx
    mov ch, 0                           ; CH counts the open parentheses
    ; Falls into <CountLevel>.
.endproc

;; Counts an opening parenthesis in a subscript.
;;
;; In: CH = the number of open parentheses, BX = the text at this one
;; Also: SCNOPN (GWBAS)
.proc CountLevel
    inc ch
    ; Falls into <NextSubscriptCharacter>.
.endproc

;; Looks at the next character of a subscript, for the first pass of `INPUT`.
;;
;; In: CH = the number of open parentheses, BX = the text just before the character
;; Errors: Syntax error if the statement ends in the subscript
;; Also: SCNCON (GWBAS)
.proc NextSubscriptCharacter
    call GetNextCharacter
    jne CheckQuote
    jmp SyntaxError
    CheckQuote:
    cmp al, '"'                         ; parentheses in a string do not count
    jne CheckParenthesis
    jmp SkipQuotedSubscript
    CheckParenthesis:
    cmp al, '('
    je CountLevel
    cmp al, ')'
    jne NextSubscriptCharacter
    ; Falls into <CloseSubscript>.
.endproc

;; Counts a closing parenthesis in a subscript. After the last one, the variable is complete.
;;
;; In: CH = the number of open parentheses, BX = the text at this one
;; Also: LEFPRN (GWBAS)
.proc CloseSubscript
    dec ch
    jne NextSubscriptCharacter
    ; Falls into <AfterVariable>.
.endproc

;; Checks that a comma or the end of the statement follows a variable of `INPUT`, then checks its value.
;;
;; In: BX = the text just before that character, ValueType = the variable's type
;; Errors: Syntax error if anything else follows
;; Also: ENDSCN (GWBAS)
.proc AfterVariable
    call GetNextCharacter
    je ScanOneValue
    cmp al, ','
    je ScanOneValue
    jmp SyntaxError
.endproc

;; Checks the value in the reply for one variable, and goes on with the next one.
;;
;; It asks again when the reply has too few or too many values, a number that is too big, or a value that does not end
;; at a comma. When all is well, it goes to the second pass at <StartAssigning>.
;;
;; In: BX = the text after the variable, ValueType = the variable's type, on the stack this pass's data pointer, the
;;     second pass's, and the start of the variable list
;; Also: OKVLST (GWBAS)
.proc ScanOneValue
    pop si                              ; BX = the data, with the variable list on the stack
    xchg bx, si
    push si
    mov al, [bx]
    cmp al, ','                         ; is there another value?
    je HaveValue
    jmp DropPointersAndRedo
    HaveValue:
    mov al, 1                           ; 1 is the value for no overflow
    mov [OverflowSaved], al
    call ScanValue                      ; scan it, assigning nothing
    mov al, [OverflowSaved]             ; did a number overflow?
    dec al
    je ValueFits
    jmp DropPointersAndRedo
    ValueFits:
    push bx

    ; Free a string value: this pass does not keep it.
    call TestValueType
    jne CheckEndOfValue
    call FreeAccumulatorString
    CheckEndOfValue:
    pop bx

    ; Skip spaces after the value.
    dec bx
    call GetNextCharacter
    pop si                              ; BX = the variable list, with the data on the stack
    xchg bx, si
    push si
    mov al, [bx]
    cmp al, ','
    je NextVariable

    ; The list ends here, and the reply must too.
    pop bx                              ; BX = the data after the last value
    dec bx
    call GetNextCharacter
    or al, al
    pop bx                              ; BX = the data for the second pass, with zero kept
    je StartAssigning
    jmp AskAgain
.endproc

;; Starts the second pass of `INPUT`, or the only one of `INPUT #`.
;;
;; In: BX = the byte before the data, the variable list on the stack
;; Also: INPCN3 (GWBAS)
.proc StartAssigning
    mov byte [bx], ','
    jmps AssignInput
.endproc

;; Runs `READ`: assigns the next items of the `DATA` statements to its variables.
;;
;; In: BX = the text after `READ`
;; Out: BX = the text after the statement
;; Errors: Out of DATA, Syntax error, Type mismatch, Overflow
;; Also: READ (GWBAS)
.proc ReadStatement
    push bx                             ; the variable list
    mov bx, [DataPointer]               ; where the last `READ` stopped
    .byte $0D                           ; OR AX,NN: skips the next instruction
    ; Falls into <AssignInput>.
.endproc

;; Starts to assign the data at BX to the variables on the stack: this is the code of `INPUT` and `READ`.
;;
;; In: BX = the data, the variable list on the stack, AL = not zero for `READ`, which skips the first instruction
;; Also: INPCON (GWBAS)
.proc AssignInput
    xor al, al                          ; zero for `INPUT`
    mov [ReadingData], al
    pop si                              ; BX = the variable list, with the data on the stack
    xchg bx, si
    push si
    jmps AssignNext
.endproc

;; Checks for the comma between two variables, then assigns the next one.
;;
;; In: BX = the text after a variable, the data pointer on the stack
;; Errors: Syntax error without the comma
;; Also: LOPDT2 (GWBAS)
.proc RequireComma
    call CheckCharacter
    .byte ','
    ; Falls into <AssignNext>.
.endproc

;; Finds the next variable and its value.
;;
;; In: BX = the text at the variable, the data pointer on the stack
;; Also: LOPDAT (GWBAS)
.proc AssignNext
    call FindVariable                   ; DX = the variable
    pop si                              ; BX = the data, with the variable list on the stack
    xchg bx, si
    push si
    push dx                             ; keep the variable
    mov al, [bx]
    cmp al, ','                         ; a comma: the value follows
    je ReadValue
    mov al, [ReadingData]               ; without one, `READ` looks for the next `DATA`
    or al, al
    je ReadValue
    jmp NextData
.endproc

;; Reads the value at BX and assigns it to the variable on the stack.
;;
;; In: BX = the byte before the value, the variable and the variable list on the stack, ValueType = the variable's type
.proc ReadValue
    .byte $0D                           ; OR AX,NN: skips the next instruction
    ; Falls into <ScanValue>.
.endproc

;; Reads the value at BX into the accumulator. The first pass of `INPUT` calls it, and then nothing is assigned; from
;; <ReadValue> it goes on to assign the value.
;;
;; In: BX = the byte before the value, ValueType = the variable's type, AL = not zero to assign the value (<ReadValue>)
;; Out: BX = the data after the value, AccumulatorLow = the value, when it returns to the first pass
;; Also: SCNVAL (GWBAS)
.proc ScanValue
    xor al, al
    mov [InputPass], al
    call IsFileActive                   ; `INPUT #` reads the value from the file first
    je FromMemory
    jmp InputFileItem
    FromMemory:
    call TestValueType
    push ax                             ; the type less 3, for <AssignScannedValue>
    jne ScanNumber                      ; not a string
    call GetNextCharacter

    ; A string that starts with a quote ends at the next one.
    mov dh, al
    mov ch, al
    cmp al, '"'
    je MakeString

    ; Another string ends at a comma, and in a `DATA` statement at a colon too.
    mov al, [ReadingData]
    or al, al
    mov dh, al
    je UnquotedString
    mov dh, ':'
    ; Falls into <UnquotedString>.
.endproc

;; Makes a string that has no quotes, up to a comma or the character in DH.
;;
;; In: BX = the data, at the first character of the string, DH = the other terminator, 0 for none
;; Also: NCOLST (GWBAS)
.proc UnquotedString
    mov ch, ','
    dec bx                              ; <ScanToDelimiters> starts after BX
    ; Falls into <MakeString>.
.endproc

;; Makes a string of the data after BX, up to the end of the line or a terminator.
;;
;; In: BX = the byte before the string, CH, DH = the terminators
;; Also: NOWGET (GWBAS)
.proc MakeString
    call ScanToDelimiters
    ; Falls into <AssignScannedValue>.
.endproc

;; Assigns the value in the accumulator to the variable on the stack, and goes on at <AfterValue>.
;;
;; In the first pass of `INPUT` it assigns nothing, and returns to <ScanOneValue>.
;;
;; In: BX = the data after the value, on the stack the variable's type less 3 and the variable
;; Also: DOASIG (GWBAS)
.proc AssignScannedValue
    pop ax
    add al, 3                           ; the variable's type
    mov cl, al
    mov al, [InputPass]
    or al, al
    jne AssignIt
    ret
    AssignIt:
    mov al, cl
    xchg bx, dx                         ; DX = the data

    ; Put the return address on the stack in place of the variable, which goes to BX.
    mov bx, AfterValue-ROM_BASE
    pop si
    xchg bx, si
    push si
    push dx                             ; <ConvertAndAssign> returns it in BX
    jmp ConvertAndAssign
.endproc

;; Converts the number at BX, then goes to <AssignScannedValue>.
;;
;; In: BX = the byte before the number, the variable's type less 3 on the stack
;; Also: NUMINS (GWBAS)
.proc ScanNumber
    call GetNextCharacter
    pop ax
    push ax
    cmp al, 5                           ; carry = set only for a single; an integer, $FF, is read as a double too
    mov cx, AssignScannedValue-ROM_BASE
    push cx
    jae DoubleNumber
    jmp ParseNumber
    DoubleNumber:
    jmp ParseDouble
.endproc

;; Checks that a comma or the end of the data follows a value, and goes on to the next variable.
;;
;; At the end of the variable list, `READ` keeps its place in <DataPointer>.
;;
;; In: BX = the data after the value, the place in the variable list on the stack
;; Out: BX = the text after the statement, once all variables are assigned
;; Also: STRDN2 (GWBAS)
.proc AfterValue
    ; Skip spaces after the value.
    dec bx
    call GetNextCharacter
    je CheckList
    cmp al, ','
    je CheckList
    jmp RejectValue

    ;; Also: TRMOK (GWBAS)
    CheckList:
    pop si                              ; BX = the variable list, with the data on the stack
    xchg bx, si
    push si
    dec bx
    call GetNextCharacter
    je EndOfList
    jmp RequireComma                    ; another variable
    EndOfList:
    pop dx                              ; DX = the data
    mov al, [ReadingData]
    or al, al
    xchg bx, dx                         ; BX = the data, DX = the text
    je EndOfInput
    jmp SetDataPointer                  ; keep it, and return BX = the text
    EndOfInput:
    push dx
    pop bx
    jmp FinishPrint
.endproc

;; Finds the next `DATA` statement for `READ`, and reads the value after it. The number of each line it enters goes to
;; <DataLine>, for errors.
;;
;; In: BX = the text at the end of an item or statement, the variable and the variable list on the stack
;; Errors: Out of DATA at the end of the program
;; Also: DATLOP (GWBAS)
.proc NextData
    call DataStatement                  ; skip to the colon or the end of the line
    or al, al
    jne CheckForData                    ; a colon: another statement

    ; The next line: a link of zero ends the program.
    inc bx
    mov al, [bx]
    inc bx
    or al, [bx]
    mov dl, ERROR_OUT_OF_DATA
    jne NextLineOfData
    jmp ReportError
    NextLineOfData:
    inc bx
    mov dx, [bx]                        ; the line number
    inc bx
    mov [DataLine], dx

    ;; Also: NOWLIN (GWBAS)
    CheckForData:
    call GetNextCharacter
    cmp al, TOKEN_DATA
    jne NextData
    jmp ReadValue
.endproc

;; Checks for an equal sign, then evaluates the expression after it.
;;
;; In: BX = the text, at the equal sign
;; Out: BX = the text after the expression, AccumulatorLow = the value, ValueType = its type
;; Errors: Syntax error without the equal sign, and the errors of <EvaluateExpression>
;; Also: FRMEQL (GWBAS)
.proc EvaluateAfterEqual
    call CheckCharacter
    .byte TOKEN_EQUAL
    jmp EvaluateExpression
.endproc

;; Checks for an opening parenthesis, then evaluates the expression after it.
;;
;; In: BX = the text, at the parenthesis
;; Out: BX = the text after the expression, AccumulatorLow = the value, ValueType = its type
;; Errors: Syntax error without the parenthesis, and the errors of <EvaluateExpression>
;; Also: FRMPRN (GWBAS)
.proc EvaluateAfterParenthesis
    call CheckCharacter
    .byte '('
    ; Falls into <EvaluateExpression>.
.endproc
