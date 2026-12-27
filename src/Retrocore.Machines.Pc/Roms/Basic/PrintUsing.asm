; retrocore: style=strict

;; `PRINT USING`: the format string is scanned for fields, and each takes the next value of the statement.
;;
;; While the format is scanned, BX is the place in it and CH the characters left. The stack holds the text pointer,
;; the flags after the last value and the format's descriptor. In those flags zero means that no value is left, and
;; carry then asks for a new line at the end.
;;
;; A numeric field is described by DH = its flags, DL = its characters before the decimal point, and CL = those
;; after it, with the point counted. The flags are those of <FormatWithFlags>: $01 exponent, $04 sign after the
;; number, $08 plus sign, $10 dollar sign, $20 asterisks, $40 commas.

;; Runs `PRINT USING`, from the format string on.
;;
;; The format starts over while there are values left, unless it has no field to print them in.
;;
;; In: BX = the text at the `USING` token
;; Errors: `Illegal function call` for a format without a field, `Type mismatch` for a number as the format,
;;     `Syntax error` without the semicolon after it
;; Also: PRINUS (GWBAS)
.proc PrintUsing
    call AfterCharacter                 ; evaluate the format string
    call CheckString
    call CheckCharacter
    .byte ';'
    xchg bx, dx                         ; DX = the text pointer
    mov bx, [AccumulatorLow]            ; BX = the format's descriptor
    jmps StartPass

    ;; Also: REUSST (GWBAS)
    NextPass:
    ; The format is used up and values are left. Start it over if the last pass printed one.
    mov al, [ReadingData]               ; was a value printed in the last pass?
    or al, al
    je CheckPrinted
    pop dx                              ; DX = the format's descriptor
    xchg bx, dx                         ; BX = the descriptor, DX = the text pointer

    ;; Also: INIUS (GWBAS)
    StartPass:
    push bx                             ; the format's descriptor
    xor al, al
    mov [ReadingData], al               ; no value printed in this pass yet
    inc al                              ; zero clear: values are left
    pushf
    push dx                             ; the text pointer
    mov ch, [bx]                        ; CH = the format's length
.if VERSION >= 2
    or ch, ch                           ; an empty format is an error
.else
    or al, ch                           ; AL is 1, so an empty format was not caught here: VERSION 2 fixes that
.endif

    ;; Also: FCERR3 (GWBAS)
    CheckPrinted:
    jne StartScan
    jmp IllegalFunctionCall             ; the format is empty or printed no value
    StartScan:
    inc bx                              ; BX = the format's text
    mov bx, [bx]
    jmps ScanFormat
.endproc

;; Scans a string field, a backslash, any number of spaces and another backslash. Its width is all of them.
;;
;; If anything else comes in between, the backslash is printed as text.
;;
;; In: BX = the format after the backslash, CH = the characters left
;; Also: BGSTRF (GWBAS)
.proc ScanStringField
    mov dl, ch                          ; keep both, in case it is no field
    push bx
    mov cl, 2                           ; CL = the width

    ;; Also: LPSTRF (GWBAS)
    NextCharacter:
    mov al, [bx]
    inc bx
    cmp al, $5C
    jne CheckSpace
    jmp PrintStringField                ; the closing backslash
    CheckSpace:
    cmp al, ' '
    jne NoField
    inc cl                              ; widen the field
    dec ch
    jne NextCharacter

    ;; Also: NOSTRF (GWBAS)
    NoField:
    pop bx                              ; back to just after the backslash
    mov ch, dl                          ; restore the count of characters left
    mov al, $5C                         ; print the backslash as text
    ; Falls into <PrintFormatText>.
.endproc

;; Prints the format character in AL as text, after any pending +, then scans for the next field.
;;
;; In: AL = the character, BX = the format after it, CH = the characters left, DH = the flags so far
;; Also: NEWUCH (GWBAS)
.proc PrintFormatText
    call PrintPendingPlus
    call PrintCharacter
    ; Falls into <ScanFormat>.
.endproc

;; Scans the format string at BX for the next field, and prints the text before it.
;;
;; The fields start with ! & \ # . + $$ ** or **$, and an underline makes the next character text.
;;
;; In: BX = the format, CH = the characters left, not zero
;; Also: PRCCHR (GWBAS)
.proc ScanFormat
    xor al, al                          ; start a new field: no flags or digits yet
    mov dl, al
    mov dh, al

    ;; Also: PLSFIN (GWBAS)
    NextCharacter:
    call PrintPendingPlus               ; a + with no field after it is text
    mov dh, al                          ; DH = the field's flags
    mov al, [bx]                        ; AL = the next format character
    inc bx
    cmp al, '!'                         ; ! is a one-character string field
    jne CheckNumberSign
    jmp PrintFirstCharacter
    CheckNumberSign:
    cmp al, '#'                         ; # starts a numeric field
    je CountDigit
    cmp al, '&'                         ; & prints the whole string
    jne CountCharacter
    jmp PrintWholeString
    CountCharacter:
    dec ch
    jne CheckPlus
    jmp EndFormat                       ; the format's last character, which starts no field
    CheckPlus:
    cmp al, '+'                         ; + asks for a sign before the number
    mov al, 8                           ; the leading sign flag
    je NextCharacter
    dec bx
    mov al, [bx]                        ; reread the character
    inc bx
    cmp al, '.'                         ; a period may start a numeric field
    je ScanPoint
    cmp al, '_'                         ; the character after an underline is text
    jne CheckBackslash
    jmp PrintLiteral
    CheckBackslash:
    cmp al, $5C                         ; a backslash starts a string field
    je ScanStringField
    cmp al, [bx]                        ; $$ and ** start a field, one $ or * is text
    jne PrintFormatText
    cmp al, '$'                         ; $$ asks for a dollar sign before the number
    je DollarField
    cmp al, '*'                         ; ** fills the leading spaces with asterisks
    jne PrintFormatText
    mov al, ch
    inc bx
    cmp al, 2                           ; is there room for a $ after them?
    jb AfterAsterisks
    mov al, [bx]                        ; **$ adds a dollar sign too
    cmp al, '$'                         ; **$ asks for both

    ;; Also: NOTSPC (GWBAS)
    AfterAsterisks:
    mov al, $20                         ; the asterisk fill flag
    jne SkipDoubled
    dec ch                              ; count the $
    inc dl                              ; which counts as a position
    .byte $BE                           ; MOV SI,NN: skips the next instruction

    ;; Also: DOLRNM (GWBAS)
    DollarField:
    xor al, al
    add al, $10                         ; add the dollar sign flag
    inc bx                              ; skip the doubled character

    ;; Also: SPCNUM (GWBAS)
    SkipDoubled:
    inc dl                              ; the doubled characters are two positions, one counted here
    add al, dh
    mov dh, al                          ; merge into the field's flags

    ;; Also: NUMNUM (GWBAS)
    CountDigit:
    inc dl                              ; one more digit before the point
    mov cl, 0                           ; no digits after the point yet
    dec ch
    je PlaceSign                        ; the end of the format
    mov al, [bx]
    inc bx
    cmp al, '.'                         ; a period starts the fraction's digits
    je ScanPoint::CountPlace
    cmp al, '#'
    je CountDigit
    cmp al, ','                         ; a comma asks for commas between thousands
    jne ScanExponent
    mov al, dh
    or al, $40                          ; the comma flag
    mov dh, al
    jmps CountDigit
.endproc

;; Starts a numeric field at a period in the format, if a number sign follows it.
;;
;; <ScanPoint::CountPlace> counts the point, or a digit after it, and those that follow.
;;
;; In: BX = the format after the period, CH = the characters left, DL and DH = the field so far
;; Also: DOTNUM (GWBAS)
.proc ScanPoint
    mov al, [bx]
    cmp al, '#'                         ; a digit must follow the period
    mov al, '.'
    je StartPlaces
    jmp PrintFormatText                 ; otherwise the period is text
    StartPlaces:
    mov cl, 1                           ; CL counts the point
    inc bx

    ;; Also: AFTDOT (GWBAS)
    CountPlace:
    inc cl                              ; count the point or a digit
    dec ch
    je PlaceSign                        ; the end of the format
    mov al, [bx]
    inc bx
    cmp al, '#'
    je CountPlace
    ; Falls into <ScanExponent>.
.endproc

;; Checks a numeric field for the four carets that ask for exponential form.
;;
;; Without them, it returns to its label NoExponent, which puts the format pointer and the field back.
;;
;; In: AL = the character after the digits, BX = the format after it, CH = the characters left with that one
;; Also: FINNUM (GWBAS)
.proc ScanExponent
    push dx                             ; the field's flags and digits
    mov dx, NoExponent-ROM_BASE         ; return there to undo the lookahead if no carets
    push dx                             ; the returns below go to NoExponent
    mov dh, bh                          ; DX = the position to restore
    mov dl, bl
    cmp al, '^'
    je CheckCarets
    Return:
    ret
    CheckCarets:
    cmp al, [bx]
    jne Return
    inc bx
    cmp al, [bx]
    jne Return
    inc bx
    cmp al, [bx]
    jne Return
    inc bx
    mov al, ch
    sub al, 4                           ; did they fit in the format?
    jb Return
    pop dx                              ; drop the address of NoExponent
    pop dx                              ; restore the field's flags
    mov ch, al                          ; CH = the characters left after the carets
    inc dh                              ; the flag for exponential form
    inc bx
    jmps PlaceSign

    ;; Also: NOTSCI (GWBAS)
    NoExponent:
    xchg bx, dx                         ; BX = past the character that follows the field
    pop dx                              ; restore the field's flags and digits
    ; Falls into <PlaceSign>.
.endproc

;; Finishes a numeric field: finds the place of the sign, and prints the next value.
;;
;; A leading + takes a position of the field. A + or - may also follow the field, and then the sign comes after the
;; number.
;;
;; In: BX = the format after the character that follows the field, CH = the characters left, CL, DL, DH = the field
;; Also: ENDNUS (GWBAS)
.proc PlaceSign
    mov al, dh                          ; AL = the field's flags
    dec bx                              ; back to the character after the field
    inc dl                              ; count a position for the sign
    and al, 8                           ; a leading +?
    jne PrintNumberField                ; yes, so the position stays
    dec dl
    mov al, ch
    or al, al                           ; is the format used up?
    je PrintNumberField
    mov al, [bx]
    sub al, '-'
    je Trailing
    cmp al, $FE                         ; zero: '+', which is two below '-'
    jne PrintNumberField
    mov al, 8

    ;; Also: SGNTRL (GWBAS)
    Trailing:
    add al, 4                           ; the trailing sign flags: $04 minus, $0C plus
    add al, dh
    mov dh, al
    dec ch                              ; the sign character is used
    ; Falls into <PrintNumberField>.
.endproc

;; Evaluates the next value and prints it in the numeric field just scanned.
;;
;; In: CH = the characters left, CL, DL, DH = the field, the stack as the module describes
;; Errors: `Illegal function call` for a field of more than 24 characters, with the point but without the carets and a
;;     sign after it, `Type mismatch` for a string, from C1.10 on
;; Also: ENDNUM (GWBAS)
.proc PrintNumberField
    pop bx                              ; BX = the text pointer
    popf
    je FinishUsing                      ; no value is left
    push cx                             ; keep the field
    push dx
    call EvaluateExpression             ; evaluate the value to print
    pop dx
    pop cx
    push cx                             ; the characters left
    push bx                             ; the text pointer
    mov ch, dl                          ; CH = the digits before the point
    mov al, ch
    add al, cl                          ; the digits and the point
    cmp al, $19
    jb Format
    jmp IllegalFunctionCall             ; more than 24 characters
    Format:
    mov al, dh
    or al, $80                          ; format as a field
    call FormatWithFlags                ; BX = the number's text
    call PrintDataText
    ; Falls into <ReadUsingSeparator>.
.endproc

;; Reads the separator after a value, then goes back to the format after the field.
;;
;; <ReadUsingSeparator::CheckFormat> goes on with the format at BX, with CH characters left.
;;
;; In: SP = at the text pointer, then the format's characters left (in the high byte), then the format's descriptor
;; Errors: `Syntax error` if something other than a comma or a semicolon follows the value
;; Also: FNSTRF (GWBAS)
.proc ReadUsingSeparator
    pop bx                              ; BX = the text pointer
    dec bx                              ; reread the character after the value
    call GetNextCharacter
    stc                                 ; carry: a new line at the end, if no separator follows
    je ResumeFormat                     ; the statement ends
    mov [ReadingData], al               ; a value was printed in this pass
    cmp al, ';'
    je SkipSeparator
    cmp al, ','
    je SkipSeparator
    jmp SyntaxError                     ; anything else is a syntax error

    ;; Also: SEMUSN (GWBAS)
    SkipSeparator:
    call GetNextCharacter               ; zero: the statement ends after the separator

    ;; Also: CRDNUS (GWBAS)
    ResumeFormat:
    pop cx                              ; CH = the format characters left
    xchg bx, dx                         ; DX = the text pointer
    pop bx                              ; BX = the format's descriptor
    push bx
    pushf                               ; zero = no value is left, carry = print a new line
    push dx                             ; save the text pointer
    mov al, [bx]
    sub al, ch                          ; AL = the format characters used
    inc bx                              ; BX = the format's text
    mov dh, 0
    mov dl, al
    mov bx, [bx]
    add bx, dx                          ; BX = the position after this field

    ;; Also: CHKUSI (GWBAS)
    CheckFormat:
    mov al, ch
    or al, al
    je FormatUsed
    jmp ScanFormat                      ; format is left: go on scanning
    FormatUsed:
    jmps EndFormat::CheckValues
.endproc

;; Prints the format's last character as text, and starts the format over if values are left.
;;
;; <EndFormat::CheckValues> starts over or finishes, when the format is used up.
;;
;; In: AL = the character, DH = the flags so far
;; Also: REUSIN (GWBAS)
.proc EndFormat
    call PrintPendingPlus
    call PrintCharacter

    ;; Also: FINUSI (GWBAS)
    CheckValues:
    pop bx                              ; BX = the text pointer
    popf
    je FinishUsing
    jmp PrintUsing::NextPass            ; values are left: start the format over
.endproc

;; Ends `PRINT USING`: prints a new line unless a separator ended the statement, then frees the format string.
;;
;; In: BX = the text pointer, carry = set to print a new line, SP = at the format's descriptor
;; Also: FLDFIN (GWBAS)
.proc FinishUsing
    jae FreeFormat                      ; a separator came last
    call PrintNewLine
    FreeFormat:
    pop si                              ; stack the text pointer, BX = the format's descriptor
    xchg bx, si
    push si
    call FreeStringAtBx                 ; free the format string
    pop bx                              ; BX = the text pointer
    jmp FinishPrint                     ; finish as PRINT does
.endproc

;; A `ret` that nothing reaches.
UnusedReturn:
    .byte $C3

;; Prints the format character after an underline as text.
;;
;; In: BX = the format after the underline, CH = the characters left, DH = the flags so far
;; Also: LITCHR (GWBAS)
.proc PrintLiteral
    call PrintPendingPlus
    dec ch
    mov al, [bx]
    inc bx
    call PrintCharacter
    jmps ReadUsingSeparator::CheckFormat
.endproc

;; Prints the next value, a string, for the & field, which prints all of it.
;;
;; In: CH = the characters left, with the &, DH = the flags so far
;; Also: VARSTR (GWBAS)
.proc PrintWholeString
    mov cl, 0                           ; width 0: the string's own length
    jmps PrintStringField::HaveWidth
.endproc

;; Prints the first character of the next value, a string, for the ! field.
;;
;; In: CH = the characters left, with the !, DH = the flags so far
;; Also: SMSTRF (GWBAS)
.proc PrintFirstCharacter
    mov cl, 1                           ; the field is one wide
    jmps PrintStringField::HaveWidth
.endproc

;; Prints the next value, a string, in a string field of width CL, and pads it with spaces.
;;
;; <PrintStringField::HaveWidth> enters without that word, and with a width of 0 for the whole string.
;;
;; In: CL = the width, CH = the characters left, with the field's last, DH = the flags so far, SP = at the word that
;;     <ScanStringField> saved
;; Errors: `Type mismatch` for a number
;; Also: ISSTRF (GWBAS)
.proc PrintStringField
    pop ax                              ; drop the position saved by ScanStringField

    ;; Also: ISSTR1 (GWBAS)
    HaveWidth:
    dec ch                              ; count the field's last character
    call PrintPendingPlus
    pop bx                              ; BX = the text pointer
    popf
    je FinishUsing                      ; no value is left
    push cx                             ; the width and the characters left
    call EvaluateExpression             ; evaluate the value to print
    call CheckString                    ; it must be a string
    pop cx
    push cx
    push bx
    mov bx, [AccumulatorLow]            ; BX = its descriptor
    mov ch, cl                          ; CH = the field's width
    mov cl, 0                           ; taken from the first character
    mov al, ch
    push ax                             ; save the width
    mov al, ch
    or al, al
    je Print
    call TakeSubstring                  ; no more than the width
    Print:
    call PrintStringValue               ; print it
    mov bx, [AccumulatorLow]            ; the descriptor of what was printed
    pop ax
    or al, al
    jne PadField
    jmp ReadUsingSeparator              ; the & field has no padding
    PadField:
    sub al, [bx]                        ; CH = the padding after the string
    mov ch, al
    mov al, ' '                         ; pad with spaces
    inc ch                              ; for the DEC that comes first
    ; Falls into <PadStringField>.
.endproc

;; Pads a string field with spaces, then reads the separator after the value.
;;
;; In: CH = the number of spaces plus one, AL = a space
;; Also: UPRTSP (GWBAS)
.proc PadStringField
    dec ch
    jne PrintPad
    jmp ReadUsingSeparator
    PrintPad:
    call PrintCharacter
    jmps PadStringField
.endproc

;; Prints a plus sign if DH is not zero: the format had a + with no numeric field after it.
;;
;; In: DH = the field's flags so far, of which only that of a + can be set
;; Keeps: AX
;; Also: PLSPRT (GWBAS)
.proc PrintPendingPlus
    push ax
    mov al, dh
    or al, al
    mov al, '+'
    je Return
    call PrintCharacter
    Return:
    pop ax
    ret
.endproc
