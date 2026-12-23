; retrocore: style=strict
;; SOLOS's commands for the terminal and memory, for Solos.asm: TERM, DUMP, ENTR and EXEC.

.scope Commands continued ; TERM, DUMP, ENTR and EXEC

;; What a hexadecimal digit's character is moved by when it is a letter: the characters between `9` and `A`.
LETTER_OFFSET = 'A' - '9' - 1

;; TERM (portin (portout)): turns the Sol into a terminal, until MODE is pressed.
;;
;; Keys go to one pseudo port and what comes from the other goes to the display; both are the serial port when they are
;; left out. The cursor's keys act on the screen here and aren't sent.
;; Also: TERM (SOLSM78)
.proc Terminal
    call OptionalNumber
    sta InputPort
    call OptionalNumber
    sta OutputPort

    ;; Takes a key, if there is one.
    ;; Also: TERM1 (SOLSM78)
    NextKey:
    call KeyboardIn
    jz Receive
    mov b,a
    cpi KEY_MODE
    jz Reset
    jc Send
    call Display::Print             ; a cursor key
    jmp Receive

    ;; Sends the key.
    ;; Also: TOUT (SOLSM78)
    Send:
    call CharacterOut

    ;; Takes a character that has arrived, if there is one. Nulls are dropped.
    ;; Also: TIN (SOLSM78)
    Receive:
    call CharacterIn
    jz NextKey
    ani CHARACTER_MASK
    jz NextKey
    mov b,a

    ; Control characters below ESC would move the cursor or clear the screen, so all but Return and line feed are shown
    ; as the characters the display has for them, by its escape sequence 7. Within an escape sequence they are its
    ; codes and values.
    cpi Ascii::ESC
    jnc Show
    cpi Ascii::CR
    jz Show
    cpi Ascii::LF
    jz Show
    lda EscapeState
    ora a
    jnz Show
    push b
    mvi b,Ascii::ESC
    call Display::Print
    mvi b,7
    call Display::Print
    pop b

    ;; Sends the character to the display.
    ;; Also: TERM2 (SOLSM78)
    Show:
    call Display::Print
    jmp NextKey
.endproc

;; DUMP addr1 (addr2): prints memory in hexadecimal, 16 bytes to a line after their address. Without addr2 it prints one
;; byte.
;; Also: DUMP (SOLSM78)
.proc Dump
    call RequiredNumber
    push h
    call OptionalNumber             ; keeps HL when there is no second address
    pop d
    xchg

    ;; Starts a line. HL is the address, and DE the last one.
    ;; Also: DLOOP (SOLSM78)
    NextLine:
    call NewLine
    call PrintWord
    call PrintBlank
    mvi c,16

    ;; Prints a byte. <PrintByte> uses C, which counts the bytes left in the line.
    ;; Also: DLP1 (SOLSM78)
    NextByte:
    mov a,m
    push b
    call PrintByte

    mov a,l
    sub e
    mov a,h
    sbb d
    jnc NextCommand                 ; which resets the stack

    pop b
    inx h
    dcr c
    jnz NextByte
    jmp NextLine
.endproc

;; Prints HL as four hexadecimal digits and a blank.
;; In: HL = the number
;; Keeps: D, E, H, L
;; Also: ADOUT (SOLSM78)
.proc PrintWord
    mov a,h
    call PrintDigits
    mov a,l
    ; Falls into PrintByte.
.endproc

;; Prints a byte as two hexadecimal digits and a blank, letting the user stop or pause before the blank.
;;
;; MODE returns to <NextCommand>, without the stop of the recorders that <Reset> makes, and a space waits for another
;; key, which may be any, MODE included.
;; In: A = the byte
;; Keeps: D, E, H, L
;; Also: HBOUT (SOLSM78)
.proc PrintByte
    call PrintDigits
    call CharacterIn
    jz PrintBlank
    ani CHARACTER_MASK
    jz NextCommand
    cpi Ascii::SP
    jnz PrintBlank

    ;; Waits for any key.
    ;; Also: WTLP1 (SOLSM78)
    Paused:
    call CharacterIn
    jz Paused
    ; Falls into PrintBlank.
.endproc

;; Prints a blank.
;; Also: BOUT (SOLSM78)
.proc PrintBlank
    mvi b,Ascii::SP
    jmp CharacterOut
.endproc

;; Prints a byte as two hexadecimal digits.
;; In: A = the byte
;; Keeps: D, E, H, L
;; Also: HEOUT (SOLSM78)
.proc PrintDigits
    mov c,a
    rrc
    rrc
    rrc
    rrc
    call PrintDigit
    mov a,c
    ; Falls into PrintDigit.
.endproc

;; Prints the low four bits of a byte as a hexadecimal digit.
;; In: A = the byte
;; Keeps: D, E, H, L
;; Also: HEOU1 (SOLSM78)
.proc PrintDigit
    ani $0F
    adi '0'
    cpi '9' + 1
    jc PrintCharacter
    adi LETTER_OFFSET
    ; Falls into PrintCharacter.
.endproc

;; Prints the character in A.
;; In: A = the character
;; Keeps: D, E, H, L
;; Also: OUTH (SOLSM78)
.proc PrintCharacter
    mov b,a
    jmp CharacterOut
.endproc

;; ENTR addr: stores the numbers the user types from an address on, until a `/`.
;;
;; Each line, after a `:`, has numbers with up to two blanks between them; of each its low byte is stored. A number with
;; a colon after it is a new address.
;; Also: ENTER (SOLSM78)
.proc Enter
    call RequiredNumber
    push h                          ; the address stays on the stack
    xra a
    sta OutputPort

    ;; Reads a line, which starts in column 1 after the colon.
    ;; Also: ENLOP (SOLSM78)
    NextLine:
    call NewLine
    mvi b,':'
    call ReadLine::Echo
    call Display::HideCursor
    mvi c,1
    call Display::CursorRowAddress
    xchg

    ;; Takes the next number. Three blanks end the line.
    ;; Also: ENLO1 (SOLSM78)
    NextNumber:
    mvi c,3
    call SkipBlanks::NextCharacter
    jz NextLine
    cpi '/'
    jz Reset
    call ParseNumber
    cpi ':'
    jz NewAddress

    mov a,l
    pop h
    mov m,a
    inx h
    push h
    jmp NextNumber

    ;; Puts the number in place of the address.
    ;; Also: ENLO3 (SOLSM78)
    NewAddress:
    xthl
    inx d
    jmp NextNumber
.endproc

;; EXEC addr: runs the program at an address. A return from it comes back to SOLOS's commands.
;; Also: EXEC (SOLSM78)
.proc Execute
    call RequiredNumber
    ; Falls into Run.
.endproc

;; Runs a program, passing it the start of the ROM, and so of the entry points, in HL.
;; In: HL = the program's address
;; Also: EXEC1 (SOLSM78)
.proc Run
    push h
    lxi h,Start
    ret
.endproc

.endscope
