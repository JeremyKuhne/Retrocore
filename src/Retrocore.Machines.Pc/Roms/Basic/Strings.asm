; retrocore: style=strict

;; The string functions, `INSTR`, the `MID$` statement and string space: temporaries, allocation and garbage
;; collection.
;;
;; A string is three bytes, its descriptor: the length and the address of the text. The text is in string space, in
;; the program, or in a file's buffer. An expression's strings have their descriptors in <StringTemporaries>.

;; Returns `OCT$`: the number in octal, as a string.
;;
;; In: FAC = the number
;; Out: AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
;; Errors: `Type mismatch` for a string, `Out of string space`, `String formula too complex`, `Overflow` outside
;;     -32768 to 65535
.proc OctFunction
    call FormatOctal                    ; BX = the digits, ending in a zero
    jmps ReturnNumberText
.endproc

;; Returns `HEX$`: the number in hexadecimal, as a string.
;;
;; In: FAC = the number
;; Out: AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
;; Errors: `Type mismatch` for a string, `Out of string space`, `String formula too complex`, `Overflow` outside
;;     -32768 to 65535
.proc HexFunction
    call FormatHex                      ; BX = the digits, ending in a zero
    jmps ReturnNumberText
.endproc

;; Returns `STR$`: the number as `PRINT` writes it, as a string. A positive number starts with a space.
;;
;; In: FAC = the number, ValueType = its type
;; Out: AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
;; Errors: `Out of string space`, `String formula too complex`
.proc StrFunction
    call FormatNumber                   ; BX = the text, ending in a zero
    ; Falls into <ReturnNumberText>.
.endproc

;; Returns the number's text at BX as a string in string space, for the functions above.
;;
;; In: BX = the text, ending in a zero
.proc ReturnNumberText
    call ScanString                     ; describe the text as a string
    call FreeAccumulatorString          ; BX = its descriptor, already free again
    mov cx, ReturnNewString-ROM_BASE    ; where CopyString returns: it makes the copy the result
    push cx
    ; Falls into <CopyString>.
.endproc

;; Copies the string whose descriptor BX points at into new string space.
;;
;; In: BX = the descriptor
;; Out: DX = <NewDescriptor>, which describes the copy
;; Errors: `Out of string space`
;; Also: STRCPY (GWBAS)
.proc CopyString
    mov al, [bx]                        ; AL = the length
    inc bx
    push bx
    call ReserveSpace                   ; DX = space for the copy
    pop bx
    mov cl, [bx]                        ; CX = the original's characters
    inc bx
    mov ch, [bx]
    call SetNewDescriptor               ; BX = NewDescriptor, for the copy
    push bx
    mov bl, al                          ; BL = the number of characters
    call CopyTextBytes
    pop dx                              ; DX = NewDescriptor
    ret
.endproc

;; Makes room for a one-character string, for `CHR$` and `INKEY$`.
;;
;; Out: AL = 1, DX = the string's space, BX = <NewDescriptor>, which describes it
;; Errors: `Out of string space`
;; Also: STRIN1 (GWBAS)
.proc ReserveOneCharacter
    mov al, 1
    ; Falls into <ReserveString>.
.endproc

;; Takes AL bytes of string space and describes them in <NewDescriptor>.
;;
;; In: AL = the length
;; Out: DX = the space, BX = <NewDescriptor>, which describes it, AL = the length
;; Errors: `Out of string space`
;; Also: STRINI (GWBAS)
.proc ReserveString
    call ReserveSpace
    ; Falls into <SetNewDescriptor>.
.endproc

;; Stores the length in AL and the address in DX as the descriptor in <NewDescriptor>.
;;
;; In: AL = the length, DX = the string's address
;; Out: BX = <NewDescriptor>
;; Keeps: AL, CX, DX
;; Also: STRAD2 (GWBAS)
.proc SetNewDescriptor
    mov bx, NewDescriptor
    push bx
    mov [bx], al                        ; the length
    inc bx
    mov [bx], dx                        ; the address
    pop bx

    Done:
    ret
.endproc

;; Makes the text at BX, up to a zero or a quotation mark, a temporary string.
;;
;; The temporary describes the text where it is; nothing is copied to string space.
;;
;; In: BX = the text
;; Out: BX = the text after the string, AL = the character there, AccumulatorLow = the temporary's descriptor,
;;     ValueType = 3 (a string)
;; Errors: `String formula too complex`
;; See: <ScanToDelimiters>
;; Also: STRLIT (GWBAS)
.proc ScanString
    dec bx
    ; Falls into <ScanQuotedString>.
.endproc

;; Makes the text after BX, up to a zero or a quotation mark, a temporary string.
;;
;; In: BX = the text, less one, as at an opening quotation mark
;; Out: BX = the text after the string, AL = the character there, AccumulatorLow = the temporary's descriptor,
;;     ValueType = 3 (a string)
;; Errors: `String formula too complex`
;; See: <ScanToDelimiters>
;; Also: STRLTI (GWBAS)
.proc ScanQuotedString
    mov ch, '"'                         ; ends at a quotation mark
    ; Falls into <ScanToDelimiter>.
.endproc

;; Makes the text after BX, up to a zero or the character in CH, a temporary string.
;;
;; In: BX = the text, less one, CH = the character that ends it
;; Out: BX = the text after the string, AL = the character there, AccumulatorLow = the temporary's descriptor,
;;     ValueType = 3 (a string)
;; Errors: `String formula too complex`
;; See: <ScanToDelimiters>
;; Also: STRLT3 (GWBAS)
.proc ScanToDelimiter
    mov dh, ch                          ; and only that
    ; Falls into <ScanToDelimiters>.
.endproc

;; Makes the text after BX, up to a zero or one of the characters in CH and DH, a temporary string.
;;
;; A quotation mark at the end is skipped, and the spaces after it. If CH is a comma, as for the unquoted strings of
;; `INPUT` and `READ`, the string loses the spaces at its end.
;;
;; In: BX = the text, less one, CH, DH = the characters that end it
;; Out: BX = the text after the string, AL = the character there, AccumulatorLow = the temporary's descriptor,
;;     ValueType = 3 (a string)
;; Errors: `String formula too complex`
;; Also: STRLT2 (GWBAS)
.proc ScanToDelimiters
    push bx                             ; the start, less one
    mov cl, $FF                         ; CL counts the characters, from -1

    ;; Also: STRGET (GWBAS)
    NextCharacter:
    inc bx
    mov al, [bx]
    inc cl
    or al, al
    je Ended
    cmp al, dh
    je Ended
    cmp al, ch
    jne NextCharacter

    ;; Also: STRFIN (GWBAS)
    Ended:
    cmp al, '"'                         ; skip a closing quotation mark
    jne HaveEnd
    call GetNextCharacter
    HaveEnd:
    push bx                             ; the text after the string
    mov al, ch
    cmp al, ','                         ; an unquoted string, ending at a comma?
    jne HaveLength
    inc cl                              ; for the DEC that comes first

    ;; Also: LPTRLS (GWBAS)
    DropSpace:
    dec cl                              ; drop its trailing spaces
    je HaveLength                       ; but not past its start
    dec bx
    mov al, [bx]
    cmp al, ' '
    je DropSpace

    ;; Also: NTTRLS (GWBAS)
    HaveLength:
    pop bx
    pop si                              ; stack the text after the string, BX = the start less one
    xchg bx, si
    push si
    inc bx
    xchg bx, dx                         ; DX = the string's address
    mov al, cl                          ; AL = its length
    call SetNewDescriptor
    ; Falls into <MakeTemporary>.
.endproc

;; Copies the descriptor in <NewDescriptor> to the next free temporary and makes it the result, a string.
;;
;; It is jumped to, not called, with the text pointer pushed on the stack. It pops that and returns to the address
;; under it.
;;
;; In: SP = at the text pointer, then the return address
;; Out: BX = the text pointer, AL = the character there, AccumulatorLow = the temporary's descriptor, ValueType = 3
;;     (a string)
;; Errors: `String formula too complex`, when the ten temporaries are all in use
;; Also: PUTNEW (GWBAS)
.proc MakeTemporary
    mov dx, NewDescriptor
    .byte $B0                           ; MOV AL,NN: skips the next instruction
    ; Falls into <MakeTemporaryFrom>.
.endproc

;; Copies the descriptor at DX to the next free temporary and makes it the result, a string.
;;
;; In: DX = the descriptor
;; Out: BX = the descriptor, AL = its first byte, AccumulatorLow = the temporary's descriptor, ValueType = 3 (a
;;     string)
;; Errors: `String formula too complex`, when the ten temporaries are all in use
;; Also: PUTTMP (GWBAS)
.proc MakeTemporaryFrom
    push dx                             ; popped as BX. MakeTemporary has the text pointer there
    mov bx, [NextTemporary]             ; BX = the next free temporary
    mov [AccumulatorLow], bx            ; AccumulatorLow points at it
    mov al, 3                           ; a string
    mov [ValueType], al
    call CopyNumber                     ; copy the descriptor there, BX = past it
    mov dx, NewDescriptor+3             ; if the copy went into NewDescriptor itself, no temporary was free
    cmp bx, dx
    mov [NextTemporary], bx
    pop bx
    mov al, [bx]
    jne SetNewDescriptor::Done
    mov dx, ERROR_STRING_FORMULA_TOO_COMPLEX
    jmp ReportError
.endproc

;; Prints the text in BASIC's data after BX, up to a zero or a quotation mark.
;;
;; In: BX = the text, less one
;; See: <PrintDataText>
;; Also: STROUI (GWBAS)
.proc PrintTextAfter
    inc bx
    ; Falls into <PrintDataText>.
.endproc

;; Prints the text at BX in BASIC's data, up to a zero or a quotation mark. <PrintText> prints text in the ROM.
;;
;; In: BX = the text
;; Errors: `String formula too complex`
;; Also: DSOUT (GWBAS)
.proc PrintDataText
    call ScanString
    ; Falls into <PrintStringValue>.
.endproc

;; Prints the string in the FAC, and frees it if it is the last temporary.
;;
;; In: AccumulatorLow = the descriptor
;; Also: STRPRT (GWBAS)
.proc PrintStringValue
    call FreeAccumulatorString          ; BX = the descriptor
    call LoadThreeBytes                 ; DH = the length, CX = the characters
    inc dh                              ; for the DEC that tests for none

    ;; Also: STRPR2 (GWBAS)
    NextCharacter:
    dec dh
    je SetNewDescriptor::Done
    mov si, cx
    lodsb
    call PrintCharacter
    cmp al, $0D                         ; after a carriage return, the column is 0
    jne NextPlace
    call ResetColumn
    NextPlace:
    inc cx
    jmps NextCharacter
.endproc

;; Takes AL bytes of string space, below <StringsBottom>. If they don't fit, it collects garbage and tries again.
;;
;; <ReserveSpace::Retry> tries again after collecting, with the length and the flags on the stack.
;;
;; In: AL = the length
;; Out: DX = the space, AL = the length
;; Errors: `Out of string space` if they don't fit after collecting either
;; Uses: AX, BX, CX, SI, DI
;; Also: GETSPA (GWBAS)
.proc ReserveSpace
    or al, al                           ; zero clear: not collected yet. A length of 0 always fits
    jmps TakeSpace

    ;; Also: TRYGI2 (GWBAS)
    Retry:
    pop ax
    sahf

    ;; Also: TRYGI3 (GWBAS)
    TakeSpace:
    lahf
    push ax                             ; the length and the collected flag
    mov bx, [ArraysEnd]                 ; DX = the end of the arrays
    xchg bx, dx
    mov bx, [StringsBottom]
    not al                              ; CX = -length-1
    mov cl, al
    mov ch, $FF
    add bx, cx
    inc bx                              ; BX = StringsBottom - length
    cmp bx, dx
    jb CollectOrFail                    ; below the arrays' end: no room
    mov [StringsBottom], bx
    inc bx
    xchg bx, dx                         ; DX = the space, just above the new StringsBottom
    pop ax
    sahf
    ret
.endproc

;; Pops a word and returns. <ExpandReservedWord> uses it to drop a pushed pointer.
;;
;; Out: AL, AH = the word's high and low bytes, and the flags from its low byte
;; Also: PPSWRT (GWBAS)
.proc PopAxAndReturn
    pop ax
    xchg al, ah
    sahf
    ret
.endproc

;; Collects garbage for <ReserveSpace>, or gives `Out of string space` if it already has.
;;
;; In: SP = at the length and <ReserveSpace>'s flags
;; Errors: `Out of string space`
;; Also: GARBAG (GWBAS)
.proc CollectOrFail
    pop ax
    sahf
    mov dx, ERROR_OUT_OF_STRING_SPACE
    jne Collect
    jmp ReportError                     ; zero: collected already
    Collect:
    cmp al, al                          ; zero: collected now
    lahf
    push ax
    mov cx, ReserveSpace::Retry-ROM_BASE ; where CollectGarbage returns, to try again
    push cx
    ; Falls into <CollectGarbage>.
.endproc

;; Compacts string space: moves every string in use up to <StringsTop>, so that all the free space is below
;; <StringsBottom>.
;;
;; Each pass looks for the highest string that has not been moved: through the temporaries, the simple variables,
;; the parameter blocks of user functions, and the string arrays. <CheckDescriptor> keeps the best so far on the
;; stack. <MoveHighestString> moves it up and starts the next pass. Strings below <ArraysEnd>, in the program or a
;; file's buffer, stay where they are. The pass that finds none ends the collection. Every string in use takes a
;; pass over all the descriptors, so the time grows with the square of their number.
;;
;; Out: StringsBottom = just below the lowest string in use
;; Uses: AX, BX, CX, DX, SI, DI, GarbageParameterBlock, SearchLimit, GarbageArrayEnd
;; Also: GARBA2 (GWBAS)
.proc CollectGarbage
    mov bx, [StringsTop]                ; no string has been moved up yet

    ;; Also: FNDVAR (GWBAS)
    NextPass:
    mov [StringsBottom], bx
    mov bx, 0                           ; the best string's descriptor: none yet
    push bx
    mov bx, [ArraysEnd]                 ; and its address, below any string to move
    push bx
    mov bx, StringTemporaries

    ;; Also: TVAR (GWBAS)
    CheckTemporary:
    mov dx, [NextTemporary]
    cmp bx, dx
    mov cx, CheckTemporary-ROM_BASE     ; CheckDescriptor returns there
    je CheckVariables
    jmp CheckAndContinue
    CheckVariables:
    mov bx, ParameterChain              ; the chain of parameter blocks starts there
    mov [GarbageParameterBlock], bx
    mov bx, [ArraysStart]               ; the simple variables end at the arrays
    mov [SearchLimit], bx
    mov bx, [VariablesStart]

    ;; Also: SVAR (GWBAS)
    CheckVariable:
    ; Look at the simple variables, and later at each parameter block, whose variables look the same.
    mov dx, [SearchLimit]
    cmp bx, dx
    je NextBlock
    mov al, [bx]                        ; AL = the type, which is the value's length
    inc bx                              ; skip the type and the name's two characters
    inc bx
    inc bx
    push ax
    call SkipCountedName                ; skip the name's further characters
    pop ax
    cmp al, 3
    jne SkipValue
    call CheckDescriptor
    xor al, al                          ; CheckDescriptor has passed the descriptor already

    ;; Also: SKPVAR (GWBAS)
    SkipValue:
    mov dl, al
    mov dh, 0
    add bx, dx
    jmps CheckVariable

    ;; Also: ARYVAR (GWBAS)
    NextBlock:
    mov bx, [GarbageParameterBlock]     ; the current block starts with a link to the next
    mov dx, [bx]
    or dx, dx                           ; zero: there is none
    mov bx, [ArraysStart]
    je NextArray
    xchg bx, dx                         ; the block becomes the current one
    mov [GarbageParameterBlock], bx
    inc bx                              ; skip the link
    inc bx
    mov dx, [bx]                        ; DX = the length of the block's variables
    inc bx
    inc bx
    xchg bx, dx
    add bx, dx                          ; BX = their end
    mov [SearchLimit], bx
    xchg bx, dx                         ; BX = their start
    jmps CheckVariable

    ;; Also: ARYVA2 (GWBAS)
    SkipArray:
    pop cx                              ; drop the pointer to the dimensions

    ;; Also: ARYVA4 (GWBAS)
    NextArray:
    mov dx, [ArraysEnd]
    cmp bx, dx
    jne CheckArray
    jmp MoveHighestString               ; all checked
    CheckArray:
    mov al, [bx]                        ; AL = the type
    inc bx
    push ax
    inc bx                              ; skip the name
    inc bx
    call SkipCountedName                ; and its further characters
    mov cl, [bx]                        ; CX = the array's length
    inc bx
    mov ch, [bx]
    inc bx
    pop ax
    push bx                             ; the dimensions
    add bx, cx                          ; BX = the next array
    cmp al, 3                           ; an array of strings?
    jne SkipArray
    mov [GarbageArrayEnd], bx           ; the array's end
    pop bx
    mov cl, [bx]                        ; skip the number of dimensions, and two bytes for each
    mov ch, 0
    add bx, cx
    add bx, cx
    inc bx

    ;; Also: ARYSTR (GWBAS)
    NextElement:
    xchg bx, dx
    mov bx, [GarbageArrayEnd]
    xchg bx, dx
    cmp bx, dx
    je NextArray
    mov cx, NextElement-ROM_BASE        ; CheckDescriptor returns there

    ;; Also: DVAR2 (GWBAS)
    CheckAndContinue:
    push cx
    ; Falls into <CheckDescriptor>.
.endproc

;; Checks the string descriptor at BX during garbage collection, and keeps it if its string is the highest yet.
;;
;; A string above <StringsBottom> has been moved already, and one with no characters has no space.
;;
;; In: BX = the descriptor, SP = at the return address, then the best string's address so far, then the end of its
;;     descriptor
;; Out: BX = past the descriptor, SP = at the best string, this one or the old
;; Also: DVARS (GWBAS), DVAR (GWBAS)
.proc CheckDescriptor
    xor al, al
    or al, [bx]                         ; AL = the length
    lahf
    inc bx
    sahf
    mov dl, [bx]                        ; DX = the string's address
    lahf
    inc bx
    sahf
    mov dh, [bx]
    lahf
    inc bx
    sahf
    jne CompareAddress
    Return:
    ret                                 ; an empty string
    CompareAddress:
    mov cx, bx                          ; CX = past the descriptor
    mov bx, [StringsBottom]
    cmp bx, dx
    mov bx, cx
    jb Return                           ; moved already
    pop bx                              ; the return address
    pop si                              ; BX = the best address so far
    xchg bx, si
    push si
    cmp bx, dx
    pop si                              ; put it back, and the return address
    xchg bx, si
    push si
    push bx
    mov bx, cx
    jae Return                          ; not higher
    pop cx                              ; the return address
    pop ax                              ; drop the old best
    pop ax
    push bx                             ; the descriptor's end
    push dx                             ; and its string, the new best
    push cx

    Done:
    ret
.endproc

;; Ends a pass of garbage collection: moves the highest string found up to <StringsBottom>, then starts the next
;; pass.
;;
;; If the pass found no string, it returns to the caller of <CollectGarbage>.
;;
;; In: SP = at the highest string's address, then the end of its descriptor (zero if none was found)
;; Also: GRBPAS (GWBAS)
.proc MoveHighestString
    pop dx
    pop bx                              ; BX = the end of its descriptor
    or bx, bx
    je CheckDescriptor::Done            ; none: the collection is done
    dec bx
    mov ch, [bx]                        ; CX = the string's address
    dec bx
    mov cl, [bx]
    push bx                             ; where the address goes back
    dec bx
    mov bl, [bx]                        ; BX = the length
    mov bh, 0
    add bx, cx
    mov dh, ch                          ; DX = the string's start
    mov dl, cl
    dec bx
    mov cx, bx                          ; CX = the string's last byte
    mov bx, [StringsBottom]
    call CopyBlockUp                    ; move it up to end at StringsBottom, CX = its new start
    pop bx
    mov [bx], cl                        ; the descriptor's new address
    inc bx
    mov [bx], ch
    mov bx, cx                          ; StringsBottom goes below it
    dec bx
    jmp CollectGarbage::NextPass
.endproc

;; Joins the string in the FAC and the string operand after the + at BX, for the evaluator.
;;
;; The result is built in <NewDescriptor> and made a temporary by <MakeTemporary>, which returns into the evaluator
;; at <ContinueExpression>.
;;
;; In: AccumulatorLow = the first string's descriptor, BX = the text at the +, CH = the pending operator's
;;     precedence
;; Out: AccumulatorLow = the joined string's descriptor
;; Errors: `String too long` past 255 characters, `Type mismatch`, `String formula too complex`,
;;     `Out of string space`
;; Also: CAT (GWBAS)
.proc JoinStrings
    push cx                             ; the pending precedence, for the evaluator
    push bx
    mov bx, [AccumulatorLow]
    pop si                              ; stack the first string's descriptor, BX = the text
    xchg bx, si
    push si
    call EvaluateOperand                ; the second operand
    pop si                              ; stack the text, BX = the first's descriptor
    xchg bx, si
    push si
    call CheckString                    ; the second must be a string
    mov al, [bx]
    push bx
    mov bx, [AccumulatorLow]            ; the second's descriptor
    push bx
    add al, [bx]                        ; AL = the two lengths
    mov dx, ERROR_STRING_TOO_LONG       ; carry: too long
    jae LengthsFit
    jmp ReportError
    LengthsFit:
    call ReserveString                  ; while both strings are still in use
    pop dx                              ; the second's descriptor
    call FreeString
    pop si                              ; stack it again, BX = the first's
    xchg bx, si
    push si
    call FreeStringAtBx
    push bx
    mov bx, [DescriptorText]            ; DX = the new space
    xchg bx, dx
    call CopyStackedString              ; the first string
    call CopyStackedString              ; and the second after it
    mov bx, ContinueExpression-ROM_BASE ; MakeTemporary returns into the evaluator
    pop si                              ; stack it under the text pointer
    xchg bx, si
    push si
    push bx
    jmp MakeTemporary
.endproc

;; Copies the string whose descriptor is on the stack, under the return address, to DX. The descriptor is popped.
;;
;; In: DX = where it goes, SP = at the return address, then the descriptor
;; Out: DX = past the copy
;; Uses: AX, BX, CX, SI, DI
;; Also: MOVINS (GWBAS)
.proc CopyStackedString
    pop bx                              ; the return address
    pop si                              ; stack it again, BX = the descriptor
    xchg bx, si
    push si
    mov al, [bx]
    inc bx
    mov cl, [bx]                        ; CX = its characters
    inc bx
    mov ch, [bx]
    mov bl, al
    ; Falls into <CopyTextBytes>.
.endproc

;; Copies BL bytes from CX to DX.
;;
;; In: CX = from, DX = to, BL = the count
;; Out: CX, DX = past the bytes, BL = 0
;; Uses: AX, SI, DI
;; Keeps: BH
;; Also: MOVSTR (GWBAS)
.proc CopyTextBytes
    inc bl                              ; for the DEC that tests for none

    ;; Also: MOVLP (GWBAS)
    NextByte:
    dec bl
    jne CopyByte

    Done:
    ret

    CopyByte:
    mov si, cx
    lodsb
    mov di, dx
    stosb
    inc cx
    inc dx
    jmps NextByte
.endproc

;; Checks that the FAC holds a string and frees it if it is the last temporary.
;;
;; In: AccumulatorLow = the descriptor, ValueType = the value's type
;; Out: BX = the descriptor
;; Errors: `Type mismatch` for a number
;; See: <FreeString>
;; Also: FRESTR (GWBAS)
.proc FreeStringOperand
    call CheckString
    ; Falls into <FreeAccumulatorString>.
.endproc

;; Frees the string in the FAC if it is the last temporary.
;;
;; In: AccumulatorLow = the descriptor
;; Out: BX = the descriptor
;; See: <FreeString>
;; Also: FREFAC (GWBAS)
.proc FreeAccumulatorString
    mov bx, [AccumulatorLow]
    ; Falls into <FreeStringAtBx>.
.endproc

;; Frees the string whose descriptor BX points at, if it is the last temporary.
;;
;; In: BX = the descriptor
;; Out: BX = the descriptor
;; See: <FreeString>
;; Also: FRETM2 (GWBAS)
.proc FreeStringAtBx
    xchg bx, dx
    ; Falls into <FreeString>.
.endproc

;; Frees the string whose descriptor DX points at if it is the last temporary, and its space if it is the lowest in
;; string space.
;;
;; The descriptor and the text stay as they are, so the caller can use them until it takes more string space or a
;; temporary.
;;
;; In: DX = the descriptor
;; Out: BX = the descriptor
;; Also: FRETMP (GWBAS)
.proc FreeString
    call FreeTemporary
    xchg bx, dx                         ; BX = the descriptor
    jne CopyTextBytes::Done             ; not the last temporary: it stays
    push dx                             ; the descriptor, the same as BX here
    mov dh, ch                          ; DX = the string's address, less one
    mov dl, cl
    dec dx
    mov cl, [bx]                        ; CL = its length
    mov bx, [StringsBottom]
    cmp bx, dx                          ; is it just above StringsBottom?
    jne NotLowest
    xor al, al
    mov ch, al                          ; CX = the length
    add bx, cx
    mov [StringsBottom], bx             ; give its space back

    ;; Also: NOTLST (GWBAS)
    NotLowest:
    pop bx

    Done:
    ret
.endproc

;; Frees the last temporary descriptor if DX points at it.
;;
;; In: DX = the descriptor
;; Out: zero = set if it was the last temporary and is now free, BX = the last temporary, CX = the address of its
;;     string
;; Keeps: DX
;; Also: FRETMS (GWBAS)
.proc FreeTemporary
    int $EE                             ; a hook for Disk and Advanced BASIC
    mov bx, [NextTemporary]
    dec bx
    mov ch, [bx]                        ; CX = the last temporary's address
    dec bx
    mov cl, [bx]
    dec bx
    cmp bx, dx                          ; BX = the last temporary
    jne FreeString::Done
    mov [NextTemporary], bx
    ret
.endproc

;; Returns `LEN`: the length of the string argument.
;;
;; In: AccumulatorLow = the argument's descriptor
;; Out: AccumulatorLow = the length, an integer
;; Errors: `Type mismatch` for a number
;; Also: LEN (GWBAS)
.proc LenFunction
    mov cx, ReturnByte-ROM_BASE         ; the result, from AL
    push cx
    ; Falls into <FreeAndGetLength>.
.endproc

;; Frees the string argument and gets its length.
;;
;; In: AccumulatorLow = the descriptor
;; Out: AL = the length, zero = set for an empty string, DH = 0, BX = the descriptor
;; Errors: `Type mismatch` for a number
;; Also: LEN1 (GWBAS)
.proc FreeAndGetLength
    call FreeStringOperand
    xor al, al
    mov dh, al                          ; DH = 0, for VAL's DX = the length
    mov al, [bx]
    or al, al
    ret
.endproc

;; Returns `ASC`: the code of the string argument's first character.
;;
;; In: AccumulatorLow = the argument's descriptor
;; Out: AccumulatorLow = the code, an integer
;; Errors: `Illegal function call` for an empty string, `Type mismatch` for a number
;; Also: ASC (GWBAS)
.proc AscFunction
    mov cx, ReturnByte-ROM_BASE         ; the result, from AL
    push cx
    ; Falls into <GetFirstCharacter>.
.endproc

;; Gets the first character of the string argument, and frees the string.
;;
;; In: AccumulatorLow = the descriptor
;; Out: AL = the character, DX = the string's text, BX = the descriptor's address field
;; Errors: `Illegal function call` for an empty string, `Type mismatch` for a number
;; Also: ASC2 (GWBAS)
.proc GetFirstCharacter
    call FreeAndGetLength
    jne TakeCharacter
    jmp IllegalFunctionCall             ; an empty string
    TakeCharacter:
    inc bx
    mov dx, [bx]
    mov si, dx
    lodsb
    ret
.endproc

;; Returns `CHR$`: the character with the code in the FAC, as a string.
;;
;; In: FAC = the code
;; Out: AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
;; Errors: `Illegal function call` outside 0 to 255, `Type mismatch` for a string, `Out of string space`,
;;     `String formula too complex`
.proc ChrFunction
    call ReserveOneCharacter
    call ConvertToByte                  ; DL = the code
    ; Falls into <ReturnOneCharacter>.
.endproc

;; Stores the character in DL in the string of <ReserveOneCharacter> and returns the string as a function's value.
;;
;; It drops its return address, as <ReturnNewString> does.
;;
;; In: DL = the character, SP = at the return address, then the text pointer
;; Out: BX = the text pointer, AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
.proc ReturnOneCharacter
    mov bx, [DescriptorText]            ; the string's space
    mov [bx], dl
    ; Falls into <ReturnNewString>.
.endproc

;; Returns the string in <NewDescriptor> as a function's value, through <MakeTemporary>.
;;
;; It returns to the caller's caller, with the text pointer that the caller kept on the stack.
;;
;; In: SP = at the return address, then the text pointer
;; Out: BX = the text pointer, AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
;; Also: FINBCK (GWBAS)
.proc ReturnNewString
    pop cx                              ; drop the return address: MakeTemporary pops the text pointer
    jmp MakeTemporary
.endproc

;; Returns `STRING$`(count, character): a string of one character, given by its code or as the first one of a
;; string.
;;
;; In: BX = the text, at the `STRING$` token
;; Out: BX = the text after the ")", AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
;; Errors: `Illegal function call` for a count or code outside 0 to 255 or an empty string, `Syntax error`,
;;     `Out of string space`, `String formula too complex`
.proc StringFunction
    call GetNextCharacter               ; skip the token
    call CheckCharacter
    .byte '('
    call EvaluateByte                   ; DL = the count
    push dx
    call CheckCharacter
    .byte ','
    call EvaluateExpression             ; the character
    call CheckCharacter
    .byte ')'
    pop si                              ; stack the text pointer, with the count over it
    xchg bx, si
    push si
    push bx
    call TestValueType                  ; zero = a string
    je FromString
    call ConvertToByte                  ; AL = the code
    jmps HaveCharacter

    ;; Also: STRSTR (GWBAS)
    FromString:
    call GetFirstCharacter              ; AL = the string's first character

    ;; Also: CALSPA (GWBAS)
    HaveCharacter:
    pop dx                              ; DL = the count
    call SpaceFunction::Fill            ; it does not return here
    ; Falls into <SpaceFunction>.
.endproc

;; Returns `SPACE$`: a string of spaces.
;;
;; <SpaceFunction::Fill> makes a string of DL characters like the one in AL. It drops its return address, as
;; <ReturnNewString> does.
;;
;; In: FAC = the count
;; Out: AccumulatorLow = the string's descriptor, ValueType = 3 (a string)
;; Errors: `Illegal function call` outside 0 to 255, `Type mismatch` for a string, `Out of string space`,
;;     `String formula too complex`
.proc SpaceFunction
    call ConvertToByte                  ; DL = the count
    mov al, ' '

    ;; Also: SPACE2 (GWBAS)
    Fill:
    push ax                             ; the character
    mov al, dl
    call ReserveString                  ; a string of DL characters
    mov ch, al                          ; CH = the count
    pop ax
    inc ch                              ; none?
    dec ch
    je ReturnNewString
    mov bx, [DescriptorText]            ; the string's space
    ;; Also: SPLP$ (GWBAS)
    NextPlace:
    mov [bx], al
    inc bx
    dec ch
    jne NextPlace
    jmps ReturnNewString
.endproc

;; Returns `LEFT$`(string, count): the first characters of a string.
;;
;; <LeftFunction::FromOffset> takes CH characters from offset AL, with the text pointer in BX and the descriptor on
;; the stack.
;;
;; In: DX = the text after the count, SP = at the count, then the string's descriptor, then the return address
;; Out: BX = the text after the ")", AccumulatorLow = the result's descriptor, ValueType = 3 (a string)
;; Errors: `Syntax error` without the ")", `Out of string space`, `String formula too complex`
.proc LeftFunction
    call ReadLeftRightArguments
    xor al, al                          ; from the first character

    ;; Also: LEFT3 (GWBAS)
    FromOffset:
    pop si                              ; stack the text pointer, BX = the descriptor
    xchg bx, si
    push si
    mov cl, al                          ; CL = the offset
    .byte $B0                           ; MOV AL,NN: skips the next instruction
    ; Falls into <TakeSubstring>.
.endproc

;; Makes a temporary of CH characters, or fewer, from offset CL of the string whose descriptor BX points at, and
;; frees the string.
;;
;; <TakeSubstring::HaveText> returns the word on the stack in BX, such as a text pointer.
;;
;; In: BX = the descriptor, CH = the count, CL = the offset of the first character
;; Out: BX = the descriptor, AccumulatorLow = the result's descriptor, ValueType = 3 (a string)
;; Errors: `Out of string space`, `String formula too complex`
;; Also: LEFTUS (GWBAS)
.proc TakeSubstring
    push bx                             ; returned in BX

    ;; Also: LEFT2 (GWBAS)
    HaveText:
    push bx                             ; the descriptor, for FreeString
    mov al, [bx]                        ; AL = the length
    cmp al, ch
    jb WholeString                      ; shorter than the count
    mov al, ch                          ; AL = the count
    .byte $BA                           ; MOV DX,NN: skips the next instruction

    ;; Also: ALLSTR (GWBAS)
    WholeString:
    mov cl, 0                           ; all of it, from the start
    push cx
    call ReserveSpace                   ; DX = the space for AL characters
    pop cx
    pop bx
    push bx
    inc bx
    mov ch, [bx]                        ; BX = the string's text
    inc bx
    mov bh, [bx]
    mov bl, ch
    mov ch, 0
    add bx, cx                          ; from the offset
    mov cx, bx                          ; CX = where to copy from
    call SetNewDescriptor               ; NewDescriptor = the result
    mov bl, al
    call CopyTextBytes
    pop dx                              ; the string's descriptor
    call FreeString
    jmp MakeTemporary
.endproc

;; Returns `RIGHT$`(string, count): the last characters of a string.
;;
;; In: DX = the text after the count, SP = at the count, then the string's descriptor, then the return address
;; Out: BX = the text after the ")", AccumulatorLow = the result's descriptor, ValueType = 3 (a string)
;; Errors: `Syntax error` without the ")", `Out of string space`, `String formula too complex`
.proc RightFunction
    call ReadLeftRightArguments
    pop dx                              ; DX = the descriptor
    push dx
    mov si, dx
    lodsb                               ; AL = the length
    sub al, ch                          ; the offset. It is not used if the count is higher than the length
    jmps LeftFunction::FromOffset
.endproc

;; Returns `MID$`(string, start[, count]): characters from the middle of a string.
;;
;; In: DX = the text after the start, SP = at the start, then the string's descriptor, then the return address
;; Out: BX = the text after the ")", AccumulatorLow = the result's descriptor, ValueType = 3 (a string)
;; Errors: `Illegal function call` for a start of 0 or a count outside 0 to 255, `Syntax error`,
;;     `Out of string space`, `String formula too complex`
.proc MidFunction
    xchg bx, dx                         ; BX = the text
    mov al, [bx]
    call TakeCount                      ; CH = the start
    inc ch
    dec ch
    jne HaveStart
    jmp IllegalFunctionCall             ; a start of 0
    HaveStart:
    push cx
    call ReadMidCount                   ; DL = the count
    pop ax                              ; AL = the start
    xchg al, ah
    sahf
    pop si                              ; stack the text pointer, BX = the descriptor
    xchg bx, si
    push si
    mov cx, TakeSubstring::HaveText-ROM_BASE ; where the returns below go
    push cx
    dec al                              ; the offset
    cmp al, [bx]
    mov ch, 0
    jb InRange
    Return:
    ret                                 ; the start is past the end: no characters
    InRange:
    mov cl, al
    mov al, [bx]
    sub al, cl                          ; AL = the characters from the offset
    cmp al, dl
    mov ch, al                          ; fewer than the count: all of them
    jb Return
    mov ch, dl
    ret
.endproc

;; Returns `VAL`: the number that the string argument starts with.
;;
;; A zero is put after the string for the number reader, and then the byte it replaced is put back.
;;
;; In: AccumulatorLow = the argument's descriptor
;; Out: AccumulatorLow = the number, 0 for an empty string, ValueType = its type
;; Errors: `Type mismatch` for a number
;; Also: VAL (GWBAS)
.proc ValFunction
    call FreeAndGetLength
    jne HaveText
    jmp ReturnByte                      ; an empty string is 0
    HaveText:
    mov dl, al                          ; DX = the length
    inc bx
    mov bx, [bx]                        ; BX = the string's text
    push bx
    add bx, dx                          ; the byte after it
    mov ch, [bx]                        ; keep that byte
    mov [bx], dh                        ; a zero ends the number
    pop si                              ; stack its address, BX = the text
    xchg bx, si
    push si
    push cx
    dec bx
    call GetNextCharacter               ; skip leading spaces
    call ParseDouble                    ; read the number
    pop cx
    pop bx
    mov [bx], ch                        ; the byte back
    ret
.endproc

;; Checks the ")" of `LEFT$` and `RIGHT$` and takes the count from the stack.
;;
;; In: DX = the text, SP = at the return address, then the count (in the low byte)
;; Out: BX = the text after the ")", CH = the count, DX = the word the count was in
;; Errors: `Syntax error` without the ")"
;; Also: PREAM (GWBAS)
.proc ReadLeftRightArguments
    xchg bx, dx
    call CheckCharacter
    .byte ')'
    ; Falls into <TakeCount>.
.endproc

;; Takes a byte argument from the stack, from under the return address.
;;
;; In: SP = at the return address, then the argument (in the low byte)
;; Out: CH = the argument, DX = the word it was in
;; Keeps: AL, BX
;; Also: PREAM2 (GWBAS)
.proc TakeCount
    pop cx                              ; the return address
    pop dx                              ; DL = the argument
    push cx
    mov ch, dl

    Done:
    ret
.endproc

;; Returns `INSTR`([start,] string, substring): the position of the substring in the string.
;;
;; It is 0 when the substring is not found or the start is past the string's end, and the start for an empty
;; substring. The result returns through <ReturnByte> and <PopBxAndReturn>.
;;
;; In: BX = the text, at the `INSTR` token
;; Out: AccumulatorLow = the position, an integer, BX = the text after the ")"
;; Errors: `Syntax error`, `Type mismatch`, `Illegal function call` for a start outside 1 to 255
;; Also: INSTR (GWBAS)
.proc InstrFunction
    call GetNextCharacter               ; skip the token
    call EvaluateAfterParenthesis       ; "(" and the first argument
    call TestValueType                  ; zero = a string
    mov al, 1                           ; then the search starts at the first character
    push ax
    je HaveString
    pop ax
    call ConvertToByte                  ; AL = the start
    or al, al
    jne ReadString
    jmp IllegalFunctionCall             ; a start of 0
    ReadString:
    push ax
    call CheckCharacter
    .byte ','
    call EvaluateExpression             ; the string
    call CheckString

    ;; Also: WUZSTR (GWBAS)
    HaveString:
    call CheckCharacter
    .byte ','
    push bx
    mov bx, [AccumulatorLow]
    pop si                              ; stack the string's descriptor, BX = the text
    xchg bx, si
    push si
    call EvaluateExpression             ; the substring
    call CheckCharacter
    .byte ')'
    push bx
    call FreeStringOperand
    xchg bx, dx                         ; DX = the substring's descriptor
    pop cx                              ; CX = the text pointer
    pop bx                              ; BX = the string's descriptor
    pop ax                              ; AL = the start
    push cx
    mov cx, PopBxAndReturn-ROM_BASE     ; restores the text pointer
    push cx
    mov cx, ReturnByte-ROM_BASE         ; the result, from AL
    push cx
    push ax
    push dx
    call FreeStringAtBx                 ; free the string
    pop dx
    pop ax
    mov ch, al                          ; CH = the start
    dec al
    mov cl, al                          ; CL = the offset
    cmp al, [bx]
    mov al, 0
    jae TakeCount::Done                 ; the start is past the end: 0
    mov si, dx
    lodsb                               ; the substring's length
    or al, al
    mov al, ch
    je TakeCount::Done                  ; empty: the start
    mov al, [bx]
    inc bx
    mov ch, [bx]                        ; BX = the string's text
    inc bx
    mov bh, [bx]
    mov bl, ch
    mov ch, 0
    add bx, cx                          ; from the offset
    sub al, cl
    mov ch, al                          ; CH = the characters left to search
    push cx
    push dx
    pop si
    xchg bx, si
    push si
    mov cl, [bx]                        ; CL = its length
    inc bx
    mov dx, [bx]
    pop bx

    ;; Also: CHK1 (GWBAS)
    NextPosition:
    push bx                             ; this position in the string
    push dx
    push cx

    ;; Also: CHK (GWBAS)
    NextCharacter:
    mov si, dx
    lodsb
    cmp al, [bx]
    jne Mismatch
    inc dx
    dec cl                              ; the whole substring matched?
    je Found
    inc bx
    dec ch
    jne NextCharacter
    pop dx                              ; the string ended first
    pop dx
    pop cx

    ;; Also: RETZR1 (GWBAS)
    NotFound:
    pop dx
    xor al, al                          ; not found: 0
    ret

    ;; Also: GOTSTR (GWBAS)
    Found:
    pop bx                              ; BH = the characters left where the match started
    pop dx
    pop dx
    pop cx
    mov al, ch                          ; the position: the count to search less those left, plus the offset, plus 1
    sub al, bh
    add al, cl
    inc al

    Done:
    ret

    ;; Also: OHWELL (GWBAS)
    Mismatch:
    pop cx
    pop dx
    pop bx
    inc bx                              ; try the next position
    dec ch
    jne NextPosition
    jmps NotFound
.endproc

;; Runs the `MID$` statement, `MID$`(variable, start[, count]) = string, which replaces characters in place.
;;
;; If the variable's text is a literal in the program, it is copied to string space first, so that the program does
;; not change. The string's length stays the same. It replaces the count, the length of the new string or the
;; characters from the start to the end, whichever is least.
;;
;; In: BX = the text, after the `MID$` token
;; Out: BX = the text after the statement
;; Errors: `Syntax error`, `Type mismatch`, `Illegal function call` for a start of 0 or past the end
;; Also: LHSMID (GWBAS)
.proc MidStatement
    call CheckCharacter
    .byte '('
    call FindVariable                   ; DX = the variable
    call CheckString
    push bx                             ; the text pointer
    push dx                             ; the variable's descriptor
    xchg bx, dx
    inc bx
    mov dx, [bx]                        ; DX = its text
    mov bx, [ArraysEnd]
    cmp bx, dx
    jb NoCopy                           ; above the arrays: already in string space
    mov bx, [ProgramStart]
    cmp bx, dx
    jae NoCopy                          ; below the program: a field in a file's buffer
    pop bx
    push bx
    call CopyString                     ; copy it into string space
    pop bx
    push bx
    call CopyNumber                     ; and point the variable at the copy

    ;; Also: NCPMID (GWBAS)
    NoCopy:
    pop bx
    pop si                              ; stack the descriptor, BX = the text pointer
    xchg bx, si
    push si
    call CheckCharacter
    .byte ','
    call EvaluateByte                   ; the start
    or al, al
    jne ReadCount
    jmp IllegalFunctionCall             ; a start of 0
    ReadCount:
    push ax                             ; the start
    mov al, [bx]                        ; ReadMidCount wants the character
    call ReadMidCount                   ; DL = the count
    push dx                             ; the count
    call EvaluateAfterEqual             ; "=" and the replacement
    push bx
    call FreeStringOperand
    xchg bx, dx                         ; DX = the replacement's descriptor
    pop bx
    pop cx                              ; CL = the count
    pop ax
    mov ch, al                          ; CH = the start
    pop si                              ; stack the text pointer, BX = the variable's descriptor
    xchg bx, si
    push si
    push bx
    mov bx, PopBxAndReturn-ROM_BASE     ; restores the text pointer
    pop si
    xchg bx, si
    push si
    mov al, cl
    or al, al
    je InstrFunction::Done              ; a count of 0: nothing to do
    mov al, [bx]
    sub al, ch                          ; the characters after the start
    jae LimitCount
    jmp IllegalFunctionCall             ; a start past the end
    LimitCount:
    inc al                              ; AL = the characters from the start
    cmp al, cl
    jb HaveLength
    mov al, cl                          ; no more than the count

    ;; Also: BIGLEN (GWBAS)
    HaveLength:
    mov cl, ch                          ; CX = the offset
    dec cl
    mov ch, 0
    push dx
    inc bx
    mov dl, [bx]                        ; BX = the variable's text
    inc bx
    mov bh, [bx]
    mov bl, dl
    add bx, cx                          ; from the offset
    mov ch, al                          ; CH = how many may change
    pop dx
    xchg bx, dx                         ; BX = the replacement's descriptor, DX = the variable's text
    mov cl, [bx]                        ; CL = the replacement's length
    inc bx
    mov bx, [bx]
    xchg bx, dx                         ; DX = the replacement's text, BX = the variable's
    mov al, cl
    or al, al
    jne NextCharacter
    Return:
    ret                                 ; an empty replacement: nothing
    ;; Also: MID$LP (GWBAS)
    NextCharacter:
    mov si, dx
    lodsb
    mov [bx], al
    inc dx
    inc bx
    dec cl
    je Return                           ; the replacement is used up
    dec ch
    jne NextCharacter
    ret                                 ; no more may change
.endproc

;; Reads `MID$`'s optional count and its ")".
;;
;; In: BX = the text, AL = the character there
;; Out: DL = the count, 255 if there is none, BX = the text after the ")"
;; Errors: `Syntax error`, `Illegal function call` for a count outside 0 to 255
;; Also: MIDRST (GWBAS)
.proc ReadMidCount
    mov dl, $FF                         ; all the characters
    cmp al, ')'                         ; no count?
    je Close
    call CheckCharacter
    .byte ','
    call EvaluateByte                   ; DL = the count

    ;; Also: MID2 (GWBAS)
    Close:
    call CheckCharacter
    .byte ')'
    ret
.endproc

;; Returns `FRE`: the free bytes between the arrays and the strings. A string argument collects garbage first.
;;
;; In: FAC = the argument, ValueType = its type
;; Out: AccumulatorLow = the free bytes, a single
;; Also: FRE (GWBAS)
.proc FreFunction
    call TestValueType                  ; zero = a string
    je CollectFirst
    jmp TakeDifference
    CollectFirst:
    call FreeAccumulatorString
    call CollectGarbage

    ;; Also: CLCDIF (GWBAS)
    TakeDifference:
    mov dx, [ArraysEnd]
    mov bx, [StringsBottom]
    jmp ReturnDifference                ; BX - DX as the result
.endproc
