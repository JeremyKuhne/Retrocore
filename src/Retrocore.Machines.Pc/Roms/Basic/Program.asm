; retrocore: style=strict

;; `POKE`, `RENUM`, `OPTION BASE` and `RANDOMIZE`, the conversion of the program's line numbers to pointers and
;; back, the search for the end of a loop, and the comparison of strings.

;; Runs `POKE`, which stores a byte at an address in the segment that `DEF SEG` chose.
;;
;; In: BX = the text after `POKE`
;; Out: BX = the text after the statement
;; Errors: `Illegal function call` for a value outside 0 to 255, or in direct mode with a protected program
;; Also: POKE (GWBAS)
.proc PokeStatement
    call EvaluateAddress                ; DX = the address
    push dx
    call CheckDirectProtection
    call CheckCharacter
    .byte ','
    call EvaluateByte                   ; AL = the byte
    pop dx
    push es
    mov es, [DefinedSegment]            ; DEF SEG's segment
    mov di, dx
    stosb
    pop es
    ret
.endproc

;; Evaluates the expression at BX as an address from -32768 to 65535.
;;
;; In: BX = the text
;; Out: DX = the address, BX = the text after the expression
;; Errors: `Overflow` outside that range, `Type mismatch` for a string
;; Also: FRMQNT (GWBAS)
.proc EvaluateAddress
    call EvaluateExpression
    push bx
    call ConvertToAddress
    xchg bx, dx                         ; DX = the address
    pop bx

    Done:
    ret
.endproc

;; Converts the FAC to a 16-bit address. The numbers 32768 to 65535 give the same bits as -32768 to -1.
;;
;; A single or double from 32768 to 65535 has 65536 subtracted before <CintFunction> makes it an integer.
;;
;; In: FAC = the number, ValueType = its type
;; Out: BX = the integer, which is also in the FAC
;; Errors: `Overflow` outside -32768 to 65535, `Type mismatch` for a string
;; Also: FRQINT (GWBAS)
.proc ConvertToAddress
    mov cx, CintFunction-ROM_BASE       ; go on at CintFunction when done
    push cx
    call TestValueType
    js EvaluateAddress::Done            ; an integer already
    int $A4                             ; a hook for Disk and Advanced BASIC
    mov al, [Fac]                       ; FAC's exponent
    cmp al, $90                         ; from 32768 to 65535, or negative?
    jne EvaluateAddress::Done
    call GetNumberSign
    js EvaluateAddress::Done            ; negative: CintFunction checks it
    call CsngFunction
    mov cx, $9180                       ; CX and DX = -65536
    mov dx, 0
    jmp AddSingle
.endproc

;; Runs `RENUM`, which renumbers the program's lines and the line numbers that refer to them.
;;
;; `RENUM` [new][,[old][,increment]]: the lines from old (the first line by default) on are numbered from new (10)
;; in steps of increment (10). It first checks that the new numbers are at most 65529 and that every line before old
;; has a number below new. Then it converts the references to pointers (<ConvertLinesToPointers>), renumbers,
;; converts them back to the new numbers (<ConvertPointersToLines>) and ends in direct mode.
;;
;; In: BX = the text after `RENUM`, AL = its first character, zero = set at the end of the statement
;; Errors: `Illegal function call` for a zero increment or numbers that don't fit, `Syntax error` for anything after
;;     the increment
;; Also: RESEQ (GWBAS)
.proc RenumStatement
    mov cx, $0A                         ; the increment, 10 unless given
    push cx
    mov dh, ch                          ; DX = old, 0 for the first line, CX = new, 10
    mov dl, ch
    je HaveArguments
    cmp al, ','
    je AfterNew                         ; new is left out
    push dx                             ; keep old, 0
    call ReadLineOrDot                  ; DX = new
    mov ch, dh                          ; CX = new
    mov cl, dl
    pop dx
    je HaveArguments                    ; the statement ends

    ;; Also: EATCOM (GWBAS)
    AfterNew:
    call CheckCharacter
    .byte ','
    call ReadLineOrDot                  ; DX = old
    je HaveArguments                    ; the statement ends
    pop ax                              ; drop the default increment
    call CheckCharacter
    .byte ','
    push dx                             ; keep old
    call ReadLineNumber                 ; DX = the increment
    je CheckIncrement
    jmp SyntaxError                     ; the statement must end here
    CheckIncrement:
    or dx, dx
    jne StackIncrement
    jmp IllegalFunctionCall             ; a zero increment
    StackIncrement:
    xchg bx, dx                         ; stack the increment over old, DX = old
    pop si
    xchg bx, si
    push si
    xchg bx, dx

    ;; Also: RESNN (GWBAS)
    HaveArguments:
    push cx                             ; keep new
    call FindLine                       ; CX = the line old, or the one after
    pop dx                              ; DX = new
    push dx
    push cx
    call FindLine                       ; CX = the first line with the number new or higher
    mov bx, cx
    pop dx                              ; DX = the line old
    cmp bx, dx                          ; it may not come before the line old
    xchg bx, dx
    jae StartCounting
    jmp IllegalFunctionCall
    StartCounting:
    pop dx                              ; DX = new
    pop cx                              ; CX = the increment
    pop ax                              ; drop the return to NextStatement
    push bx                             ; the first line to renumber
    push dx                             ; new
    jmps CheckLine

    ;; Also: NXTRSC (GWBAS)
    NextNumber:
    add bx, cx                          ; the next line's new number
    jae CheckLimit
    jmp IllegalFunctionCall             ; past 65535
    CheckLimit:
    xchg bx, dx                         ; DX = the number, BX = the line
    push bx
    mov bx, $FFF9                       ; 65529, the largest line number
    cmp bx, dx
    pop bx
    jae CheckLine
    jmp IllegalFunctionCall

    ;; Also: NXTRSL (GWBAS)
    CheckLine:
    push dx                             ; keep the number
    mov dx, [bx]                        ; the link to the next line
    or dx, dx
    xchg bx, dx                         ; BX = the next line
    pop dx                              ; DX = the number
    je Renumber
    mov al, [bx]                        ; zero: only the program's end follows, so there is no line to number
    inc bx
    or al, [bx]
    lahf
    dec bx
    sahf
    xchg bx, dx                         ; BX = the number, DX = the next line
    jne NextNumber

    ;; Also: RESSD1 (GWBAS)
    Renumber:
    ; The numbers fit. Turn the references into pointers, number the lines, and turn the pointers back.
    push cx
    call ConvertLinesToPointers         ; line numbers in the text to pointers
    pop cx                              ; CX = the increment
    pop dx                              ; DX = new
    pop bx                              ; BX = the first line to renumber

    ;; Also: RESNX1 (GWBAS)
    NextLine:
    push dx                             ; keep the number
    mov dx, [bx]
    inc bx
    or dx, dx
    je RestoreNumbers                   ; the program's end
    xchg bx, dx                         ; stack the link, DX = the number
    pop si
    xchg bx, si
    push si
    xchg bx, dx
    inc bx                              ; past the link
    mov [bx], dx
    xchg bx, dx                         ; the next number
    add bx, cx
    xchg bx, dx
    pop bx                              ; BX = the next line
    jmps NextLine

    ;; Also: SCCALL (GWBAS)
    RestoreNumbers:
    mov cx, ShowReady-ROM_BASE          ; go there when done: it drops the number from the stack
    push cx
    .byte $3C                           ; CMP AL,NN: skips the next instruction
    ; Falls into <ConvertLinesToPointers>.
.endproc

;; Turns the line numbers in the program's text into pointers to the lines.
;;
;; It is the skipped part of an instruction, which makes AL nonzero and so chooses the direction. A line number that
;; does not exist stays, and is reported. After `ON ERROR GOTO`, 0 stays, since it means no line.
;;
;; Out: LinePointers = nonzero
;; See: <ConvertPointersToLines>
;; Also: SCCLIN (GWBAS)
.proc ConvertLinesToPointers
    .byte $0D                           ; OR AX,NN: skips the next instruction, and AL is not zero
    ; Falls into <ConvertPointersToLines>.
.endproc

;; Turns the line pointers in the program's text back into line numbers.
;;
;; `GOTO` and the like replace a line number by a pointer when they first run (<LINE_POINTER>), so that they need no
;; search later. The scan also serves <ConvertLinesToPointers>, which enters after the first instruction.
;;
;; <ConvertPointersToLines::PopText> goes on scanning after a constant was replaced, with the text pointer and the
;; line's number stacked.
;;
;; Out: LinePointers = zero
;; Also: SCCPTR (GWBAS)
.proc ConvertPointersToLines
    xor al, al
    mov [LinePointers], al              ; zero: to numbers, nonzero: to pointers
    mov bx, [ProgramStart]
    dec bx

    ;; Also: SCNPLN (GWBAS)
    NextLine:
    inc bx                              ; BX = the next line, after the zero that ends one
    mov al, [bx]
    inc bx
    or al, [bx]
    jne ScanLine
    ret                                 ; a zero link ends the program
    ScanLine:
    inc bx
    mov dx, [bx]                        ; DX = the line's number
    inc bx

    ;; Also: SCNEXT (GWBAS)
    NextCharacter:
    call GetNextCharacter

    ;; Also: SCNEX2 (GWBAS)
    CheckToken:
    or al, al
    je NextLine
    mov cl, al
    mov al, [LinePointers]              ; which way?
    or al, al
    mov al, cl
    je PointerToNumber
    int $A5                             ; a hook for Disk and Advanced BASIC
    cmp al, TOKEN_ERROR                 ; ON ERROR GOTO 0 must stay
    jne CheckNumber
    call GetNextCharacter
    cmp al, TOKEN_GOTO
    jne CheckToken
    call GetNextCharacter
    cmp al, LINE_NUMBER
    jne CheckToken
    push dx
    call TakeConstant                   ; DX = the line number
    or dx, dx                           ; line 0?
    jne FindTarget
    jmps PopLine

    ;; Also: NTERRG (GWBAS)
    CheckNumber:
    cmp al, LINE_NUMBER
    jne NextCharacter
    push dx
    call TakeConstant                   ; DX = the line number

    ;; Also: CHGPTR (GWBAS)
    FindTarget:
    push bx                             ; the text after the constant
    call FindLine                       ; find the line
    lahf
    dec cx                              ; CX = the zero ending the line before
    sahf
    mov al, LINE_POINTER
    jb ReplaceConstant                  ; the line exists

    ; Report a line that does not exist, and leave its number.
    call StartNewLine
    mov bx, UndefinedLineText-ROM_BASE
    push dx
    call PrintText
    pop bx
    call PrintInteger                   ; the missing number
    pop cx
    pop bx                              ; BX = the number of the line it is in
    push bx
    push cx
    call PrintInLineNumber              ; " in m"

    ;; Also: SCNPOP (GWBAS)
    PopText:
    pop bx                              ; BX = the text pointer

    ;; Also: SCNEX3 (GWBAS)
    PopLine:
    pop dx                              ; DX = the line's number
    dec bx                              ; to read the character there next

    ;; Also: JSCNXT (GWBAS)
    ToNext:
    jmps NextCharacter
.endproc

;; What `RENUM` prints before the number of a line that does not exist. " in " and the line that refers to it follow
;; the number.
UndefinedLineText:
    .byte "Undefined line "
    .byte $00

;; Turns a line pointer back into the line's number, for <ConvertPointersToLines>.
;;
;; In: AL = the token at BX, DX = the number of the line it is in
;; Also: SCNPT2 (GWBAS)
.proc PointerToNumber
    cmp al, LINE_POINTER
    jne ConvertPointersToLines::ToNext  ; anything else stays
    push dx                             ; the number of the line it is in
    call TakeConstant                   ; DX = the pointer
    push bx                             ; the text after the constant
    xchg bx, dx
    inc bx                              ; past the zero before the line and the line's link
    inc bx
    inc bx
    mov cl, [bx]                        ; CX = the line's number
    inc bx
    mov ch, [bx]
    mov al, LINE_NUMBER
    ; Falls into <ReplaceConstant>.
.endproc

;; Replaces the constant just scanned by the token in AL and the value in CX, then goes on scanning at
;; <ConvertPointersToLines::PopText>.
;;
;; In: AL = the token, CX = the value, SP = at the text after the constant, then the number of the line it is in
;; Also: MAKPTR (GWBAS)
.proc ReplaceConstant
    mov bx, ConvertPointersToLines::PopText-ROM_BASE
    push bx                             ; return there from StoreConstant
    mov bx, [ConstantText]              ; the text after the constant
    ; Falls into <StoreConstant>.
.endproc

;; Rewrites the three-byte constant before BX as the token in AL with the value in CX.
;;
;; In: BX = the text after the constant, AL = the token, CX = the value
;; Keeps: AL, BX, CX, DX
;; Also: CONCH2 (GWBAS)
.proc StoreConstant
    push bx
    dec bx
    mov [bx], ch
    dec bx
    mov [bx], cl
    dec bx
    mov [bx], al
    pop bx

    Done:
    ret
.endproc

;; Turns the program's line pointers back into line numbers, if it has any.
;;
;; Out: LinePointers = zero
;; Also: DEPTR (GWBAS)
.proc RestoreLineNumbers
    mov al, [LinePointers]
    or al, al
    je StoreConstant::Done              ; there are only numbers
    jmp ConvertPointersToLines
.endproc

;; Runs `OPTION BASE`, which makes 0 or 1 the lowest subscript of arrays.
;;
;; In: BX = the text after `OPTION`
;; Out: BX = the text after the statement
;; Errors: `Duplicate Definition` if it has run already or there are arrays, `Syntax error` without BASE or for
;;     another number
;; Also: OPTION (GWBAS)
.proc OptionStatement
    call CheckCharacter
    .byte 'B'
    call CheckCharacter
    .byte 'A'
    call CheckCharacter
    .byte 'S'
    call CheckCharacter
    .byte 'E'
    mov al, [OptionBaseSet]             ; it may run only once
    or al, al
    je CheckArrays
    jmp DuplicateDefinition
    CheckArrays:
    push bx
    mov bx, [ArraysStart]               ; and before there are arrays
    xchg bx, dx
    mov bx, [ArraysEnd]
    cmp bx, dx
    je ReadBase
    jmp DuplicateDefinition
    ReadBase:
    pop bx
    mov al, [bx]                        ; the base, a digit in the text
    sub al, '0'
    jae CheckBase
    jmp SyntaxError
    CheckBase:
    cmp al, 2
    jb StoreBase
    jmp SyntaxError
    StoreBase:
    mov [OptionBase], al
    inc al
    mov [OptionBaseSet], al             ; not zero
    call GetNextCharacter

    Done:
    ret
.endproc

;; Prints the zero-terminated message in the ROM at BX on the screen, whatever the output is going to.
;;
;; In: BX = the message, in segment CS
;; Out: BX = the zero at its end, AL = 0
;; Also: STRPRN (GWBAS)
.proc PrintConsoleText
    cs
    mov al, [bx]
    or al, al
    je OptionStatement::Done
    call PrintConsoleCharacter
    inc bx
    jmps PrintConsoleText
.endproc

;; Prints the character in AL on the screen, even when the output goes to a file.
;;
;; It enters <PrintCharacter>'s code after the test for a file, with AL and the flags on the stack as that code
;; expects.
;;
;; In: AL = the character
.proc PrintConsoleCharacter
    lahf
    xchg al, ah
    push ax
    xchg al, ah
    jmp PrintStackedCharacter
.endproc

;; Runs `RANDOMIZE`, which sets the seed of the random numbers.
;;
;; With no argument, it prints <SeedPrompt> and reads a number from the keyboard. It asks again until the line holds
;; only a number, or nothing, which counts as 0. The seed becomes an integer, which replaces the high two of the three
;; mantissa bytes of the last random number, and a new random number is made from that.
;;
;; In: BX = the text after `RANDOMIZE`, zero = set at the end of the statement
;; Out: BX = the text after the statement
;; Errors: `Overflow` for a seed outside -32768 to 32767, `Type mismatch` for a string. Ctrl+Break at the prompt
;;     stops the program
;; Also: RANDOM (GWBAS)
.proc RandomizeStatement
    je AskForSeed
    call EvaluateExpression
    push bx
    call CintFunction
    jmps StoreSeed

    ;; Also: INPRG (GWBAS)
    AskForSeed:
    push bx                             ; keep the text pointer

    ;; Also: INPRAG (GWBAS)
    Ask:
    mov bx, SeedPrompt-ROM_BASE
    call PrintText
    call PromptAndReadLine              ; carry: Ctrl+Break
    pop dx                              ; DX = the text pointer
    jae ParseSeed
    jmp StopWithBreak                   ; it drops the return address itself
    ParseSeed:
    push dx
    inc bx                              ; past InputComma to the line typed
    mov al, [bx]                        ; ParseNumber wants the first character in AL
    call ParseNumber
    mov al, [bx]
    or al, al                           ; anything after it: ask again
    jne Ask
    call CintFunction

    ;; Also: STRNDS (GWBAS)
    StoreSeed:
    mov [RandomSeed], bx                ; BX = the seed
    call NextRandomNumber               ; start the sequence again
    pop bx
    ret
.endproc

;; What `RANDOMIZE` prints to ask for a seed. <PromptAndReadLine> adds "? ".
SeedPrompt:
    .byte "Random number seed (-32768 to 32767)"
    .byte $00

;; Scans ahead from a `WHILE` for the `WEND` that matches it.
;;
;; In: BX = the text after `WHILE`
;; Out: BX = the text at the `WEND`, LoopEndLine = the `WEND`'s line number
;; Errors: `WHILE without WEND` when the program ends first
;; See: <FindLoopEnd>
;; Also: WNDSCN (GWBAS)
.proc FindWend
    mov cl, ERROR_WHILE_WITHOUT_WEND
    jmps FindLoopEnd
.endproc

;; Scans ahead from a `FOR` for the `NEXT` that matches it.
;;
;; In: BX = the text after the `FOR` statement
;; Out: BX = the text just before the variable that the matching `NEXT` may name, LoopEndLine = the `NEXT`'s line
;;     number
;; Errors: `FOR Without NEXT` when the program ends first, and the errors of <FindVariable>
;; See: <FindLoopEnd>
;; Also: NXTSCN (GWBAS)
.proc FindNext
    mov cl, ERROR_FOR_WITHOUT_NEXT
    ; Falls into <FindLoopEnd>.
.endproc

;; Scans ahead for the end of a loop. The error for a missing end also says which kind of loop it is.
;;
;; It goes through the statements one at a time, also those after a `THEN` or `ELSE`, and counts the open loops in
;; CH: each `FOR` (or `WHILE`) adds one and each `NEXT` (or `WEND`) takes one off. The variables of a `NEXT` are
;; read one by one, since NEXT J,I closes two loops. While it reads one, <CurrentLine> is the `NEXT`'s line, so that
;; an error is reported there.
;;
;; In: CL = the error for a missing end: <ERROR_FOR_WITHOUT_NEXT> or <ERROR_WHILE_WITHOUT_WEND>, BX = the text to
;;     scan from
;; Out: BX = the text at the `NEXT` or `WEND`, or just before the matching variable of a `NEXT` that names several,
;;     LoopEndLine = the number of its line
;; Errors: the one in CL when the program ends first, and the errors of <FindVariable>
;; Also: SCNCNT (GWBAS)
.proc FindLoopEnd
    mov ch, 0                           ; CH counts the loops open
    xchg bx, dx
    mov bx, [CurrentLine]               ; the end may be on this line
    mov [LoopEndLine], bx
    xchg bx, dx

    ;; Also: FORINC (GWBAS)
    OpenLoop:
    inc ch                              ; one more loop open

    ;; Also: FNLOP (GWBAS)
    SkipStatement:
    dec bx

    ;; Also: SCANWF (GWBAS)
    NextCharacter:
    call GetNextCharacter               ; skip to the end of the statement, or to a THEN or ELSE
    je EndOfStatement
    cmp al, '"'                         ; skip a string, whose characters could look like tokens
    jne CheckElse
    ;; Also: QTLOPF (GWBAS)
    SkipQuoted:
    call GetNextCharacter
    or al, al                           ; a colon in it does not end the statement
    je EndOfStatement
    cmp al, '"'                         ; the closing quotation mark?
    jne SkipQuoted
    ;; Also: NTQTSC (GWBAS)
    CheckElse:
    cmp al, TOKEN_ELSE                  ; a statement follows ELSE and THEN
    je CheckKeyword
    cmp al, TOKEN_THEN
    jne NextCharacter

    ;; Also: FORTRM (GWBAS)
    EndOfStatement:
    or al, al                           ; zero: the end of a line
    jne CheckKeyword
    inc bx                              ; a zero link ends the program
    mov al, [bx]
    inc bx
    or al, [bx]                         ; a link of zero
    mov dl, cl                          ; then DL = the error
    jne StartLine
    jmp ReportError
    StartLine:
    inc bx                              ; DX = the next line's number
    mov dx, [bx]
    inc bx
    mov [LoopEndLine], dx

    ;; Also: FNNWST (GWBAS)
    CheckKeyword:
    call GetNextCharacter               ; the statement's keyword
    cmp al, TOKEN_REM                   ; skip a remark, which may hold any characters
    jne CheckData
    push cx
    call RemStatement                   ; to the end of the line
    pop cx
    jmps EndOfStatement
    ;; Also: NTREMR (GWBAS)
    CheckData:
    cmp al, TOKEN_DATA                  ; and DATA
    jne CheckLoop
    push cx
    call DataStatement                  ; to the end of the statement
    pop cx
    jmps EndOfStatement
    ;; Also: NTDATR (GWBAS)
    CheckLoop:
    mov al, cl                          ; scanning for NEXT or for WEND?
    cmp al, ERROR_FOR_WITHOUT_NEXT
    mov al, [bx]
    je CheckForNext
    cmp al, TOKEN_WHILE
    je OpenLoop
    cmp al, TOKEN_WEND
    jne SkipStatement
    dec ch                              ; the last open loop?
    jne SkipStatement

    Done:
    ret

    ;; Also: NXTLOK (GWBAS)
    CheckForNext:
    cmp al, TOKEN_FOR
    je OpenLoop
    cmp al, TOKEN_NEXT
    jne SkipStatement

    ;; Also: DECNXT (GWBAS)
    CloseLoop:
    dec ch                              ; it closes a loop: the last one?
    je Done
    call GetNextCharacter               ; does the NEXT name a variable?
    je EndOfStatement
    xchg bx, dx
    mov bx, [CurrentLine]               ; keep CurrentLine
    push bx
    mov bx, [LoopEndLine]               ; an error in the variable belongs to the NEXT's line
    mov [CurrentLine], bx
    xchg bx, dx
    push cx
    call FindVariable                   ; skip the variable's name
    pop cx
    dec bx
    call GetNextCharacter
    mov dx, EndOfStatement-ROM_BASE
    je RestoreLine                      ; the end of the NEXT: go on scanning
    call CheckCharacter
    .byte ','
    dec bx                              ; another variable, which closes another loop
    mov dx, CloseLoop-ROM_BASE

    ;; Also: TRMNXT (GWBAS)
    RestoreLine:
    pop si
    xchg bx, si
    push si
    mov [CurrentLine], bx               ; BX = the kept CurrentLine
    pop bx
    push dx                             ; go on at DX
    ret
.endproc

;; Copies <OverflowPrint> to <OverflowSaved>, then clears <OverflowPrint>, so a caller can tell whether
;; <ParseNumber> overflowed.
;;
;; Keeps: AL, BX, CX, DX, zero, carry
;; See: <ClearOverflowState>
;; Also: FINOVC (GWBAS)
.proc SaveOverflowState
    lahf
    push ax
    mov al, [OverflowPrint]
    mov [OverflowSaved], al
    pop ax
    sahf
    ; Falls into <ClearOverflowState>.
.endproc

;; Clears <OverflowPrint>, so that every overflow prints its message again.
;;
;; Keeps: AL, BX, CX, DX, zero, carry
;; Also: CLROVC (GWBAS)
.proc ClearOverflowState
    lahf
    push ax
    xor al, al
    mov [OverflowPrint], al
    pop ax
    sahf
    ret
.endproc

;; Compares two strings for the relational operators, and frees them.
;;
;; <FinishRelation> stacks this routine's address, so a return enters it.
;;
;; In: AccumulatorLow = the right string's descriptor, SP = at the left string's descriptor, then the return address
;; Out: AL = 0 if equal, 1 if the left string is less, $FF if greater
;; Errors: `Type mismatch` if the right operand is a number
;; Also: STRCMP (GWBAS)
.proc CompareStringValues
    call FreeStringOperand              ; BX = the right string's descriptor
    mov al, [bx]                        ; AL = its length
    inc bx
    mov cl, [bx]                        ; CX = its text
    inc bx
    mov ch, [bx]
    pop dx                              ; DX = the left string's descriptor
    push cx                             ; keep the right string's text and length
    push ax
    call FreeString                     ; BX = the left string's descriptor
    pop ax
    mov dh, al                          ; DH = the right string's length
    mov dl, [bx]                        ; DL = the left string's length, CX = its text
    inc bx
    mov cl, [bx]
    inc bx
    mov ch, [bx]
    pop bx                              ; BX = the right string's text
    ; Falls into <CompareStringText>.
.endproc

;; Compares two strings a character at a time. If one string starts the other, the shorter is less.
;;
;; In: CX, DL = the left string's text and length, BX, DH = the right string's
;; Out: AL = 0 if equal, 1 if the left string is less, $FF if greater
;; Also: CSLOOP (GWBAS)
.proc CompareStringText
    mov al, dl
    or al, dh
    jne CompareLengths
    Done:
    ret                                 ; both ended: equal
    CompareLengths:
    mov al, dh
    sub al, 1                           ; AL = $FF and carry if the right string ended
    jb Done
    xor al, al
    cmp al, dl                          ; no carry if the left string ended
    inc al                              ; then AL = 1, carry as it was
    jae Done
    dec dh
    dec dl
    mov si, cx
    lodsb
    inc cx
    cmp al, [bx]
    lahf
    inc bx
    sahf
    je CompareStringText
    cmc                                 ; carry if the left string is greater
    jmp SignOfCarry                     ; AL = $FF with carry, else 1
.endproc
