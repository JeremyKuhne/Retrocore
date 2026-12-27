; retrocore: style=strict

;; PRINT USING.

;; The USING part of PRINT: prints the values that follow by the format string.
;;
;; The format is scanned for fields; text between them is printed as it is. Each field's description is built in
;; registers: D = the flags ($80 formatted, $40 commas, $20 asterisk fill, $10 currency sign, $08 a + sign, $04 a
;; trailing sign, $01 exponential form), E = the digits before the point and C = those after it, with the point, B =
;; the format characters left. The stack holds the format's descriptor, whether values remain, and the text pointer.
;; <InputFlag> is whether a pass over the format printed a value.
;;
;; In: HL = the text, at the USING token
;; Errors: Illegal function call for an empty format, a format without fields, or a field over 24 positions; Syntax
;;   error for a bad separator; Type mismatch for a format or string field's value that is not a string
.proc PrintUsing
    CALL EvaluateExpression::AfterCharacter ; the format string
    CALL CheckString                    ; it must be a string
    RST $08                             ; CheckNextCharacter
    .byte ';'
    EX DE,HL                            ; DE = the text pointer
    LD HL,[Accumulator+2]               ; HL = the format's descriptor
    JR StartPass

    ;; Starts another pass over the format string for the values left, unless the last pass printed none.
    ;; Also: REUSST (GWBAS)
    NextPass:
    LD A,[InputFlag]                    ; was a value printed in the last pass?
    OR A
    JR Z,CheckPrinted
    POP DE                              ; DE = the format's descriptor
    EX DE,HL                            ; HL = the descriptor, DE = the text pointer

    ;; Also: INIUS (GWBAS)
    StartPass:
    PUSH HL                             ; save the format's descriptor
    XOR A
    LD [InputFlag],A                    ; no value printed in this pass yet
    INC A                               ; zero clear: values remain
    PUSH AF
    PUSH DE                             ; save the text pointer
    LD B,[HL]                           ; B = the format's length
    INC B
    DEC B

    ;; Also: FCERR3 (GWBAS)
    CheckPrinted:
    JP Z,IllegalFunctionCall            ; an empty format, or no value printed in the last pass
    INC HL                              ; HL = the format's text
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JR ScanFormat
.endproc

;; Scans a \...\ string field after its opening <STRING_FIELD>, its width the two signs and the spaces between. A
;; Japanese ROM has the field as &...&.
;;
;; In: HL = the format after the sign, B = the characters left
;; Also: BGSTRF (GWBAS)
.proc ScanStringField
    LD E,B                              ; E = the characters left, in case no field forms
    PUSH HL                             ; save the position after the sign
    LD C,2                              ; such a field is at least two wide

    ;; Also: LPSTRF (GWBAS)
    NextCharacter:
    LD A,[HL]
    INC HL
    CP STRING_FIELD
    JP Z,PrintStringField               ; a closing sign completes the field
    CP ' '
    JR NZ,NoField
    INC C                               ; widen the field
    DJNZ NextCharacter

    ;; Prints the sign of an unfinished string field as text and resumes the scan.
    ;; Also: NOSTRF (GWBAS)
    NoField:
    POP HL                              ; back to just after the sign
    LD B,E                              ; restore the count of characters left
    LD A,STRING_FIELD                   ; print the sign as text
.endproc

;; Prints the format character in A as text, after any pending +, then scans for the next field.
;; Also: NEWUCH (GWBAS)
.proc PrintFormatText
    .if MODEL < MODEL_FSA1ST
    CALL PrintPendingPlus
    RST $18                             ; PrintCharacter
    .else
    JP PrintFormatCharacter
    .byte 0
    .endif
.endproc

;; Scans the format string at HL for the next field, printing the text before it.
;;
;; In: HL = the format, B = the characters left
;; Also: PRCCHR (GWBAS)
.proc ScanFormat
    XOR A                               ; start a new field: no flags or digits yet
    LD E,A
    LD D,A

    ;; Also: PLSFIN (GWBAS)
    NextCharacter:
    CALL PrintPendingPlus
    LD D,A                              ; D = the field's flags
    LD A,[HL]                           ; A = the next format character
    INC HL
    CP '!'                              ; ! is a one-character string field
    JP Z,PrintFirstCharacter
    CP '#'                              ; # starts a numeric field
    JR Z,CountDigit
    CP WHOLE_STRING                     ; the whole string
    JP Z,PrintWholeString
    DEC B
    JP Z,EndFormat                      ; the format's last character
    CP '+'                              ; + asks for a sign before the number
    LD A,8                              ; the leading sign flag
    JR Z,NextCharacter
    DEC HL
    LD A,[HL]                           ; reread the character
    INC HL
    CP '.'                              ; a period may start a numeric field
    JR Z,ScanPoint
    CP STRING_FIELD                     ; the sign may start a string field
    JR Z,ScanStringField
    CP [HL]                             ; the rest need a doubled character
    JR NZ,PrintFormatText
    CP CURRENCY                         ; <CURRENCY> twice is a floating sign
    JR Z,DollarSign
    CP '*'                              ; ** fills leading spaces with asterisks
    JR NZ,PrintFormatText
    INC HL
    LD A,B
    CP 2                                ; room for a <CURRENCY> after the **?
    JR C,AfterAsterisks
    LD A,[HL]                           ; ** and <CURRENCY> add the sign too
    CP CURRENCY

    ;; Also: NOTSPC (GWBAS)
    AfterAsterisks:
    LD A,$20                            ; the asterisk fill flag
    JR NZ,SkipDoubled
    DEC B                               ; count the currency sign
    INC E                               ; which takes a digit position
    .byte $FE                           ; CP n: skips the next byte
    DollarSign:
    XOR A
    ADD A,$10                           ; add the currency sign flag
    INC HL                              ; skip the doubled character

    ;; Also: SPCNUM (GWBAS)
    SkipDoubled:
    INC E                               ; the doubled characters count as digits
    ADD A,D
    LD D,A                              ; merge into the field's flags

    ;; Also: NUMNUM (GWBAS)
    CountDigit:
    INC E                               ; one more digit before the point
    LD C,0                              ; no digits after the point yet
    DEC B
    JR Z,PlaceSign
    LD A,[HL]
    INC HL
    CP '.'                              ; a period starts the fraction's digits
    JR Z,ScanPoint::CountDigit
    CP '#'                              ; another digit
    JR Z,CountDigit
    CP ','                              ; a comma asks for thousands separators
    JR NZ,ScanExponent
    LD A,D
    OR $40                              ; the comma flag
    LD D,A
    JR CountDigit
.endproc

;; Starts a numeric field at a period in the format string if a number sign follows it.
;; Also: DOTNUM (GWBAS)
.proc ScanPoint
    LD A,[HL]
    CP '#'                              ; a digit must follow the period
    LD A,'.'
    JP NZ,PrintFormatText               ; otherwise print the period as text
    LD C,1                              ; C counts the point
    INC HL

    ;; Also: AFTDOT (GWBAS)
    CountDigit:
    INC C                               ; count a digit after the point
    DEC B
    JR Z,PlaceSign
    LD A,[HL]
    INC HL
    CP '#'
    JR Z,CountDigit
.endproc

;; Checks a numeric field for the four carets that ask for exponential form.
;;
;; Without them, it returns to <ScanExponent::NoExponent>, which puts the format pointer and the field back.
;; Also: FINNUM (GWBAS)
.proc ScanExponent
    PUSH DE                             ; save the field's flags and digit count
    LD DE,NoExponent                    ; return there to undo the lookahead if no carets
    PUSH DE
    LD D,H                              ; DE = the position to restore
    LD E,L
    CP '^'
    RET NZ
    CP [HL]                             ; four in a row are needed
    RET NZ
    INC HL
    CP [HL]
    RET NZ
    INC HL
    CP [HL]
    RET NZ
    INC HL
    LD A,B
    SUB 4
    RET C                               ; not enough format left for all four
    POP DE                              ; drop the ScanExponent::NoExponent return address
    POP DE                              ; restore the field's flags
    LD B,A                              ; B = the characters left after the carets
    INC D                               ; the exponential flag
    INC HL
    .byte $CA                           ; JP Z,nn: skips the next two bytes
    NoExponent:
    EX DE,HL                            ; the format pointer
    POP DE                              ; and the field back
.endproc

;; Finishes a numeric field: places its sign, a leading + or a trailing + or -, and prints the next value in it.
;; Also: ENDNUS (GWBAS)
.proc PlaceSign
    LD A,D                              ; A = the field's flags
    DEC HL                              ; back to the character after the field
    INC E                               ; count a position for the sign
    AND $08
    JR NZ,PrintNumberField
    DEC E
    LD A,B
    OR A
    JR Z,PrintNumberField
    LD A,[HL]
    SUB '-'
    JR Z,Trailing
    CP $FE                              ; '+' less '-': a trailing +
    JR NZ,PrintNumberField
    LD A,8                              ; the trailing plus flag

    ;; Also: SGNTRL (GWBAS)
    Trailing:
    ADD A,4                             ; the trailing sign flags: $04 minus, $0C plus
    ADD A,D
    LD D,A
    DEC B                               ; the sign character is used
.endproc

;; Evaluates the next value and prints it in the numeric field just scanned; Illegal function call over 24 digits.
;; Also: ENDNUM (GWBAS)
.proc PrintNumberField
    POP HL                              ; HL = the text pointer
    POP AF                              ; zero when no values remain
    JR Z,FinishUsing
    PUSH BC                             ; save the digit counts and flags
    PUSH DE
    CALL EvaluateExpression             ; evaluate the value to print
    POP DE
    POP BC
    PUSH BC
    PUSH HL
    LD B,E                              ; B = the digits before the point
    LD A,B
    ADD A,C                             ; the digits in all
    CP 25
    JP NC,IllegalFunctionCall           ; more than 24
    LD A,D
    OR $80                              ; bit 7 asks FormatWithFlags for formatted output
    CALL FormatWithFlags                ; format the number into a string
    CALL PrintText                      ; and print it
.endproc

;; Reads the separator after a value, then recomputes the position in the format and continues the scan.
;; Also: FNSTRF (GWBAS)
.proc ReadUsingSeparator
    POP HL                              ; HL = the text pointer
    DEC HL                              ; reread the character after the value
    RST $10                             ; GetNextCharacter
    SCF                                 ; carry asks for a new line at the end
    JR Z,ResumeFormat
    LD [InputFlag],A                    ; a value was printed in this pass
    CP ';'                              ; a semicolon or comma may separate the values
    JR Z,NextValue
    RST $08                             ; CheckNextCharacter
    .byte ','
    .byte $06                           ; LD B,n: skips the next byte
    NextValue:
    RST $10                             ; GetNextCharacter

    ;; Also: CRDNUS (GWBAS)
    ResumeFormat:
    POP BC                              ; B = the format characters left
    EX DE,HL                            ; DE = the text pointer
    POP HL                              ; HL = the format's descriptor
    PUSH HL                             ; keep it for the next value
    PUSH AF                             ; save whether the statement ended
    PUSH DE                             ; save the text pointer
    LD A,[HL]
    SUB B                               ; A = the format characters used
    INC HL                              ; HL = the format's text
    LD D,0
    LD E,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE                           ; HL = the position after this field

    ;; Also: CHKUSI (GWBAS)
    CheckFormat:
    LD A,B
    OR A
    JP NZ,ScanFormat                    ; format remains: keep scanning
    JR EndFormat::CheckValues
.endproc

;; Prints the format's last character as text and ends the pass, reusing the format if values remain.
;; Also: REUSIN (GWBAS)
.proc EndFormat
    CALL PrintPendingPlus
    RST $18                             ; PrintCharacter

    ;; Also: FINUSI (GWBAS)
    CheckValues:
    POP HL                              ; HL = the text pointer
    POP AF                              ; zero clear when values remain
    JP NZ,PrintUsing::NextPass          ; values remain: start the format over
.endproc

;; Ends `PRINT USING`: a new line unless a separator ended the statement, then frees the format string.
;; Also: FLDFIN (GWBAS)
.proc FinishUsing
    CALL C,PrintNewLine                 ; new line unless a separator ended the statement
    EX [SP],HL                          ; HL = the format's descriptor
    CALL FreeStringAtHl                 ; free the format string
    POP HL                              ; HL = the text pointer
    JP EndPrint                         ; finish the PRINT
.endproc

;; Handles the <WHOLE_STRING> field, which prints a whole string: & but for @ in a Japanese ROM.
;; Also: VARSTR (GWBAS)
.proc PrintWholeString
    LD C,0                              ; width 0: the string's own length
    JR PrintStringField::HaveFormat
.endproc

;; Handles the ! field, which prints a string's first character.
;; Also: SMSTRF (GWBAS)
.proc PrintFirstCharacter
    LD C,1                              ; a ! field is one wide
    .byte $3E                           ; LD A,n: skips the next byte
.endproc

;; Prints the next value, a string, in a string field of width C, padding it with spaces.
;;
;; Entry: HaveFormat = for ! and <WHOLE_STRING>, which have no format pointer saved by <ScanStringField>
;; Also: ISSTRF (GWBAS)
.proc PrintStringField
    POP AF                              ; drop the position saved by ScanStringField

    ;; Also: ISSTR1 (GWBAS)
    HaveFormat:
    DEC B                               ; count the field's last character
    CALL PrintPendingPlus
    POP HL                              ; HL = the text pointer
    POP AF                              ; zero when no values remain
    JR Z,FinishUsing
    PUSH BC                             ; save the counts
    CALL EvaluateExpression             ; evaluate the value to print
    CALL CheckString                    ; it must be a string
    POP BC
    PUSH BC
    PUSH HL
    LD HL,[Accumulator+2]               ; HL = its descriptor
    LD B,C                              ; B = the field's width
    LD C,0                              ; taken from the first character
    LD A,B
    PUSH AF                             ; save the width
    OR A
    CALL NZ,LeftFunction::FromDescriptor ; take the width's characters, unless whole
    CALL PrintStringValue               ; print it
    LD HL,[Accumulator+2]
    POP AF
    OR A
    JP Z,ReadUsingSeparator             ; a whole string pads nothing
    SUB [HL]                            ; B = the padding after the string
    LD B,A
    LD A,' '                            ; pad with spaces
    INC B                               ; offset the DEC B at PadStringField
.endproc

;; Pads a string field with B-1 spaces, then reads the separator after the value.
;; Also: UPRTSP (GWBAS)
.proc PadStringField
    DEC B
    JP Z,ReadUsingSeparator             ; padding done: on to the next value
    RST $18                             ; PrintCharacter
    JR PadStringField
.endproc

;; Prints a plus sign when D is not zero, for a + before a `PRINT USING` field.
;;
;; In: D = the field's flags, not zero when a + is pending
;; Keeps: AF
;; Also: PLSPRT (GWBAS)
.proc PrintPendingPlus
    PUSH AF
    LD A,D                              ; D not zero: a + is pending
    OR A
    LD A,'+'
    CALL NZ,Bios::OutputCharacter
    POP AF
    RET
.endproc
