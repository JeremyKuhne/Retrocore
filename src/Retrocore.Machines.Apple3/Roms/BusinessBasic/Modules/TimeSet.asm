; retrocore: style=strict
;; TIMESET.INV: an invokable module of Business BASIC's that sets the Apple III's clock.
;;
;; Apple's disk has the program TIMESET, which asks for the date and the time and calls it.
;;
;; Apple's code file has no names but the procedure's; the rest are ours.

.include "ModuleCalls.asm"

;; What makes a digit's value its character.
DIGIT = '0'

;; Pulls a value from 0 to 9 off the stack and stores it as a digit.
;; Parameters: digit = where it goes
.macro PullDigit digit
    pla
    clc
    adc #DIGIT
    sta digit
.endmacro

;; `PERFORM TIMSET(%year,%month,%day,%weekday,%hour,%minute)`: sets the clock.
;;
;; Each argument but the weekday, 1 for Sunday to 7 for Saturday, is two digits: the first times 256 plus the second.
;; The year is in the 1900s, and the seconds are set to zero. Nothing checks the digits, and SOS's errors are ignored.
;; Also: TIMSET (BBINV)
.proc SetTime
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1

    ; The arguments, last first, each its low byte then its high.
    PullDigit Minute+1
    PullDigit Minute
    PullDigit Hour+1
    PullDigit Hour
    PullDigit Weekday
    pla                                     ; the weekday's high byte
    PullDigit Day+1
    PullDigit Day
    PullDigit Month+1
    PullDigit Month
    PullDigit Year+1
    PullDigit Year
    lda ReturnAddress+1
    pha
    lda ReturnAddress
    pha
    brk
    .byte SOS_SET_TIME
    .word TimeList
    rts

    ;; `SET_TIME`'s parameters: where the time is.
    TimeList:
    .byte 1
    .word Time

    ;; The time, 18 digits: year, month, day, weekday, hour, minute, second and milliseconds.
    Time:
    .byte "19"

    ;; The year's last two digits.
    Year:
    .res 2

    ;; The month, 01 to 12.
    Month:
    .res 2

    ;; The day of the month, 01 to 31.
    Day:
    .res 2

    ;; The day of the week, 1 for Sunday to 7.
    Weekday:
    .res 1

    ;; The hour, 00 to 23.
    Hour:
    .res 2

    ;; The minute, 00 to 59.
    Minute:
    .res 2
    .byte "00", "000"                       ; the second and the milliseconds

    ;; Where to return to.
    ReturnAddress:
    .res 2
    .byte "COPYRIGHT (C) APPLE COMPUTER 1980"
    EndProcedure 17
.endproc

;; The procedure dictionary.
Dictionary:
    ProcedureEntry SetTime
    EndDictionary 1

;; The linker records, which are not part of the code.
LinkerRecords:
    ProcedureRecord "TIMSET  ", 1, 6
