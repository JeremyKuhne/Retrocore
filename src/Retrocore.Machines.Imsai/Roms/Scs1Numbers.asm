; retrocore: style=strict
;; The Self-Contained System's numbers and texts, read and shown, for Scs1.asm.

;; Numbers read from text, and numbers and texts shown.
.scope Numbers

;; Reads a decimal number. One above 65535 loses what is above 16 bits.
;; In: BC = its digits, with a 0 after them
;; Out: HL = the number, carry = set if a character isn't a digit, BC = the character that ended it
;; Also: ADEC (SCS76)
.proc ReadDecimal
    lxi h,0

    ;; Adds the next digit to ten times the number.
    ;; Also: ADE1 (SCS76)
    NextDigit:
    ldax b
    ora a
    rz
    mov d,h
    mov e,l
    dad h
    dad h
    dad d
    dad h
    sui '0'
    cpi 10
    cmc
    rc
    mov e,a
    mvi d,0
    dad d
    inx b
    jmp NextDigit
.endproc

;; Reads a hexadecimal number. One above $FFFF loses what is above 16 bits. The characters from : to @ count as 3 to 9.
;; In: BC = its digits, with a 0 after them
;; Out: HL = the number, carry = set for a character below 0 or above F, BC = the character that ended it
;; Keeps: D, E
;; Also: AHEX (SCS76)
.proc ReadHex
    lxi h,0

    ;; Adds the next digit to 16 times the number.
    ;; Also: AHE1 (SCS76)
    NextDigit:
    ldax b
    ora a
    rz
    dad h
    dad h
    dad h
    dad h
    call DigitValue
    cpi 16
    cmc
    rc
    add l
    mov l,a
    inx b
    jmp NextDigit
.endproc

;; Works out a hexadecimal digit's value.
;; In: A = the digit, 0 to 9 or a letter
;; Out: A = its value, above 15 for a letter above F
;; Keeps: B, C, D, E, H, L
;; Also: AHS1 (SCS76)
.proc DigitValue
    sui '0'
    cpi 10
    rc
    sui LETTER_OFFSET
    ret
.endproc

;; How much further on A is from 9 than the next character.
LETTER_OFFSET = 'A' - '9' - 1

;; Shows a byte as two hexadecimal digits.
;; In: A = the byte
;; Out: HL = the second digit's address in <Digits>
;; Keeps: C, D, E
;; Also: HOUT (SCS76)
.proc ShowByte
    call StoreHex

    ;; Shows the two characters in <Digits>.
    ShowDigits:
    lxi h,Digits

    ;; Shows the first.
    ;; Also: CHOT (SCS76)
    ShowPair:
    mov b,m
    call Console::Write
    inx h
    mov b,m
    call Console::Write
    ret
.endproc

;; Shows a byte as two hexadecimal digits and a space.
;; In: A = the byte
;; Out: HL = the second digit's address in <Digits>
;; Keeps: C, D, E
;; Also: HOTB (SCS76)
.proc ShowByteAndSpace
    call ShowByte
    call ShowSpace
    ret
.endproc

;; Shows a byte as three decimal digits. Nothing here uses it.
;; In: A = the byte
;; Keeps: C, D, E
;; Also: DOUT (SCS76)
.proc ShowDecimal
    call StoreDecimal
    call ShowByte::ShowDigits
    inx h
    mov b,m
    call Console::Write
    ret
.endproc

;; Shows a space.
;; Out: A = a space, B = the same
;; Keeps: C, D, E, H, L
;; Also: BLK1 (SCS76)
.proc ShowSpace
    mvi b,' '
    call Console::Write
    ret
.endproc

;; Steps <FirstValue> on, and finds out if it had reached <SecondValue>.
;; Out: carry = set if it was there or past it, HL = <FirstValue>'s new value
;; Keeps: B, C, D, E
;; Also: ACHK (SCS76)
.proc NextAddress
    lhld FirstValue
    lda SecondValue + 1
    cmp h
    jnz Step
    lda SecondValue
    cmp l
    jnz Step
    stc

    ;; Steps on, which leaves the flags.
    ;; In: HL = <FirstValue>'s value
    ;; Also: ACH1 (SCS76)
    Step:
    inx h
    shld FirstValue
    ret
.endproc

;; Shows a text.
;; In: HL = the text, with a Return after it, which isn't shown
;; Out: HL = the Return's address, A = <RETURN>, B = the same, zero = set
;; Keeps: C, D, E
;; Also: SCRN (SCS76)
.proc ShowText
    mov b,m
    mvi a,RETURN
    cmp b
    rz
    call Console::Write
    inx h
    jmp ShowText
.endproc

;; Puts a byte's two hexadecimal digits in <Digits>.
;; In: A = the byte
;; Out: HL = the second digit's address, A = the second digit, B = the byte
;; Keeps: C, D, E
;; Also: BINH (SCS76)
.proc StoreHex
    lxi h,Digits

    ;; Puts them somewhere else.
    ;; In: A = the byte, HL = where the first goes
    At:
    mov b,a
    rar
    rar
    rar
    rar
    call HexDigit
    mov m,a
    inx h
    mov a,b
    call HexDigit
    mov m,a
    ret
.endproc

;; Works out the digit of a byte's low four bits.
;; In: A = the byte
;; Out: A = the digit, 0 to 9 or A to F
;; Keeps: B, C, D, E, H, L
;; Also: BIN1 (SCS76)
.proc HexDigit
    ani $0F
    adi '0'
    cpi '9' + 1
    rc
    adi LETTER_OFFSET
    ret
.endproc

;; Puts a byte's three decimal digits in memory, from <Digits> into the byte after it. Only <ShowDecimal> uses it.
;; In: A = the byte
;; Out: HL = the last digit's address, A = the last digit
;; Keeps: C, D, E
;; Also: BIND (SCS76)
.proc StoreDecimal
    lxi h,Digits
    mvi b,100
    call CountInto
    mvi b,10
    call CountInto
    adi '0'
    mov m,a
    ret
.endproc

;; Works out a decimal digit by subtracting.
;; In: A = the number, B = 100 or 10, HL = where the digit goes
;; Out: A = what is left, HL = the address after the digit
;; Keeps: B, C, D, E
;; Also: BID1 (SCS76)
.proc CountInto
    mvi m,'0' - 1

    ;; Takes B away once more.
    Again:
    inr m
    sub b
    jnc Again
    add b
    inx h
    ret
.endproc

.endscope
