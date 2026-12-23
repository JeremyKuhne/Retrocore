; retrocore: style=strict
;; 8K BASIC's functions of texts, for Basic8K.asm.

;; The functions of texts, and the joining of two. A text argument, and a text's value, are in <TextBuffer>.
.scope Texts

;; Joins two texts, for <Expressions::Evaluate>. What is above <MOST_CHARACTERS> is cut off.
;; In: TextBuffer = the first text, HL = the second, the stack = the return address, the place in the
;;   expression and the counts
;; Also: CONCA (IMSB8K)
.proc Join
    pop d
    lxi d,TextBuffer
    ldax d
    mov c,a
    mvi b,0
    xchg
    dad b
    xchg
    add m
    mov b,m
    jnc CopySecond
    mvi a,MOST_CHARACTERS
    sub c
    mov b,a
    mvi a,255

    ;; Copies the second text after the first.
    ;; Also: CONC2 (IMSB8K)
    CopySecond:
    sta TextBuffer
    mov a,b
    ora a
    jz MakeRoom

    ;; Copies a character.
    ;; Also: CONC3 (IMSB8K)
    CopyCharacter:
    inx h
    inx d
    mov a,m
    stax d
    dcr b
    jnz CopyCharacter

    ;; Counts the words that the text needs on the stack.
    ;; Also: CONC4 (IMSB8K)
    MakeRoom:
    pop h
    dcx h
    lda TextBuffer
    rar
    inr a
    xchg
    lhld StackedWords
    mov c,a
    mvi b,0
    dad b
    shld StackedWords
    pop b
    lxi h,0

    ;; Makes room for them, and puts the text's address into the expression.
    ;; Also: CONC5 (IMSB8K)
    PushWord:
    push h
    dcr a
    jnz PushWord
    dad sp
    xchg
    mov m,d
    inx h
    mov m,e
    inx h
    mvi m,TEXT_CODE
    push h
    lxi h,TextBuffer
    mov a,m
    inr a
    mov c,a

    ;; Copies the text, and takes the first one and the operator out of the expression.
    ;; Also: CONC6 (IMSB8K)
    CopyByte:
    mov a,m
    stax d
    inx d
    inx h
    dcr c
    jnz CopyByte
    pop h
    rst ADD_NEXT
    .byte <-((2 * ENTRY_SIZE) + 1)
    mvi a,ENTRY_SIZE + 1
    call CloseUp
    jmp Expressions::WorkOutAll
.endproc

;; LEN: the length.
;; Also: LENFN (IMSB8K)
.proc Length
    lda TextBuffer
    jmp Functions::FromByte
.endproc

;; CHR$: a text of one character, by its code.
;; Also: CHRFN (IMSB8K)
.proc Character
    call GetByte
    lxi h,TextBuffer
    mvi m,1
    inx h
    mov m,a
    ret
.endproc

;; ASCII: the code of the first character, or 0 without one.
;; Also: ASCII (IMSB8K)
.proc Code
    lxi h,TextBuffer
    mov a,m
    ora a
    jz Functions::FromByte
    inx h
    mov a,m
    jmp Functions::FromByte
.endproc

;; NUM$: a number as PRINT shows it, with the spaces before and after.
;; Also: NUMFN (IMSB8K)
.proc FromNumber
    lxi h,TextBuffer
    mvi m,0
    inx h
    call Conversion::Write
    xra a
    mov b,a

    ;; Counts the characters, back to the 0 in the length's place.
    ;; Also: NUM1 (IMSB8K)
    CountCharacter:
    dcx h
    inr b
    cmp m
    jnz CountCharacter
    mov m,b
    ret
.endproc

;; VAL: the number that a text has. Anything after the number is a CV error.
;; Also: VAL (IMSB8K)
.proc ToNumber
    lxi h,TextBuffer
    mov a,m
    ora a
    mov b,a
    jz Functions::FromByte
    lxi d,TextBuffer

    ;; Copies a character unless it is a space. The first one goes where the length was.
    ;; Also: VAL1 (IMSB8K)
    CopyCharacter:
    inx h
    mov a,m
    cpi ' '
    jz NextCharacter
    stax d
    inx d

    ;; Goes to the next.
    ;; Also: VAL2 (IMSB8K)
    NextCharacter:
    dcr b
    jnz CopyCharacter
    xra a
    stax d
    lxi h,TextBuffer
    call Conversion::Read
    mov a,m
    ora a
    jnz ConversionError
    ret
.endproc

;; SPACE$: a text of spaces.
;; Also: SPACE (IMSB8K)
.proc Spaces
    call GetByte
    lxi h,TextBuffer
    mov m,a
    ora a

    ;; Adds one.
    ;; Also: SPAC1 (IMSB8K)
    AddSpace:
    rz
    inx h
    mvi m,' '
    dcr a
    jmp AddSpace
.endproc

;; STRING$: a character so many times. For 0 times it writes 256 of them after a length of 0, which reach a byte past
;; <TextBuffer>.
;; Also: STRFN (IMSB8K)
.proc Repeat
    call GetByte
    sta TextBuffer
    call NextArgument
    lxi h,TextBuffer
    mov b,m

    ;; Adds one.
    ;; Also: STR11 (IMSB8K)
    AddCharacter:
    inx h
    mov m,a
    dcr b
    jnz AddCharacter
    ret
.endproc

;; LEFT$: the first characters.
;; Also: LEFT (IMSB8K)
.proc Left
    call NextArgument
    mov c,a
    mvi b,1
    jmp TakePart
.endproc

;; RIGHT$: the characters from a place on, not the last ones.
;; Also: RIGHT (IMSB8K)
.proc Right
    call NextArgument
    mov b,a
    mvi c,MOST_CHARACTERS
    jmp TakePart
.endproc

;; MID$: so many characters from a place on.
;; Also: MIDFN (IMSB8K)
.proc Middle
    call NextArgument
    mov b,a
    push b
    call NextArgument
    pop b
    mov c,a
    ; Falls into TakePart.
.endproc

;; Takes part of <TextBuffer>.
;; In: B = the first character's place, from 1, C = how many
;; Also: MID0 (IMSB8K)
.proc TakePart
    mov a,b
    lxi h,TextBuffer
    cmp m
    jc CheckEnd
    jz CheckEnd
    mvi m,0
    ret

    ;; Checks whether the text is long enough.
    ;; Also: MID1 (IMSB8K)
    CheckEnd:
    add c
    jc TakeRest
    sbi 1
    jc TakeRest
    cmp m
    jc MoveText

    ;; Takes what there is from the place on.
    ;; Also: MID2 (IMSB8K)
    TakeRest:
    mov a,m
    sub b
    inr a
    mov c,a

    ;; Sets the length, and moves the characters down.
    ;; Also: MID3 (IMSB8K)
    MoveText:
    mov m,c
    mov e,b
    mvi d,0
    dad d
    lxi d,TextBuffer

    ;; Moves one.
    ;; Also: MID4 (IMSB8K)
    MoveCharacter:
    mov a,m
    inx d
    inx h
    stax d
    dcr c
    jnz MoveCharacter
    ret
.endproc

;; INSTR: the place of the third argument in the second, from the place in the first on. It is 0 if it isn't there, and
;; 1 for an empty text. A place after the text's end goes wrong, unless it is 1: see
;; <Find::Empty>.
;; Also: INSTR (IMSB8K)
.proc Find
    ; The second argument is a text, so <Accumulator> keeps the first, and <NextArgument> gives it as a byte.
    call NextArgument
    lxi h,TextBuffer
    ora a
    jnz FindFrom

    ;; Makes the text empty, for a place of 0 or one after its end. But <FindFrom> then takes 1 minus the place for the
    ;; characters left, and in a byte that is 255 for 2. So it looks through what is after the text in memory.
    ;; Also: INST1 (IMSB8K)
    Empty:
    mvi m,0
    jmp FindFrom::FirstPlace
.endproc

;; Looks for a text in <TextBuffer>.
;; In: A = the place to start from, HL = <TextBuffer>, Address = what has the text's address, less 1
;; Out: Accumulator = the place, or 0, DE = the place too
;; Also: INST2 (IMSB8K)
.proc FindFrom
    cmp m
    jz FirstPlace
    jnc Find::Empty

    ;; Finds where to start and how many characters are left.
    ;; Also: INST3 (IMSB8K)
    FirstPlace:
    mov c,a
    mvi b,0
    mov a,m
    sub c
    inr a
    dad b
    mov b,a
    push h
    lhld Address
    inx h
    mov d,m
    inx h
    mov e,m
    inx h
    shld Address
    pop h
    ldax d
    ora a
    jnz CheckPlace
    mvi c,1

    ;; Gives the place.
    ;; Also: INST5 (IMSB8K)
    HavePlace:
    mov a,c
    jmp Functions::FromByte

    ;; Compares the texts here.
    ;; Also: INST6 (IMSB8K)
    CheckPlace:
    xchg
    mov a,b
    cmp m
    jc NotFound
    push b
    push d
    push h
    mov c,m
    xchg

    ;; Compares a character.
    ;; Also: INST8 (IMSB8K)
    NextCharacter:
    inx d
    ldax d
    cmp m
    jnz NextPlace
    inx h
    dcr c
    jnz NextCharacter
    pop h
    pop h
    pop b
    jmp HavePlace

    ;; Goes on a character further.
    ;; Also: INST9 (IMSB8K)
    NextPlace:
    pop d
    pop h
    pop b
    inr c
    inx h
    dcr b
    jnz CheckPlace

    ;; It isn't there.
    ;; Also: INSTA (IMSB8K)
    NotFound:
    mvi c,0
    jmp HavePlace
.endproc

.endscope
