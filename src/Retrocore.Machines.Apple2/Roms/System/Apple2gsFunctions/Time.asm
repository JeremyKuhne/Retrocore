; retrocore: style=strict
;; The Monitor's "=T" command, $A831-$A8D2: shows the time, or sets the clock; and <ToDecimal>, $A8D3-$A8FB.

;; The numbers of a time: the month, day, year, hour, minute and second.
TIME_NUMBERS = 6

;; The index of the year in a time.
TIME_YEAR = 2

;; The first year of the 1900s: a lower one is in the 2000s.
FIRST_1900S_YEAR = 40

;; The characters of the Toolbox's time.
TIME_LENGTH = 20

;; The code <ReadNumber> returns for a carriage return.
CODE_RETURN = $C6

;; Shows the time, and sets the clock when "=" and a time follow: month, day, year, hour, minute and second. A time
;; with fewer numbers rings the bell.
.proc SetTime
    jsr PrintTime
    ldy CommandPosition
    lda InputBuffer,y
    cmp #'='
.if ROM_VERSION = 3
    bne ShowProgramScreen::Done
.else
    bne PrepareRun::Done
.endif
    inc CommandPosition

    ; The input line's first character counts the numbers.
    stz InputBuffer

    ;; Reads a number.
    NextNumber:
    ldy CommandPosition
    jsr ReadNumber
    sty CommandPosition
    cmp #CODE_RETURN
    beq LastNumber
    jsr ToDecimal
    beq NextNumber
    pha

    ; The clock's months and days start at 0.
    lda InputBuffer
    cmp #TIME_YEAR
    bcs Year
    plx
    dex
    phx

    ;; Its years count from 1900.
    Year:
    cmp #TIME_YEAR
    bne CountNumber
    pla
    cmp #FIRST_1900S_YEAR
    bcs HaveYear
    clc
    adc #100

    ;; The year.
    HaveYear:
    pha
    lda InputBuffer

    ;; Counts the number. A seventh sets the clock too, with the last six, and leaves the first on the stack.
    CountNumber:
    cmp #TIME_NUMBERS
    bcs WriteTime
    inc InputBuffer
    bra NextNumber

    ;; The number before the return.
    LastNumber:
    jsr ToDecimal
    beq CheckCount
    pha
    inc InputBuffer

    ;; Checks that there are enough, or drops them and rings the bell.
    CheckCount:
    ldx InputBuffer
    cpx #TIME_NUMBERS
    bcs WriteTime

    ;; Drops one.
    DropNumber:
    txa
    beq Reject
    pla
    dex
    bra DropNumber

    ;; Rings the bell.
    Reject:
    jsr RingBell
    jmp SetValue::Leave

    ;; Sets the clock with the numbers pushed, and shows it.
    WriteTime:
    rep #%00110000
    .i16
    ldx #TOOL_WRITE_TIME
    jsl ToolDispatcher
    sep #%00110000
    .i8
    jsr PrintTime
    jmp SetValue::Leave
.endproc

;; Prints the date and time on a line of its own, as the Control Panel's settings have them.
.proc PrintTime
    jsr CallReturn
    lda #MESSAGE_TIME
    jsr PrintMessage
    php
    sei
    pea .bankbyte(TimeText)
    pea TimeText & $FFFF
    rep #%00110000
    .i16
    ldx #TOOL_READ_ASCII_TIME
    jsl ToolDispatcher
    sep #%00110000
    .i8
    ldx #0

    ;; Prints a character.
    NextCharacter:
    lda TimeText,x
    phx
    jsr CallCharacterOut
    plx
    inx
    cpx #TIME_LENGTH
    bcc NextCharacter
    plp
    jmp CallReturn
.endproc

;; Makes the number typed, whose digits <ReadNumber> took for hexadecimal, the two-digit decimal number it is.
;; In: Address2 = the number
;; Out: A = Address2 = the number, zero = set when no digit was typed
.proc ToDecimal
    lda NumberDigits
    php
    lda Address2
    pha
    and #%00001111
    sta Address2
    pla
    jsr HighNibble
    tax
    jsr AddTens
    lda Address2
    plp
    rts
.endproc

;; Adds X tens to the number at <Address2>, for <ToDecimal>.
;; In: X = the tens
.proc AddTens
    lda #10
    sta Address1

    ;; Adds ten.
    AddTen:
    lda Address1
    clc
    dex
    bmi Done
    adc Address2
    sta Address2
    bra AddTen

    ;; Returns.
    Done:
    rts
.endproc
