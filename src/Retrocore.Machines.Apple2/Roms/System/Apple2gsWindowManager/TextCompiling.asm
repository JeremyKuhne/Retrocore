; retrocore: style=strict
;; The call that puts strings in a text.

;; CompileText: copies a text, with a standard string for # and a digit, and one of the program's for * and a digit.
;; The caller's result is the handle of the copy, or 0.
;; Out: A = 0, or an error, carry = set for an error
.proc CompileText
    ;; The place of the next character in the text.
    ReadPlace = $01

    ;; That in the copy.
    WritePlace = $03

    ;; The size of the copy's block.
    CopySize = $05

    ;; The pointer to it.
    CopyPointer = $07

    ;; The pointer to the string that is put in.
    Substitution = $0B

    ;; The return addresses, which move over the parameters.
    ReturnLow = $12

    ;; The next word of them.
    ReturnMiddle = $14

    ;; Their last word.
    ReturnHigh = $16

    ;; The length of the text.
    TextLength = $18

    ;; The pointer to it.
    TextPointer = $1A

    ;; The pointer to the pointers to the program's strings.
    StringPointers = $1E

    ;; The kind of these: 0 for ones that a 0 ends, and 1 for ones with a length byte.
    StringKind = $22

    ;; The caller's result: the low word of the copy's handle.
    CopyLow = $24

    ;; Its high word.
    CopyHigh = $26

    phb
    phd
    tsc
    sec
    sbc #14
    tcs
    tcd
    phk
    plb
    ldx #0
    pha
    pha
    phx
    lda TextLength
    sta CopySize
    pha
    pea SYSTEM_USER
    phx
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    sta CopyLow
    pla
    sta CopyHigh
    jsr LoadCopyPointer
    stz WritePlace
    stz ReadPlace

    ;; The next character.
    NextOne:
    jsr NextTextCharacter
    bcs HasText
    cmp #COMPILE_STANDARD
    bne CheckCustom
    jsr NextTextDigit
    bcs CopyIt
    asl a
    tax
    lda a:StandardStrings,x
    sta Substitution
    lda #FIRMWARE_BANK >> 16
    sta Substitution + 2
    jsr AppendString
    bcc NextOne
    bra Failed

    ;; Is it the one for a string of the program's?
    CheckCustom:
    cmp #COMPILE_CUSTOM
    bne CopyIt
    jsr NextTextDigit
    bcs CopyIt
    jsr AppendCustom
    bcc NextOne
    bra Failed

    ;; Copies the character in A.
    CopyIt:
    jsr AppendCharacter
    bcc NextOne

    ;; There is no copy.
    Failed:
    pha
    pei (CopyHigh)
    pei (CopyLow)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    stz CopyLow
    stz CopyHigh
    ply
    bra End

    ;; Gives back what the block has too much.
    HasText:
    pea 0
    pei (WritePlace)
    pei (CopyHigh)
    pei (CopyLow)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    ldy #0

    ;; Moves the return addresses, and returns with the error in Y.
    End:
    lda ReturnHigh
    sta StringKind
    lda ReturnMiddle
    sta StringPointers + 2
    lda ReturnLow
    sta StringPointers
    tsc
    clc
    adc #14
    tcs
    pld
    plb
    tsc
    clc
    adc #12
    tcs
    tya
    cmp #1
    rtl
.endproc

;; Gives the next character of the text.
;; Out: A = the character, carry = set at the end
.proc NextTextCharacter
    ldy CompileText::ReadPlace
    cpy CompileText::TextLength
    bcs Exit
    lda [CompileText::TextPointer],y
    and #$00FF
    inc CompileText::ReadPlace
    clc

    ;; Returns.
    Exit:
    rts
.endproc

;; Gives the number of the digit that is next in the text.
;; Out: A = the number, or a character that isn't a digit, or 0 at the end, carry = clear for a digit
.proc NextTextDigit
    jsr NextTextCharacter
    bcc CheckDigit
    lda #0

    ;; It is none.
    NoDigit:
    sec
    rts

    ;; Is it a digit?
    CheckDigit:
    cmp #'0'
    bcc NoDigit
    cmp #'9' + 1
    bcs NoDigit
    sec
    sbc #'0'
    clc
    rts
.endproc

;; Puts a character at the end of the copy, whose block gets larger when it is full.
;; In: A = the character
;; Out: carry = set for an error, A = the error
.proc AppendCharacter
    ldy CompileText::WritePlace
    cpy CompileText::CopySize
    bcc HasRoom
    pha
    lda CompileText::CopySize
    clc
    adc #$0100
    bcc MakeLarger
    lda #ERROR_TEXT_TOO_LONG

    ;; Returns with an error.
    Failed:
    plx
    rts

    ;; Has the block be 256 bytes larger.
    MakeLarger:
    sta CompileText::CopySize
    pea 0
    pha
    pei (CompileText::CopyHigh)
    pei (CompileText::CopyLow)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Failed
    jsr LoadCopyPointer
    pla

    ;; Stores the character.
    HasRoom:
    ldy CompileText::WritePlace
    sep #%00100000

    ;; It is one byte.
    InBytes:
    .a8
    sta [CompileText::CopyPointer],y
    rep #%00100000

    ;; It is there.
    Stored:
    .a16
    inc CompileText::WritePlace
    clc
    rts
.endproc

;; Puts one of the program's strings at the end of the copy.
;; In: A = the string's number
;; Out: carry = set for an error, A = the error
.proc AppendCustom
    asl a
    asl a
    tay
    lda [CompileText::StringPointers],y
    sta CompileText::Substitution
    iny
    lda [CompileText::StringPointers],y
    sta CompileText::Substitution + 1
    lda CompileText::StringKind
    beq AppendString
    lda [CompileText::Substitution]
    and #$00FF
    beq Done
    tax
    ldy #1

    ;; The next character.
    NextOne:
    lda [CompileText::Substitution],y
    and #$00FF
    phy
    phx
    jsr AppendCharacter
    plx
    ply
    bcs Exit
    iny
    dex
    bne NextOne

    ;; All are there.
    Done:
    clc

    ;; Returns.
    Exit:
    rts
.endproc

;; Puts a string that a 0 ends at the end of the copy.
;; Out: carry = set for an error, A = the error
.proc AppendString
    ldy #0

    ;; The next character.
    NextOne:
    lda [CompileText::Substitution],y
    and #$00FF
    beq Done
    iny
    phy
    jsr AppendCharacter
    ply
    bcc NextOne
    rts

    ;; All are there.
    Done:
    clc
    rts
.endproc

;; Loads the pointer to the copy.
.proc LoadCopyPointer
    ldy #2
    lda [CompileText::CopyLow],y
    sta CompileText::CopyPointer + 2
    lda [CompileText::CopyLow]
    sta CompileText::CopyPointer
    rts
.endproc

;; The standard strings for the digits 0 to 9.
StandardStrings:
    .word StringOk, StringCancel, StringYes, StringNo, StringTryAgain, StringQuit, StringContinue
    .word StringNone, StringNone, StringNone

;; The string for the digit 0.
StringOk:
    .byte "OK", 0

;; The one for 1.
StringCancel:
    .byte "Cancel", 0

;; The one for 2.
StringYes:
    .byte "Yes", 0

;; The one for 3.
StringNo:
    .byte "No", 0

;; The one for 4.
StringTryAgain:
    .byte "Try Again", 0

;; The one for 5.
StringQuit:
    .byte "Quit", 0

;; The one for 6. The last three digits have only its 0.
StringContinue:
    .byte "Continue"

;; The end of that string, and the one for 7, 8 and 9.
StringNone:
    .byte 0
