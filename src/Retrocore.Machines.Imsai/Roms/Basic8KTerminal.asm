; retrocore: style=strict
;; 8K BASIC's terminal, for Basic8K.asm.

;; Reads a line into <LineBuffer>. An empty one is asked for again, and the spaces at its end are left out, both unless
;; <KeepsLine> is on.
;; In: A = the character to ask with
;; Out: HL = the line, or with <KeepsLine> its end
;; Also: TERMI (IMSB8K)
.proc ReadLine
    sta Prompt

    ;; Shows the character, and a space after a ?.
    ;; Also: REIN (IMSB8K)
    Restart:
    lxi h,LineBuffer
    mvi m,0
    inx h
    lda Prompt
    call ShowCharacter
    cpi '?'
    jnz ReadKey
    mvi a,' '
    call ShowCharacter
    ; Falls into ReadKey.
.endproc

;; Waits for a key, and puts it at HL. A return ends the line.
;; Also: TREAD (IMSB8K)
.proc ReadKey
    in TERMINAL_STATUS
    ani CHARACTER_WAITS
    jz ReadKey
    call ReadCharacter
    mov m,a
    cpi LINE_FEED
    jz ReadKey
    cpi CARRIAGE_RETURN
    jnz TakeKey
    lda TapeMode
    rar
    cnc StartLine

    ;; Ends the line, with a 0 over its last space too.
    ;; Also: CR1 (IMSB8K)
    EndLine:
    mvi m,0
    lda KeepsLine
    ora a
    rnz
    dcx h
    mov a,m
    cpi ' '
    jz EndLine
    ora a
    jz ReadLine::Restart
    lxi h,LineBuffer + 1
    ret
.endproc

;; Sends a character to the terminal, once it is ready.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L
;; Also: TESTO (IMSB8K)
.proc ShowCharacter
    push psw

    ;; Waits. Bit 0 of the status says that the terminal is ready. 9K BASIC has room here for a call of a routine of the
    ;; owner's.
    ;; Also: TEST1 (IMSB8K)
    Wait:
    in TERMINAL_STATUS
    rar
    jnc Wait
    pop psw
    out TERMINAL_DATA
.if LARGE
    .byte 0, 0, 0
.endif
    ret
.endproc

;; Starts a new line.
;; Out: A = 0, B = $FF
;; Keeps: C, D, E, H, L
;; Also: CRLF (IMSB8K)
.proc StartLine
    mvi a,CARRIAGE_RETURN
    call ShowCharacter
    mvi a,LINE_FEED
    call ShowCharacter
    mvi a,DELAY_CHARACTER
    mvi b,DELAY_CHARACTER - 5

    ;; Sends five rubouts, for the time that a teletype's carriage needs.
    ;; Also: PAUZ (IMSB8K)
    Delay:
    call ShowCharacter
    inr b
    cmp b
    jnz Delay
    xra a
    sta Column
    ret
.endproc

;; Takes a key that isn't a return: <LINE_KEY>, a <RUBOUT> or a character.
;; In: A = the key, HL = its place, where it is already
;; Also: NOTCR (IMSB8K)
.proc TakeKey
    cpi LINE_KEY
    jnz CheckRubout
    call ShowControl
    call StartLine
    jmp ReadLine::Restart

    ;; Takes back a character for a <RUBOUT>, and shows it between two backslashes.
    ;; Also: NOTCO (IMSB8K)
    CheckRubout:
    cpi RUBOUT
    jnz CheckBackspace
    lda TapeMode
    rar
    jc ReadKey
    dcx h
    mov a,m
    ora a
    jz NextKey
    mvi a,'\'
    call ShowCharacter
    mov a,m
    call ShowCharacter
    mvi a,'\'
    call ShowCharacter
    jmp ReadKey

    ;; In 9K BASIC, takes back a character for a <BACKSPACE> too, and takes it off the screen. At the line's start the
    ;; key is ignored.
    ;; Also: NOTBS (IMSB8K)
    CheckBackspace:
.if LARGE
    cpi BACKSPACE
    jnz ShowKey
    dcx h
    mov a,m
    ora a
    jz NextKey
    push h
    lxi h,EraseText
    call ShowText
    pop h
    jmp ReadKey
.endif

    ;; Shows the character, unless it is from the paper tape.
    ;; Also: NOTCH (IMSB8K)
    ShowKey:
    lda TapeMode
    rar
    jc NextKey
    mov a,m
    call ShowCharacter

    ;; Goes on after it, or for a key that took back nothing, at the line's start again.
    ;; Also: ECHO (IMSB8K)
    NextKey:
    inx h
    jmp ReadKey
.endproc

;; Shows <LineBuffer>.
;; Also: TERMO (IMSB8K)
.proc ShowLine
    lda OutputIsOff
    ora a
    rnz
    lxi h,LineBuffer
    ; Falls into ShowText.
.endproc

;; Shows a text, and starts a new line after it if it ends in a 0.
;; In: HL = the text
;; Also: OT1 (IMSB8K), TERMM (IMSB8K)
.proc ShowText
    mov a,m
    cpi END_OPEN
    rz
    cpi NEW_LINE
    jnz CheckEnd
    call StartLine
    jmp NextCharacter

    ;; Shows a character, and counts it.
    ;; Also: OT2 (IMSB8K)
    CheckEnd:
    ora a
    jz StartLine
    mov a,m
    call ShowCharacter
    lda Column
    inr a
    sta Column

    ;; Goes to the next.
    ;; Also: OT4 (IMSB8K)
    NextCharacter:
    inx h
    jmp ShowText
.endproc

;; Goes to the next tab stop, one every 14 columns, or to the next line from column 56 on.
;; Also: TABST (IMSB8K)
.proc SkipToTab
    lda OutputIsOff
    ora a
    rnz
    lda Column
    cpi 4 * TAB_WIDTH
    jnc StartLine
    mov b,a
    xra a

    ;; Looks for the first stop after the column.
    ;; Also: TBLP (IMSB8K)
    NextStop:
    cmp b
    jz AddWidth
    jnc Advance

    ;; Goes to the next stop.
    ;; Also: TBLP2 (IMSB8K)
    AddWidth:
    adi TAB_WIDTH
    jmp NextStop

    ;; Finds how many spaces are needed.
    ;; Also: TBON (IMSB8K)
    Advance:
    sta Column
    sub b
    mov b,a

    ;; Shows them.
    ;; Also: TBSPA (IMSB8K)
    ShowSpace:
    mvi a,' '
    call ShowCharacter
    dcr b
    rz
    jmp ShowSpace
.endproc

;; The columns from a tab stop to the next.
TAB_WIDTH = 14

;; Writes a line number, without zeros at its start.
;; In: HL = its two bytes, DE = where to write
;; Out: HL = the address after it, DE = the end of what is written
;; Keeps: B, C
;; Also: LINEO (IMSB8K)
.proc WriteLineNumber
    push b
    mvi b,1
    call WritePair
    call WritePair
    pop b
    ret
.endproc

;; Writes two digits. The zeros are left out as long as B is 1.
;; Also: LOUT (IMSB8K)
.proc WritePair
    mov a,m
    ani $F0
    rar
    rar
    rar
    rar
    jnz FirstDigit
    ora b
    jnz CheckSecond

    ;; Writes the first.
    ;; Also: NOTZ1 (IMSB8K)
    FirstDigit:
    mvi b,0
    ori $30
    stax d
    inx d

    ;; Looks at the second.
    ;; Also: Z1 (IMSB8K)
    CheckSecond:
    mov a,m
    ani DIGIT_MASK
    jnz SecondDigit
    ora b
    jnz End

    ;; Writes the second.
    ;; Also: NOTZ2 (IMSB8K)
    SecondDigit:
    mvi b,0
    ori $30
    stax d
    inx d

    ;; Goes to the next byte.
    ;; Also: Z2 (IMSB8K)
    End:
    inx h
    ret
.endproc

;; Looks for a key while the program runs: <STOP_KEY> ends it, and <OUTPUT_KEY> stops the output or lets it go on.
;; Another key is lost.
;; Also: TSTCC (IMSB8K)
.proc PollKeys
    in TERMINAL_STATUS
    ani CHARACTER_WAITS
    rz
    ; Falls into ReadCharacter.
.endproc

;; Reads the character that waits, and does what those two keys say.
;; Out: A = the character, or for <OUTPUT_KEY> the new <OutputIsOff>, which <ReadKey> puts in the line
;; Also: GETCH (IMSB8K)
.proc ReadCharacter
    in TERMINAL_DATA
    ani CHARACTER_MASK
    cpi STOP_KEY
    jnz CheckOutputKey
    call ShowControl
    lda IsCommand
    ora a
    jnz Commands::ReadKeys
    lxi h,StopText
    call ShowText
    call ShowLineNumber
    jmp Commands::ReadKeys

    ;; Turns the output around.
    ;; Also: TSTC1 (IMSB8K)
    CheckOutputKey:
    cpi OUTPUT_KEY
    rnz
    call ShowControl
    lda OutputIsOff
    xri 1
    sta OutputIsOff
    ret
.endproc

;; Shows a control key as a ^ and its letter.
;; In: A = the key
;; Keeps: B, C, D, E, H, L
;; Also: PRCNT (IMSB8K)
.proc ShowControl
    push psw
    mvi a,'^'
    call ShowCharacter
    pop psw
    adi CONTROL_LETTER
    jmp ShowCharacter
.endproc
