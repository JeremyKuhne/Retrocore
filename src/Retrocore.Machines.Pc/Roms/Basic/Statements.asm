; retrocore: style=strict

;; The statements `RESUME`, `ERROR`, `AUTO`, `IF`, `LPRINT` and `PRINT`.
;;
;; `PRINT` takes its items one by one at <PrintItem>. A comma goes to <PrintComma>, `TAB(` and `SPC(` go to
;; <TabOrSpaces>, `USING` goes to <PrintUsing>, and an expression is evaluated and printed by <PrintString>. The
;; output goes to the screen, or to the file in <ActiveFile>, which is the printer for `LPRINT`. <FinishPrint> puts it
;; back to the screen.

.if VERSION >= 2
;; Runs `RESUME`, which ends an error trap routine: goes back to the statement of the error, to the one after it
;; (`RESUME NEXT`), or to a line.
;;
;; <InErrorHandler> stays set until the line is found, so that an error in `RESUME` itself is not trapped again.
;;
;; In: BX = the text after `RESUME`, AL = its first character
;; Out: BX = where <NextStatement> goes on
;; Errors: RESUME without error, Undefined line number
;; Also: RESUME (GWBAS)
.proc ResumeStatement
    mov al, [InErrorHandler]
    or al, al
    jne InTrap                          ; is a trap routine running?

    ; No: report that, and turn the trap off, or it would catch this error too.
    xor ax, ax
    mov [ErrorTrap], ax
    jmp NoErrorToResume
    InTrap:
    inc al                              ; $FF becomes 0
    mov [LastError], al                 ; no error left to edit the line for
    cmp byte [bx], TOKEN_NEXT
    je ResumeNext
    call ReadLineNumber                 ; DX = the line, 0 for none
    jne ResumeReturn                    ; more text: a syntax error follows
    or dx, dx
    je ResumeSameStatement
    call GotoLine                       ; BX = the line
    xor al, al
    mov [InErrorHandler], al            ; the trap routine has ended
    ; Falls into <ResumeReturn>.
.endproc

;; Goes on at BX. Text that does not belong to `RESUME` gives a syntax error there.
.proc ResumeReturn
    ret
.endproc

;; Runs `RESUME NEXT`: goes on after the statement that caused the error.
;; Also: RESNXT (GWBAS)
.proc ResumeNext
    call GetNextCharacter
    jne ResumeReturn                    ; more text: a syntax error follows
    ; Falls into <FinishResumeNext>.
.endproc

;; Skips the statement of the error, for `RESUME NEXT`.
;;
;; `ERROR` jumps here too when text follows its number. Version 1 has a plain return here, which gives a syntax error.
;; This version goes back to the statement of the last error instead, as `RESUME` does.
;;
;; In: zero = set for `RESUME NEXT`
.proc FinishResumeNext
    jmps RestoreErrorText
.endproc

;; Runs `RESUME` or `RESUME 0`: tries the statement of the error again.
;; Also: RES0 (GWBAS)
.proc ResumeSameStatement
    xor al, al
    mov [InErrorHandler], al            ; the trap routine has ended
    inc al                              ; zero clear: do not skip the statement
    ; Falls into <RestoreErrorText>.
.endproc

;; Goes back to the line and statement of the error, and skips that statement when zero is set.
;;
;; In: zero = set to go on after the statement
;; Out: BX = the text at the colon or zero before the statement, or after it, CurrentLine = the line
;; Also: RESTXT (GWBAS)
.proc RestoreErrorText
    mov ax, [ErrorLine]
    mov [CurrentLine], ax
    mov bx, [ErrorText]
    jne ResumeReturn                    ; try the statement again

    ; A zero before the statement means that it is the first of its line: pass the link and the line number.
    cmp byte [bx], 0
    jne SkipColon
    add bx, 4
    SkipColon:
    inc bx                              ; past the colon, or the header's last byte
    jmp SkipFailedStatement             ; also ends the trap routine
.endproc
.else
;; Runs `RESUME`, which ends an error trap routine: goes back to the statement of the error, to the one after it
;; (`RESUME NEXT`), or to a line.
;;
;; The trap routine counts as ended at once, so an error in `RESUME` itself is trapped again. The later versions change
;; that.
;;
;; In: BX = the text after `RESUME`, AL = its first character
;; Out: BX = where <NextStatement> goes on
;; Errors: RESUME without error, Undefined line number
;; Also: RESUME (GWBAS)
.proc ResumeStatement
    mov dx, InErrorHandler
    mov si, dx
    lodsb
    or al, al
    jne InTrap                          ; is a trap routine running?
    jmp NoErrorToResume
    InTrap:
    inc al                              ; $FF becomes 0
    mov [LastError], al                 ; no error left to edit the line for
    mov di, dx
    stosb                               ; the trap routine has ended
    mov al, [bx]
    cmp al, TOKEN_NEXT
    je ResumeNext
    call ReadLineNumber                 ; DX = the line, 0 for none
    jne AssignDone                      ; more text: a syntax error follows
    or dx, dx
    je SameStatement
    jmp GotoLine
    SameStatement:
    inc al                              ; zero clear: do not skip the statement
    jmps RestoreErrorPlace
.endproc

;; Runs `RESUME NEXT`: goes on after the statement that caused the error.
;; Also: RESNXT (GWBAS)
.proc ResumeNext
    call GetNextCharacter
    je RestoreErrorPlace
    ; Falls into <FinishResumeNext>.
.endproc

;; Goes on at BX. Text that does not belong to `RESUME` or `ERROR` gives a syntax error there.
.proc FinishResumeNext
    ret
.endproc

;; Goes back to the line and statement of the error, and skips that statement when zero is set.
;;
;; In: zero = set to go on after the statement
;; Out: BX = the text at the colon or zero before the statement, or after it, CurrentLine = the line
.proc RestoreErrorPlace
    mov bx, [ErrorText]
    xchg bx, dx
    mov bx, [ErrorLine]
    mov [CurrentLine], bx
    xchg bx, dx
    jne FinishResumeNext                ; try the statement again

    ; A zero before the statement means that it is the first of its line: pass the link and the line number.
    mov al, [bx]
    or al, al
    jne SkipColon
    inc bx
    inc bx
    inc bx
    inc bx
    SkipColon:
    inc bx                              ; past the colon, or the header's last byte
    jmp DataStatement
.endproc
.endif

;; Runs `ERROR`: causes the error with the given code.
;;
;; In: BX = the text after `ERROR`
;; Errors: the error asked for, Illegal function call for the code 0
;; Also: ERRORS (GWBAS)
.proc ErrorStatement
    call EvaluateByte                   ; AL, DL = the code
    jne FinishResumeNext                ; more text
    or al, al
    jne Report
    jmp IllegalFunctionCall
    ;; Also: GOERR (GWBAS)
    Report:
    jmp ReportError
.endproc

;; Runs `AUTO`: makes <CommandLoop> offer line numbers, from a start line and by an increment.
;;
;; `AUTO` alone uses 10 for both, and a start line alone the increment 10. With a comma, a start line left out is 0,
;; and an increment left out is the one used last.
;;
;; In: BX = the text after `AUTO`, zero = set when nothing follows
;; Errors: Syntax error, Illegal function call for an increment of 0
;; Also: AUTO (GWBAS)
.proc AutoStatement
    mov dx, $0A                         ; 10, for both when nothing follows
    push dx                             ; the start line
    je SetAuto
    call ReadLineOrDot                  ; DX = the start line
    xchg bx, dx

    ; Put the start line on the stack in place of the 10, which goes to BX.
    pop si
    xchg bx, si
    push si
    je SetAutoIncrement
    xchg bx, dx                         ; BX = the text
    call CheckCharacter
    .byte ','
    mov dx, [AutoIncrement]             ; a comma alone: the increment used last
    je SetAuto
    call ReadLineNumber                 ; DX = the increment
    je SetAuto
    jmp SyntaxError                     ; more text
.endproc

;; Starts `AUTO` with the increment in DX.
;;
;; In: DX = the increment, the start line on the stack
;; Also: SNGAUT (GWBAS)
.proc SetAuto
    xchg bx, dx
    ; Falls into <SetAutoIncrement>.
.endproc

;; Starts `AUTO` with the increment in BX.
;;
;; In: BX = the increment, the start line on the stack
;; Errors: Illegal function call for an increment of 0
;; Also: SNGAU1 (GWBAS)
.proc SetAutoIncrement
    mov al, bh
    or al, bl
    jne Start
    jmp IllegalFunctionCall
    Start:
    mov [AutoIncrement], bx
    mov [AutoNumbering], al             ; not zero: `AUTO` is on
    pop bx
    mov [AutoLine], bx                  ; the first line number to offer
    pop cx                              ; drop the return to <NextStatement>
    jmp CommandLoop
.endproc

;; Runs `IF`: evaluates the condition, and checks that `THEN` or `GOTO` follows it, perhaps after a comma.
;;
;; In: BX = the text after `IF`
;; Errors: Syntax error, Type mismatch for a string
;; Also: IFS (GWBAS)
.proc IfStatement
    call EvaluateExpression             ; the condition
    mov al, [bx]
    cmp al, ','
    jne CheckThen
    call GetNextCharacter
    CheckThen:
    cmp al, TOKEN_GOTO
    je BranchOnCondition
    call CheckCharacter
    .byte TOKEN_THEN

    ; <RunBranch> steps to the character after `THEN` or `GOTO`.
    dec bx
    ; Falls into <BranchOnCondition>.
.endproc

;; Runs the part after `THEN` if the condition in the accumulator is not zero, else looks for the matching `ELSE`.
;;
;; In: AccumulatorLow = the condition, BX = the text, before the part to run
;; Also: OKGOTO (GWBAS)
.proc BranchOnCondition
    push bx
    call GetSign                        ; zero = set when the condition is false
    pop bx
    je SkipToElse
    ; Falls into <RunBranch>.
.endproc

;; Runs the part after `THEN` or `ELSE`: goes to a line number, or executes a statement.
;;
;; In: BX = the text, just before the part
;; Also: DOCOND (GWBAS)
.proc RunBranch
    call GetNextCharacter
    jne NotEmpty
    ret                                 ; nothing to run
    NotEmpty:
    cmp al, LINE_NUMBER                 ; a line number alone means `GOTO`
    jne NotLineNumber
    jmp GotoStatement
    NotLineNumber:
    cmp al, LINE_POINTER                ; one that `GOTO` has turned into an address
    je GoToPointer
    jmp DispatchStatement
    GoToPointer:
    mov bx, [ConstantLow]               ; BX = the byte before the line
    ; Falls into <BranchReturn>.
.endproc

;; Goes on at BX, with a new line, or with the next line when an `IF` has nothing to run.
.proc BranchReturn
    ret
.endproc

;; Finds the `ELSE` of an `IF` whose condition is false, or the end of the line, and runs the part after it.
;;
;; An `IF` inside the skipped part takes the next `ELSE` for itself.
;;
;; In: BX = the text after the condition
;; Also: FALSIF (GWBAS)
.proc SkipToElse
    mov dh, 1                           ; the number of `ELSE`s to find

    ;; Also: SKPMRF (GWBAS)
    SkipOneStatement:
    call DataStatement                  ; skip a statement, adding its `IF`s to DH
    or al, al                           ; the end of the line?
    je BranchReturn
    call GetNextCharacter
    cmp al, TOKEN_ELSE
    jne SkipOneStatement
    dec dh                              ; is it the one of this `IF`?
    jne SkipOneStatement
    jmps RunBranch
.endproc

;; Runs `LPRINT`: prints a list of items on the printer.
;;
;; In: BX = the text after `LPRINT`
;; Out: BX = the text after the list
.proc LprintStatement
    call OpenFileToPrinter
    jmps PrintNextItem
.endproc

;; Runs `PRINT`: prints a list of items on the screen, or to the file of `PRINT #`.
;;
;; In: BX = the text after `PRINT`, AL = its first character
;; Out: BX = the text after the list
.proc PrintStatement
    call SelectFileOperand              ; `PRINT #n,` selects a file
    ; Falls into <PrintNextItem>.
.endproc

;; Prints the item at BX. When the statement ends here instead, it starts a new line.
;;
;; In: BX = the text at the item
;; Also: NEWCHR (GWBAS)
.proc PrintNextItem
    ; Read the character again.
    dec bx
    call GetNextCharacter
    jne PrintItem
    call PrintNewLine                   ; no item, or no comma or semicolon after the last one
    ; Falls into <PrintItem>.
.endproc

;; Prints the item at BX, or ends `PRINT`.
;;
;; A number is printed with a space after it.
;;
;; In: BX = the text at the item, AL = its first character, zero = set at the end of the statement
;; Out: BX = the text after the list, once all items are printed
;; Errors: the errors of <EvaluateExpression>
.proc PrintItem
    jne HaveItem
    jmp FinishPrint
    HaveItem:
    cmp al, TOKEN_USING
    jne NotUsing
    jmp PrintUsing

    NotUsing:
    cmp al, TOKEN_TAB
    jne NotTab
    jmp TabOrSpaces
    NotTab:
    cmp al, TOKEN_SPC
    jne NotSpaces
    jmp TabOrSpaces
    NotSpaces:
    push bx                             ; keep the text pointer
    cmp al, ','                         ; a comma moves to the next print zone
    je PrintComma
    cmp al, ';'                         ; a semicolon prints nothing
    jne PrintExpression
    jmp NextPrintCharacter
    ;; Also: PRTS (GWBAS)
    PrintExpression:
    pop cx                              ; drop the text pointer
    call EvaluateExpression
    push bx                             ; the text after the expression
    call TestValueType
    je PrintString
    call FormatNumber                   ; BX = the text of a number
    call ScanString                     ; make it a string, BX = its end

    ; Put a space over the zero that ends the text, and make the string one character longer.
    mov byte [bx], ' '
    mov bx, [AccumulatorLow]
    inc byte [bx]
    ; Falls into <PrintString>.
.endproc

;; Prints the string in the accumulator, on a new line if it would not fit on this one.
;;
;; No new line is started in the first column, when the width is 255, and for a file on a disk.
;;
;; In: AccumulatorLow = the string's descriptor, the text pointer on the stack
;; Also: STRDON (GWBAS)
.proc PrintString
    int $99                             ; a hook for Disk and Advanced BASIC
    mov bx, [AccumulatorLow]
    push bx
    call IsFileActive
    je OnScreen
    call TestActiveDevice               ; a device, or a file on a disk?
    js DeviceWidth
    jmp PrintTheString
    DeviceWidth:
    call GetFileWidth                   ; AL = the width set for the device
    jmps HaveWidth
    OnScreen:
    mov al, [ScreenWidth]
    HaveWidth:
    mov ch, al                          ; CH = the width
    inc al                              ; 255: lines of any length
    je PrintTheString
    call IsFileActive
    je ScreenColumn
    call PointToFileColumn              ; BX = the address of the device's column
    mov al, [bx]
    jmps CheckRoom
    ScreenColumn:
    call GetConsoleColumn               ; AL = the cursor's column
    CheckRoom:
    pop bx                              ; BX = the descriptor
    push bx
    or al, al                           ; already in the first column?
    je PrintTheString
    add al, [bx]                        ; the column after the string
    cmc                                 ; past 255: carry clear, for a new line
    jae StartLineIfNeeded
    dec al
    cmp al, ch                          ; carry = set when the last character fits
    ; Falls into <StartLineIfNeeded>.
.endproc

;; Starts a new line if carry is clear, then prints the string in the accumulator and goes on to the next item.
;;
;; In: carry = clear for a new line, AccumulatorLow = the string's descriptor, the descriptor's address and the text
;;     pointer on the stack
;; Also: LINCHK (GWBAS)
.proc StartLineIfNeeded
    jb PrintTheString
    call PrintNewLine
    ; Falls into <PrintTheString>.
.endproc

;; Prints the string in the accumulator, and goes on with the next item at <PrintNextItem>.
;;
;; In: AccumulatorLow = the string's descriptor, its address and the text pointer on the stack
;; Also: LINCH2 (GWBAS)
.proc PrintTheString
    pop bx                              ; drop the descriptor's address
    call PrintStringValue
    pop bx                              ; BX = the text pointer
    jmp PrintNextItem
.endproc

;; Moves to the next print zone, for a comma in `PRINT`.
;;
;; In: SP = at the text pointer, which is at the comma
;; Also: COMPRT (GWBAS)
.proc PrintComma
    int $9A                             ; a hook for Disk and Advanced BASIC
    mov cx, FILE_COLUMN
    mov bx, [ActiveFile]
    add bx, cx                          ; the file's column, if there is a file
    ; Falls into <NextPrintZone>.
.endproc

;; Moves the output to the next 14-column print zone, and goes on with the next item.
;;
;; On the screen, a comma in the last zone (<LastPrintZone>) starts a new line. In a file it never does.
;;
;; In: BX = the address of the file's column, the text pointer on the stack
.proc NextPrintZone
    call IsFileActive
    mov al, [bx]                        ; the file's column
    jne SpacesToZone
    mov al, [LastPrintZone]
    mov ch, al
    call GetConsoleColumn               ; the cursor's column
    cmp al, $FF
    je SpacesToZone
    cmp al, ch                          ; carry = set before the last zone
    ; Falls into <ZoneOrNewline>.
.endproc

;; Starts a new line if carry is clear, else prints the spaces to the next zone.
;;
;; In: carry = clear for a new line, AL = the column, the text pointer on the stack
;; Also: CHKCOM (GWBAS)
.proc ZoneOrNewline
    jb InZone
    call PrintNewLine                   ; returns with carry clear
    InZone:
    jb SpacesToZone
    jmp NextPrintCharacter              ; a new line is the start of a zone
.endproc

;; Prints the spaces from the column in AL to the next 14-column zone.
;;
;; In: AL = the column, the text pointer on the stack
;; Also: MORCOM (GWBAS)
.proc SpacesToZone
    sub al, $0E                         ; the column in its zone, less 14
    jae SpacesToZone
    not al                              ; the spaces to the next zone, less one
    jmps PrintSpaces
.endproc

;; Prints the spaces of `TAB(` and `SPC(`, and goes on with the next item.
;;
;; The count is taken modulo the width of the line, unless that is 255 or the output goes to a file on a disk. `TAB(`
;; to a column left of the cursor starts a new line first.
;;
;; In: BX = the text at the token, AL = the token
;; Errors: Syntax error without the closing parenthesis, and the errors of <EvaluateInteger>
;; Also: TABER (GWBAS)
.proc TabOrSpaces
    push ax                             ; keep the token
    call GetNextCharacter
    call EvaluateInteger                ; DX = the column or the count
    pop ax
    push ax
    cmp al, TOKEN_SPC
    je CheckSign
    dec dx                              ; `TAB(` counts columns from 1
    CheckSign:
    mov al, dh
    or al, al
    js UseZero
    jmp FoldCount
    UseZero:
    mov dx, 0                           ; a negative number counts as 0
    ;; Also: SPCNDC (GWBAS)
    FoldCount:
    push bx                             ; keep the text pointer
    call IsFileActive
    je OnScreen
    call TestActiveDevice               ; a file on a disk has no width
    js DeviceWidth
    jmp HaveCount
    DeviceWidth:
    call GetFileWidth                   ; AL = the width set for the device
    jmps HaveWidth
    OnScreen:
    mov al, [ScreenWidth]
    HaveWidth:
    mov bl, al
    inc al                              ; 255: lines of any length
    je HaveCount
    mov bh, 0
    call ModuloIntegers                 ; BX = DX MOD the width
    xchg bx, dx
    ;; Also: LNOMOD (GWBAS)
    HaveCount:
    pop bx
    call CheckCharacter
    .byte ')'
    dec bx                              ; <NextPrintCharacter> steps on again
    pop ax                              ; the token
    sub al, TOKEN_SPC                   ; zero for `SPC(`, which counts from column 0
    push bx                             ; the text pointer for the next item
    je SpacesUntilColumn

    ; `TAB(` counts from the column of the file or of the cursor.
    mov cx, FILE_COLUMN
    mov bx, [ActiveFile]
    add bx, cx
    call IsFileActive
    mov al, [bx]
    jne SpacesUntilColumn
    call GetConsoleColumn
    ; Falls into <SpacesUntilColumn>.
.endproc

;; Prints the spaces from the column in AL to the column in DL, on a new line if that is left of AL.
;;
;; In: AL = the column now, DL = the column to go to, the text pointer on the stack
;; Also: DOSIZT (GWBAS)
.proc SpacesUntilColumn
    not al                              ; DL - AL - 1, carry = set when DL is to the right
    add al, dl
    jb PrintSpaces
    inc al
    je NextPrintCharacter               ; already there

    ; DL is to the left: start a new line, and print DL spaces. The sign test also drops counts above 128.
    call PrintNewLine
    mov al, dl
    dec al
    jns PrintSpaces
    jmp NextPrintCharacter
.endproc

;; Prints one more space than AL says, and goes on with the next item.
;;
;; In: AL = the number of spaces, less one, the text pointer on the stack
;; Also: ASPA2 (GWBAS)
.proc PrintSpaces
    inc al
    mov ch, al                          ; CH counts the spaces
    mov al, ' '
    NextSpace:
    call PrintCharacter
    dec ch
    jne NextSpace
    ; Falls into <NextPrintCharacter>.
.endproc

;; Steps past the comma, semicolon or closing parenthesis, and goes on with the next item.
;;
;; In: SP = at the text pointer
;; Also: NOTABR (GWBAS)
.proc NextPrintCharacter
    pop bx                              ; BX = the text pointer
    call GetNextCharacter
    jmp PrintItem
.endproc

;; Ends a statement that used a file: closes the printer's file of `LPRINT`, and selects the screen and keyboard again.
;;
;; Out: AL = 0, zero = set, ActiveFile = 0
;; Keeps: BX, CX, DX
.proc FinishPrint
    int $9B                             ; a hook for Disk and Advanced BASIC
    xor al, al                          ; file 0, the one of `LPRINT`
    push bx
    push dx
    push cx
    call CloseFile
    pop cx
    pop dx
    xor al, al
    mov bh, al
    mov bl, al
    mov [ActiveFile], bx                ; no file
    pop bx
    ret
.endproc
