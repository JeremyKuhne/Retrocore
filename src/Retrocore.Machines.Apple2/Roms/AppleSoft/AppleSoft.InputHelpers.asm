; retrocore: style=strict
; APPLESOFT: TOKENIZER, LISTER AND COMMA HELPERS OF THE ENHANCED IIE, IIC AND APPLE IIGS
;
; The uppercase tokenizing and 80-column additions of the enhanced IIe, which the IIc and the Apple IIgs keep. The
; enhanced IIe has them in AppleSoft.PlatformHelpers.asm, in the space of the II Plus's cassette shape loading; the
; other two, which have no cassette port, in AppleSoft.ControlFlow.asm, in the space of `SAVE` and `LOAD`.

;; The 40-column limit <CompareCommaColumn> compares the column with: 40 less 7.
COMMA_LIMIT_40 = 33

;; The 80-column limit <CompareCommaColumn> compares the column with: 80 less 7.
COMMA_LIMIT_80 = 73

;; Reads the input character after the current one, uppercased, for the tokenizer's `AT` check; with bit 7 set it
;; falls into <UppercaseInput> instead, which returns the current one. That case is likely unreachable.
;; In: X = the current character's offset in <InputBuffer>
;; Also: UPNXT (UNKN)
.proc UppercaseNextCharacter
    lda InputBuffer+1,x
    bpl UppercaseCharacter
    ; Falls into UppercaseInput.
.endproc

;; Returns the input character, uppercased unless the tokenizer is copying `REM` text (<EndDelimiter> zero), a quoted
;; string or a `DATA` field.
;; In: X = the character's offset in <InputBuffer>
;; Also: UPCASE (UNKN)
.proc UppercaseInput
    lda EndDelimiter
    beq ReadBufferCharacter
    cmp #'"'
    beq ReadBufferCharacter
    lda TokenizeState
    cmp #<(TOKEN_DATA-':')
    beq ReadBufferCharacter
    ; Falls into UppercaseBufferCharacter.
.endproc

;; Loads the input character and falls into <UppercaseCharacter>.
;; In: X = the character's offset in <InputBuffer>
;; Also: UPBUF (UNKN)
.proc UppercaseBufferCharacter
    lda InputBuffer,x
    ; Falls into UppercaseCharacter.
.endproc

;; Clears bits 5 and 7 of A when it is `a` or above, keeping the flags of the load before it: it uppercases a
;; lowercase letter, also folds $7B-$7F to $5B-$5F, and clears bit 7 of any character from $80 up.
;; In: A = the character
;; Out: A = the character, uppercased
;; Also: UPBUF1 (UNKN)
.proc UppercaseCharacter
    php
    cmp #'a'
    bcc RestoreFlags
    and #$5F                        ; clears bits 5 and 7

    ;; Restores the flags and returns.
    ;; Also: UPBUF4 (UNKN)
    RestoreFlags:
    plp
    rts
.endproc

;; Loads the input character unchanged and returns.
;; In: X = the character's offset in <InputBuffer>
;; Also: UPBUF5 (UNKN)
.proc ReadBufferCharacter
    lda InputBuffer,x
    rts
.endproc

;; Prints a space, then the line number in A and X through <Float::PrintDecimalAX>; the lister calls it.
;; Also: SPCLIN (UNKN)
.proc PrintSpaceAndLineNumber
    pha
    lda #' '
    jsr PrintCharacter
    pla
    jmp Float::PrintDecimalAX
.endproc

;; Compares the output column with the last comma column: <TerminalPosition> with <COMMA_LIMIT_40>, or, with 80 columns
;; (<Columns80State>), <EightyColumns::CursorColumn> with <COMMA_LIMIT_80>. <PrintComma> uses only its negative flag,
;; and compares A with <COMMA_NEWLINE_COLUMN> itself, so the carry has no effect on PRINT.
;; Out: A = the column; carry = set at or past the limit; negative = with 80 columns, set below the limit, and with
;;   40 columns clear (from <Columns80State>)
;; Also: CHKCOL (UNKN)
.proc CompareCommaColumn
    lda TerminalPosition
    cmp #COMMA_LIMIT_40
    bit Columns80State
    bpl Done
    lda EightyColumns::CursorColumn
    cmp #COMMA_LIMIT_80

    ;; Returns.
    ;; Also: CHKCO1 (UNKN)
    Done:
    rts
.endproc
