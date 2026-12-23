; retrocore: style=strict
;; 9K BASIC's line editor, for Basic8K.asm.

;; EDIT.
.scope Editor

;; EDIT: replaces the first place in a line that has a text by another, as in EDIT 100 /old/new. The first character
;; after the number is the separator. A text that isn't there is a DA error.
;;
;; The line is put together anew in <LineBuffer>, whose room isn't checked, and then takes the old one's place.
;; In: HL = the text after the word
;; Also: FIX (IMSB8K)
.proc Edit
    rst SKIP_SPACES
    call ReadLineNumber
    rst SKIP_SPACES
    shld FunctionAddress
    call FindLine
    jc NoSuchLine
    push h
    push b
    mov b,m
    xchg
    lxi h,TextBuffer
    call CopyToHL
    lda TextBuffer
    sui 2
    sta TextBuffer
    lxi d,LineBuffer + 1
    lhld FunctionAddress
    mov b,m
    mvi c,0

    ;; Copies a character of the old text.
    ;; Also: FIX1 (IMSB8K)
    CopyOld:
    inx h
    mov a,m
    ora a
    jz SyntaxError
    cmp b
    jz Search
    inr c
    stax d
    inx d
    jmp CopyOld

    ;; Looks for it with <Texts::FindFrom>, from the third character, as the line's number is before that. The address
    ;; that this needs is put above the program.
    ;; Also: FIX2 (IMSB8K)
    Search:
    mov a,c
    sta LineBuffer
    shld FunctionAddress
    mvi a,3
    lhld ProgramEnd
    inx h
    inx h
    shld Address
    inx h
    lxi d,LineBuffer
    mov m,d
    inx h
    mov m,e
    lxi h,TextBuffer
    call Texts::FindFrom
    mov a,e
    ora a
    jz NoData
    mov c,a
    dcr a
    mov b,a
    lxi h,TextBuffer + 1
    lxi d,LineBuffer + 1
    call CopyFromHL
    push d
    mvi d,0
    lda LineBuffer
    mov e,a
    dad d
    pop d
    push h
    lhld FunctionAddress

    ;; Copies a character of the new text.
    ;; Also: FIX3 (IMSB8K)
    CopyNew:
    inx h
    mov a,m
    ora a
    jz CopyRest
    inr c
    stax d
    inx d
    jmp CopyNew

    ;; Goes on with what follows the old text.
    ;; Also: FIX4 (IMSB8K)
    CopyRest:
    pop h

    ;; Copies a character.
    ;; Also: FIX4A (IMSB8K)
    CopyCharacter:
    mov a,m
    ora a
    jz End
    stax d
    inr c
    inx d
    inx h
    jmp CopyCharacter

    ;; Makes it a <Line> in <NewLine>.
    ;; Also: FIX5 (IMSB8K)
    End:
    stax d
    inr c
    mov a,c
    sta LineBuffer
    mov b,a
    lxi h,NewLine
    lxi d,LineBuffer
    call CopyToHL
    pop b
    pop h
    push h
    jmp Commands::DeleteLine
.endproc

.endscope
