; retrocore: style=strict
;; The Miscellaneous Tools' calls for the time ($91D7-$967B). The clock chip counts the seconds since the start of
;; 1904, a leap year, so every fourth year from it is one. The chip's count ends in 2040.

;; ReadTimeHex: reads the time into the 8 bytes of the caller's result. Days and months count from 0, the weekday from
;; 1 for Sunday, and the year from 1900.
;;
;; The month comes from the day of the year by a division: from March on, a month starts about 30.6 days after the one
;; before it. 3919/128 is 30.6.
;; Out: A = 0 or the error, carry = set for an error
;; Uses: TimeWork
.proc ReadTimeHex
    ;; The result's second.
    Second = $0B

    ;; The result's minute.
    Minute = $0C

    ;; The result's hour.
    Hour = $0D

    ;; The result's year, from 1900.
    Year = $0E

    ;; The result's day of the month, from 0.
    Day = $0F

    ;; The result's month, from 0.
    Month = $10

    ;; The result's weekday, 1 for Sunday. The byte before it stays as it was.
    Weekday = $12

    sep #%00110000
    .a8
    .i8
    jsl ReadTimeVector
    rep #%00110000
    .a16
    .i16
    bcc HaveTime
    ldx #ERROR_CLOCK_FAILED
    jmp Return0::WithError

    ;; <ClockTime> has the seconds.
    HaveTime:
    php
    sei
    phb
    pea (BANK_E1 >> 8) | (BANK_E1 >> 16)
    plb
    plb
    phd
    tsc
    tcd
    pea 0
    pea 0
    pea 0
    pea 0
    lda a:ClockTime + 2
    pha
    lda a:ClockTime
    pha
    pea SECONDS_OF_DAY >> 16
    pea SECONDS_OF_DAY & $FFFF
    jsl FIRMWARE_BANK + CallLongDivide

    ; The quotient is the days, and the rest the seconds of this day.
    pla
    sta a:TimeWork
    sta a:TimeWork + 8
    pla
    sta a:TimeWork + 2
    sta a:TimeWork + 10
    pla
    sta a:TimeWork + 4
    pla
    sta a:TimeWork + 6

    ; Four times the days, by the days of four years, gives the years.
    asl a:TimeWork + 8
    rol a:TimeWork + 10
    asl a:TimeWork + 8
    rol a:TimeWork + 10
    pea 0
    pea 0
    pea 0
    pea 0
    lda a:TimeWork + 10
    pha
    lda a:TimeWork + 8
    pha
    pea 0
    pea DAYS_OF_FOUR_YEARS
    jsl FIRMWARE_BANK + CallLongDivide
    clc
    pla
    sta a:TimeWork + 8
    adc #CLOCK_YEAR - 1900
    sep #%00100000
    .a8
    sta Year
    rep #%00100000
    .a16
    clc
    lda a:TimeWork + 8
    adc #CLOCK_YEAR
    sta a:TimeWork + 8
    pla
    sta a:TimeWork + 10

    ; The days of January and February, in a leap year one more.
    lda #31 + 28
    sta a:TimeWork + 12
    stz a:TimeWork + 14
    lda #3
    and a:TimeWork + 8
    bne GetDayOfYear
    inc a:TimeWork + 12

    ;; Has the days of January and February in <TimeWork>'s fourth long.
    GetDayOfYear:
    ; The rest is four times the day of the year.
    pla
    sta a:TimeWork + 8
    pla
    sta a:TimeWork + 10
    lsr a:TimeWork + 10
    ror a:TimeWork + 8
    lsr a:TimeWork + 10
    ror a:TimeWork + 8

    ; The month's first part: 1 in January and February, and 3 after, whose days the correction takes off.
    lda #1
    sta a:TimeWork + 16
    lda a:TimeWork + 8
    cmp a:TimeWork + 12
    bcc Scale
    inc a:TimeWork + 16
    inc a:TimeWork + 16
    sec
    lda a:TimeWork + 8
    sbc a:TimeWork + 12
    sta a:TimeWork + 8
    lda a:TimeWork + 10
    sbc a:TimeWork + 14
    sta a:TimeWork + 10

    ;; The day counts from the start of January, or from that of March for a day after February.
    Scale:
    ldy #7

    ;; Multiplies the day by 128.
    Double:
    asl a:TimeWork + 8
    rol a:TimeWork + 10
    dey
    bne Double

    ; The day and the rounding.
    pea 0
    pea 0
    clc
    lda #MONTH_ROUNDING
    adc a:TimeWork + 8
    sta a:TimeWork + 8
    pha
    lda #0
    adc a:TimeWork + 10
    sta a:TimeWork + 10
    pea MONTH_DAYS_SCALED
    jsl FIRMWARE_BANK + CallUDivide
    clc
    pla
    adc a:TimeWork + 16
    sta a:TimeWork + 10
    sep #%00100000
    .a8
    dec a
    sta Month
    rep #%00100000
    .a16
    pla
    ldy #7

    ;; Divides the rest by 128, which is the day of the month.
    Halve:
    lsr a
    dey
    bne Halve
    sep #%00100000
    .a8
    sta Day
    rep #%00100000
    .a16

    ; The seconds of the day by an hour's.
    pea 0
    pea 0
    pea 0
    pea 0
    lda a:TimeWork + 6
    pha
    lda a:TimeWork + 4
    pha
    pea 0
    pea SECONDS_OF_HOUR
    jsl FIRMWARE_BANK + CallLongDivide
    pla
    plx
    sep #%00100000
    .a8
    sta Hour
    rep #%00100000
    .a16
    pla
    plx

    ; The rest by a minute's.
    pea 0
    pea 0
    pha
    pea 60
    jsl FIRMWARE_BANK + CallUDivide
    pla
    sep #%00100000
    .a8
    sta Minute
    pla
    sta Second
    pla
    rep #%00110000
    .a16

    ; The weekday, from the days and the day that 1904 started with.
    pea 0
    pea 0
    pea 0
    pea 0
    clc
    lda #CLOCK_WEEKDAY
    adc TimeWork
    tax
    lda #0
    adc TimeWork + 2
    pha
    phx
    pea 0
    pea 7
    jsl FIRMWARE_BANK + CallLongDivide
    pla
    pla
    pla
    inc a
    plx
    sep #%00100000
    .a8
    sta Weekday
    rep #%00100000
    .a16
    pld
    plb
    plp
    jmp Return0
.endproc

;; Calls <LongDivide>, which wants the return addresses that the dispatcher leaves.
.proc CallLongDivide
    jsl FIRMWARE_BANK + LongDivide
    rtl
.endproc

;; Calls <UDivide> in the same way.
.proc CallUDivide
    jsl FIRMWARE_BANK + UDivide
    rtl
.endproc

;; WriteTimeHex: sets the clock. The day has to be one of its month, but the code does not check the month, the hour,
;; the minute or the second.
;; Out: A = 0 or the error, carry = set for an error
;; Uses: TimeWork
.proc WriteTimeHex
    ;; The second.
    Second = $0B

    ;; The minute.
    Minute = $0C

    ;; The hour.
    Hour = $0D

    ;; The year, from 1900.
    Year = $0E

    ;; The day of the month, from 0.
    Day = $0F

    ;; The month, from 0.
    Month = $10

    php
    sei
    phb
    pea (BANK_E1 >> 8) | (BANK_E1 >> 16)
    plb
    plb
    phd
    tsc
    tcd
    sep #%00110000
    .a8
    .i8
    phb
    phk
    plb
    ldy Month
    lda Year
    and #3
    bne CheckDay
    cpy #1
    bne CheckDay
    ldy #LEAP_FEBRUARY

    ;; Has the month's place in <MonthLengths>.
    CheckDay:
    lda Day
    cmp a:MonthLengths,y
    rep #%00110000
    .a16
    .i16
    bcc GetSeconds
    plb
    pld
    plb
    plp
.if ROM_VERSION = 0
    ; A bug of Apple's: the error should be <ERROR_BAD_PARAMETER>, but this is the Tool Locator's for a missing set.
    ldx #1
.else
    ldx #ERROR_BAD_PARAMETER
.endif
    jmp Return6::WithError

    ;; Makes the seconds of the day.
    GetSeconds:
    plb
    pea 0
    pea 0
    pea 0
    pea 0
    lda Hour
    and #$FF
    pha
    pea 60
    jsl FIRMWARE_BANK + CallMultiply
    clc
    lda Minute
    and #$FF
    adc 1,s
    sta 1,s
    lda #0
    adc 3,s
    sta 3,s
    pla
    plx
    pha
    pea 60
    jsl FIRMWARE_BANK + CallMultiply
    clc
    lda Second
    and #$FF
    adc 1,s
    sta 1,s
    lda #0
    adc 3,s
    sta 3,s
    pla
    sta a:TimeWork
    pla
    sta a:TimeWork + 2
    lda Day
    and #$FF
    sta a:TimeWork + 4
    stz a:TimeWork + 6
    lda Month
    and #$FF
    inc a
    sta a:TimeWork + 8
    stz a:TimeWork + 10
    lda Year
    and #$FF
    clc
    adc #1900
    sta a:TimeWork + 12
    sta a:TimeWork + 16
    stz a:TimeWork + 14
    stz a:TimeWork + 18

    ; The days of the years before this one: 1,461 for four, and a leap year first.
    sec
    lda a:TimeWork + 12
    sbc #CLOCK_YEAR
    sta a:TimeWork + 12
    pea 0
    pea 0
    pha
    pea DAYS_OF_FOUR_YEARS
    jsl FIRMWARE_BANK + CallMultiply
    clc
    lda #3
    adc 1,s
    sta 1,s
    lda #0
    adc 3,s
    lsr a
    sta 3,s
    lda 1,s
    ror a
    sta 1,s
    lda 3,s
    lsr a
    sta 3,s
    sta a:TimeWork + 14
    lda 1,s
    ror a
    sta 1,s
    sta a:TimeWork + 12
    pla
    clc
    adc a:TimeWork + 4
    sta a:TimeWork + 4
    pla
    adc a:TimeWork + 6
    sta a:TimeWork + 6

    ; The month, from 0.
    dec a:TimeWork + 8
    lda a:TimeWork + 8
    cmp #2
    bcc AddMonths
    dec a:TimeWork + 8
    dec a:TimeWork + 8
    lda #31 + 28
    sta a:TimeWork + 12
    lda a:TimeWork + 16
    and #3
    bne AddFebruary
    inc a:TimeWork + 12

    ;; Adds the days of January and February.
    AddFebruary:
    clc
    lda a:TimeWork + 12
    adc a:TimeWork + 4
    sta a:TimeWork + 4

    ;; Adds the days of the months from the year's start, or from the start of March.
    AddMonths:
    ; 3917/128 days for each month, 30.6, rounded.
    pea 0
    pea 0
    lda a:TimeWork + 8
    pha
    lda #MONTH_DAYS_SCALED - 2
    pha
    jsl FIRMWARE_BANK + CallMultiply
    clc
    lda #MONTH_ROUNDING_BACK
    adc 1,s
    sta 1,s
    lda #0
    adc 3,s
    sta 3,s
    pla
    sta a:TimeWork + 8
    pla
    sta a:TimeWork + 10
    ldy #7

    ;; Divides by 128.
    Halve:
    lsr a:TimeWork + 10
    ror a:TimeWork + 8
    dey
    bne Halve
    clc
    lda a:TimeWork + 4
    adc a:TimeWork + 8
    sta a:TimeWork + 4
    lda a:TimeWork + 6
    adc a:TimeWork + 10
    sta a:TimeWork + 6

    ; The days in seconds.
    pea 0
    pea 0
    pea SECONDS_OF_DAY / 2
    lda a:TimeWork + 4
    pha
    jsl FIRMWARE_BANK + CallMultiply
    lda 1,s
    asl a
    sta 1,s
    lda 3,s
    rol a
    sta 3,s
    clc
    pla
    adc a:TimeWork
    sta a:ClockNewTime
    pla
    adc a:TimeWork + 2
    sta a:ClockNewTime + 2
    sep #%00110000
    .a8
    .i8
    jsl WriteTimeVector
    rep #%00110000
    .a16
    .i16
    pld
    plb

    ; The carry goes through A, because plp takes the old one back.
    rol a
    plp
    ror a
    bcs Failed
    jmp Return6

    ;; The clock chip did not take it.
    Failed:
    ldx #ERROR_CLOCK_FAILED
    jmp Return6::WithError
.endproc

;; Calls <Multiply>, which wants the return addresses that the dispatcher leaves.
.proc CallMultiply
    jsl FIRMWARE_BANK + Multiply
    rtl
.endproc

;; The days of the months, and after them those of February in a leap year.
MonthLengths:
    .byte 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31, 29

;; ReadAsciiTime: writes the date and the time as 20 characters with their high bit set, in the order and with the
;; hours that the Control Panel has. "12/31/86 11:59:59 PM" has all of them.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadAsciiTime
    ;; Where the characters go.
    Buffer = $0A

    ;; The time from <ReadTimeHex>, on the stack.
    Second = $03

    ;; The minute.
    Minute = $04

    ;; The hour.
    Hour = $05

    ;; The year, from 1900.
    Year = $06

    ;; The day of the month, from 0.
    Day = $07

    ;; The month, from 0.
    Month = $08

    phb
    phd
    tsc
    tcd
    pea 0
    pea 0
    pea 0
    pea 0
    jsl FIRMWARE_BANK + CallReadTimeHex
    bcc HaveTime
    jmp Failed

    ;; Has the time on the stack.
    HaveTime:
    ldx Buffer
    sep #%00100000
    .a8
    lda Buffer + 2
    pha
    plb
    phd
    tsc
    tcd
    lda #' ' | ASCII_HIGH_BIT
    sta a:8,x
    sta a:17,x
    lda SettingTimeFormat
    rep #%00100000
    .a16
    php
    ldy #SPACES_TEXT
    lda Hour
    plp
    bne WriteDigits
    ldy #MORNING_TEXT
    and #$FF
    cmp #12
    bcc CheckAfternoon
    ldy #AFTERNOON_TEXT

    ;; Takes 12 off the hours from 13 on.
    CheckAfternoon:
    cmp #13
    bcc CheckMidnight
    sec
    sbc #12
    bra WriteDigits

    ;; The hour 0 is 12 AM.
    CheckMidnight:
    cmp #0
    bne WriteDigits
    lda #12

    ;; Writes the numbers. Y has the last two characters.
    WriteDigits:
    jsr GetTwoDigits
    sta a:9,x
    tya
    sta a:18,x

    ; The minutes and seconds.
    lda Minute
    jsr GetTwoDigits
    sta a:12,x
    lda Second
    jsr GetTwoDigits
    sta a:15,x

    ; The month and day, from 1.
    lda Month
    inc a
    jsr GetTwoDigits
    sta a:0,x
    lda Day
    inc a
    jsr GetTwoDigits
    sta a:3,x
    lda Year
    jsr GetTwoDigits
    sta a:6,x
    sep #%00100000
    .a8
    lda #':' | ASCII_HIGH_BIT
    sta a:11,x
    sta a:14,x
    lda #'/' | ASCII_HIGH_BIT
    sta a:2,x
    sta a:5,x
    ldy #' ' | ASCII_HIGH_BIT
    lda a:9,x
    cmp #'0' | ASCII_HIGH_BIT
    bne CheckFirst
    tya
    sta a:9,x

    ;; A number's first digit is a space instead of a 0, for the hour, the month and the day.
    CheckFirst:
    lda a:0,x
    cmp #'0' | ASCII_HIGH_BIT
    bne CheckSecond
    tya
    sta a:0,x

    ;; The day.
    CheckSecond:
    lda a:3,x
    cmp #'0' | ASCII_HIGH_BIT
    bne SetOrder
    tya
    sta a:3,x

    ;; Puts the date in the Control Panel's order.
    SetOrder:
    lda SettingDateFormat
    rep #%00100000
    .a16
    beq Finish
    and #$FF

    ; The order is 0 for month, day and year, 1 for day, month and year, and 2 for year, month and day.
    pha
    lda a:3,x
    tay
    lda a:0,x
    sta a:3,x
    tya
    sta a:0,x
    pla
    dec a
    beq Finish

    ; The year goes first, and the day last.
    lda a:6,x
    sta a:0,x
    tya
    sta a:6,x

    ;; Takes the time off the stack.
    Finish:
    pld
    pla
    pla
    pla
    pla
    pld
    plb
    jmp Return4

    ;; Two readings of the clock were never the same.
    Failed:
    pla
    pla
    pla
    pla
    pld
    plb
    ldx #ERROR_CLOCK_FAILED
    jmp Return4::WithError
.endproc

;; Calls <ReadTimeHex>, which wants the return addresses that the dispatcher leaves.
.proc CallReadTimeHex
    jsl FIRMWARE_BANK + ReadTimeHex
    rtl
.endproc

;; Makes the last two decimal digits of a number.
;; In: A = the number, a byte
;; Out: A = the digits' characters with their high bit set, the first in the low byte
;; Keeps: X, Y
.proc GetTwoDigits
    ;; The number, and at the end the characters.
    Number = $07

    pha
    phx
    phy
    phd
    tsc
    tcd
    sep #%00110000
    .a8
    .i8
    ldy #2

    ;; Divides by 10. The rest is a digit, the last one first.
    NextDigit:
    ldx #9
    lda #0
    clc

    ;; Takes a bit from the number, and gives it a bit of the quotient.
    NextBit:
    rol a
    cmp #10
    bcc KeepBit
    sbc #10

    ;; The carry is the quotient's bit.
    KeepBit:
    rol Number
    dex
    bne NextBit
    ora #'0' | ASCII_HIGH_BIT
    pha
    dey
    bne NextDigit
    rep #%00110000
    .a16
    .i16
    pla
    sta Number
    pld
    ply
    plx
    pla
    rts
.endproc
