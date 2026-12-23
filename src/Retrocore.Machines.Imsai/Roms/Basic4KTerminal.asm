; retrocore: style=strict
;; 4K BASIC's terminal, for Basic4K.asm. IMSAI's own ports and status bits were other ones, which the source that this
;; one was converted from has as comments: data at 1, status at 0 with bit 6 for a character, and bit 7 for the room for
;; one.

;; The terminal, whose lines go through <LineBuffer>.
.scope Terminal

;; Reads a line into <LineBuffer>, without the spaces at its end. An empty line is asked for again. <RUBOUT> takes back
;; a character, and shows it between colons. <STOP_KEY> gives up the line.
;; In: A = the character to ask with, or 0
;; Out: HL = <LineBuffer>, which has the line and a 0
;; Keeps: B, C, D, E
;; Also: TERMI (IMSB4K)
.proc ReadLine
    sta Prompt
    mvi a,BUFFER_START
    sta LineBuffer - 1

    ;; Asks for a line.
    ;; Also: REIN (IMSB4K)
    Ask:
    lxi h,LineBuffer
    lda Prompt
    ora a
    jz NextCharacter
    call Write
    mvi a,' '
    call Write

    ;; Reads a character. A line feed is not taken.
    ;; Also: TREAD (IMSB4K)
    NextCharacter:
    call WaitForKey
    call Keys::Read
    mov m,a
    mov a,m
    cpi LINE_FEED
    jz NextCharacter
    call Write
    cpi CARRIAGE_RETURN
    jnz NotReturn
    call StartLine

    ;; Ends the line before the spaces at its end.
    ;; Also: CR1 (IMSB4K)
    EndLine:
    mvi m,0
    dcx h
    mov a,m
    cpi ' '
    jz EndLine
    cpi BUFFER_START
    jz Ask
    lxi h,LineBuffer
    ret
.endproc

;; Waits for a character.
;; Keeps: B, C, D, E, H, L
;; Also: TESTI (IMSB4K)
.proc WaitForKey
    in TERMINAL_STATUS
    ani CHARACTER_WAITS
    jz WaitForKey
    ret
.endproc

;; Writes a character, unless <OutputIsOff>.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L
;; Also: TESTO (IMSB4K)
.proc Write
    push psw
    lda OutputIsOff
    ora a
    jnz NotWritten

    ;; Waits until the 8251 has room, which its status bit 0 says.
    ;; Also: TOUT1 (IMSB4K)
    WaitForRoom:
    in TERMINAL_STATUS
    rar
    jnc WaitForRoom
    pop psw
    out TERMINAL_DATA
    ret

    ;; Returns without writing.
    ;; Also: TOUT2 (IMSB4K)
    NotWritten:
    pop psw
    ret
.endproc

;; Starts a line, and gives a teletype time for it.
;; Out: A = <DELAY_CHARACTER>
;; Keeps: B, C, D, E, H, L
;; Also: CRLF (IMSB4K)
.proc StartLine
    xra a
    sta Column
    mvi a,CARRIAGE_RETURN
    call Write
    mvi a,LINE_FEED
    call Write
    push b
    mvi b,2

    ;; Sends a character that does nothing.
    ;; Also: DELAY (IMSB4K)
    NextDelay:
    mvi a,DELAY_CHARACTER
    call Write
    dcr b
    jnz NextDelay
    pop b
    ret
.endproc

;; Goes on with <ReadLine> after any character but <CARRIAGE_RETURN>.
;; In: A = the character, HL = its address
;; Also: NOTCR (IMSB4K)
.proc NotReturn
    cpi RUBOUT
    jnz Keep
    dcx h
    mov a,m
    cpi BUFFER_START
    jz Keep
    mvi a,':'
    call Write
    mov a,m
    call Write
    dcx h
    mvi a,':'
    call Write

    ;; Goes on after the character at HL.
    ;; Also: NOTBS (IMSB4K)
    Keep:
    inx h
    jmp ReadLine::NextCharacter
.endproc

;; Writes <LineBuffer>.
;; Also: TERMO (IMSB4K)
.proc WriteLine
    lxi h,LineBuffer
    ; Falls into WriteText.
.endproc

;; Writes a text up to a 0, which starts a new line, or an <END_OPEN>.
;; In: HL = the text
;; Out: HL = the address of its end
;; Keeps: B, C, D, E
;; Also: OUT1 (IMSB4K)
.proc WriteText
    mov a,m
    cpi END_OPEN
    rz
    cpi NEW_LINE
    jnz NotNewLine
    call StartLine
    jmp NextCharacter

    ;; Writes a character.
    ;; Also: OUT2 (IMSB4K)
    NotNewLine:
    ora a
    jz StartLine
    mov a,m
    call Write
    lda Column
    inr a
    sta Column

    ;; Goes on to the next.
    ;; Also: OUT4 (IMSB4K)
    NextCharacter:
    inx h
    jmp WriteText
.endproc

.endscope

;; Line numbers, as four decimal digits.
.scope LineNumbers

;; Writes a line number as text.
;; In: HL = the number's address, DE = where to write
;; Out: HL = the address after the number, DE = the address after the text
;; Keeps: B, C
;; Also: LINEO (IMSB4K)
.proc Unpack
    call UnpackPair
    ; Falls into UnpackPair for the second pair.
.endproc

;; Writes a pair of digits as text.
;; In: HL = the pair's address, DE = where to write
;; Out: HL = the address after the pair, DE = the address after the text
;; Keeps: B, C
;; Also: LOUT (IMSB4K)
.proc UnpackPair
    mov a,m
    call ShiftRight
    ori '0'
    stax d
    inx d
    mov a,m
    ani DIGIT_MASK
    ori '0'
    stax d
    inx d
    inx h
    ret
.endproc

.endscope

;; The terminal's keys while something else goes on.
.scope Keys

;; Looks at the terminal while a program runs or lists, for <STOP_KEY> and <OUTPUT_KEY>. Any other key is lost.
;; Also: TSTCH (IMSB4K)
.proc Check
    in TERMINAL_STATUS
    ani CHARACTER_WAITS
    rz
    ; Falls into Read.
.endproc

;; Reads the character that waits. <STOP_KEY> goes back for a command, and <OUTPUT_KEY> stops the output or lets it go
;; on.
;; Out: A = the character, or a <LINE_FEED> for <OUTPUT_KEY>
;; Keeps: B, C, D, E, H, L
;; Also: GETCH (IMSB4K)
.proc Read
    in TERMINAL_DATA
    ani CHARACTER_MASK
    cpi OUTPUT_KEY
    jz SwitchOutput
    cpi STOP_KEY
    rnz
    call Terminal::StartLine
    jmp Commands::ReadCommand

    ;; Stops the output, or lets it go on.
    ;; Also: CONTO (IMSB4K)
    SwitchOutput:
    lda OutputIsOff
    xri 1
    sta OutputIsOff
    mvi a,LINE_FEED
    ret
.endproc

.endscope
