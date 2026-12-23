; retrocore: style=strict
;; TOS 1.04: THE CLOCK CHIP
;;
;; The battery's clock of the Mega ST, an RP5C15: a register of four bits for each digit, at the odd addresses from
;; <ClockChip> on. A time is a long here, as GEMDOS keeps it: the date in the high word. Tos.asm describes the system as
;; a whole.

;; Sets GEMDOS's date and time by the clock chip.
;; Out: d0 = 0, or -1 when there is no clock chip; carry = clear
.proc ReadClockAtStart
    bsr FindClock
    bcs Answer
    bsr ReadClock
    cmp.l #$FFFFFFFF,d0
    beq Answer
    move.w d0,[CurrentTime]
    swap d0
    move.w d0,[CurrentDate]
    moveq #0,d0
    rts
    Answer:
    moveq #-1,d0
    rts
.endproc

;; Looks for the clock chip: its alarm's registers keep what is written.
;; Out: a0 = <ClockChip>'s address, carry = set when there is none
.proc FindClock
    suba.l a1,a1
    movea.w #ClockChip & $FFFF,a0
    move.l [BusErrorVector,a1],d2
    movea.l a7,a2

    ; A bus error comes back to <NoClock>, with the stack as it is here.
    move.l #NoClock,[BusErrorVector,a1]
    move.b #CLOCK_RUNS | CLOCK_BANK_1,[ClockRegister::MODE,a0]
    move.l d2,[BusErrorVector,a1]

    ; Two digits that no other chip would give back.
    move.w #$A05,d0
    movep.w d0,[ClockRegister::ALARM,a0]
    movep.w [ClockRegister::ALARM,a0],d1
    and.w #$F0F,d1
    cmp.w d0,d1
    bne Fails

    ; The clock's output at 16 kHz, bank 0, and no test.
    move.b #1,[ClockRegister::FIRST,a0]
    move.b #CLOCK_RUNS,[ClockRegister::MODE,a0]
    move.b #0,[ClockRegister::TEST,a0]
    rts
    NoClock:
    movea.l a2,a7
    move.l d2,[BusErrorVector,a1]
    Fails:
    ori #CARRY_FLAG,ccr
    rts
.endproc

;; Reads the clock chip. The digits are read again until two readings are the same.
;; Out: d0 = the date and the time, or -1 when there is no clock chip
.proc ReadClock
    bsr FindClock
    bcs.w NoTime

    ; Reads until two readings are the same.
    lea [ClockDigits],a1
    lea [OtherClockDigits],a2
    bsr.w ReadDigits
    ReadAgain:
    exg a1,a2
    bsr.w ReadDigits
    moveq #CLOCK_DIGITS - 1,d0
    NextDigit:
    move.b [ClockDigit::YEAR,a1,d0.w],d1
    cmp.b [ClockDigit::YEAR,a2,d0.w],d1
    bne ReadAgain
    dbf d0,NextDigit

    ; The seconds, in pairs, the minutes and the hours: the time.
    moveq #0,d0
    move.b [ClockDigit::SECOND,a1],d0
    mulu #$A,d0
    add.b [ClockDigit::SECOND + 1,a1],d0
    asr.w #1,d0
    move.w d0,d1
    moveq #0,d0
    move.b [ClockDigit::MINUTE,a1],d0
    mulu #$A,d0
    add.b [ClockDigit::MINUTE + 1,a1],d0
    asl.w #5,d0
    add.w d0,d1
    moveq #0,d0
    move.b [ClockDigit::HOUR,a1],d0
    mulu #$A,d0
    add.b [ClockDigit::HOUR + 1,a1],d0
    asl.w #8,d0
    asl.w #3,d0
    add.w d0,d1
    swap d1

    ; The day, the month and the year since 1980: the date.
    moveq #0,d0
    move.b [ClockDigit::DAY,a1],d0
    mulu #$A,d0
    add.b [ClockDigit::DAY + 1,a1],d0
    move.w d0,d1
    moveq #0,d0
    move.b [ClockDigit::MONTH,a1],d0
    mulu #$A,d0
    add.b [ClockDigit::MONTH + 1,a1],d0
    asl.w #5,d0
    add.w d0,d1
    moveq #0,d0
    move.b [ClockDigit::YEAR,a1],d0
    mulu #$A,d0
    add.b [ClockDigit::YEAR + 1,a1],d0
    asl.w #8,d0
    asl.w #1,d0
    add.w d0,d1
    swap d1
    move.l d1,d0
    rts
.endproc

;; Reads the clock chip's 13 digits, the seconds' first.
;; In: a0 = <ClockChip>'s address, a1 = where they go, the year's first
;; Keeps: a0, a1
.proc ReadDigits
    moveq #CLOCK_DIGITS - 1,d0
    moveq #1,d1
    NextDigit:
    move.b [0,a0,d1.w],d2
    and.b #$F,d2
    move.b d2,[0,a1,d0.w]
    addq.w #2,d1
    dbf d0,NextDigit
    rts
.endproc

;; What <ReadClock> says when there is no clock chip.
;; Out: d0 = -1
.proc NoTime
    moveq #-1,d0
    rts
.endproc

;; Sets the clock chip.
;; Out: d0 = 0, or -1 when there is no clock chip
.proc WriteClock
    .enum Frame
        DATE = 4
        TIME = 6
    .endenum
    bsr.w FindClock
    bcs.w Fails
    lea [ClockDigits],a1

    ; The time, as digits.
    move.w [Frame::TIME,a7],d1
    move.w d1,d0
    and.l #$1F,d0
    add.w d0,d0
    divu #$A,d0
    move.b d0,[ClockDigit::SECOND,a1]
    swap d0
    move.b d0,[ClockDigit::SECOND + 1,a1]
    move.w d1,d0
    lsr.w #5,d0
    and.l #$3F,d0
    divu #$A,d0
    move.b d0,[ClockDigit::MINUTE,a1]
    swap d0
    move.b d0,[ClockDigit::MINUTE + 1,a1]
    lsr.w #8,d1
    lsr.w #3,d1
    ext.l d1
    divu #$A,d1
    move.b d1,[ClockDigit::HOUR,a1]
    swap d1
    move.b d1,[ClockDigit::HOUR + 1,a1]

    ; The date.
    move.w [Frame::DATE,a7],d1
    move.w d1,d0
    and.l #$1F,d0
    divu #$A,d0
    move.b d0,[ClockDigit::DAY,a1]
    swap d0
    move.b d0,[ClockDigit::DAY + 1,a1]
    move.w d1,d0
    lsr.w #5,d0
    and.l #$F,d0
    divu #$A,d0
    move.b d0,[ClockDigit::MONTH,a1]
    swap d0
    move.b d0,[ClockDigit::MONTH + 1,a1]

    ; The year, and its place among four years.
    lsr.w #1,d1
    lsr.w #8,d1
    ext.l d1
    move.l d1,d2
    divu #$A,d1
    move.b d1,[ClockDigit::YEAR,a1]
    swap d1
    move.b d1,[ClockDigit::YEAR + 1,a1]
    divu #4,d2
    swap d2

    ; Starts the second anew, which leaves nearly all of one to set the digits.
    clr.b [ClockDigit::WEEKDAY,a1]
    move.b #CLOCK_RESETS_FRACTION,[ClockRegister::RESET,a0]

    ; Bank 1: 24 hours a day, and the leap year.
    move.b #CLOCK_RUNS | CLOCK_BANK_1,[ClockRegister::MODE,a0]
    move.b #1,[ClockRegister::HOURS_24,a0]
    move.b d2,[ClockRegister::LEAP_YEAR,a0]
    move.b #CLOCK_RUNS,[ClockRegister::MODE,a0]

    ; The digits, the seconds' first.
    moveq #$C,d0
    moveq #1,d1
    NextDigit:
    move.b [ClockDigit::YEAR,a1,d0.w],[0,a0,d1.w]
    addq.w #2,d1
    dbf d0,NextDigit
    moveq #0,d0
    rts
    Fails:
    moveq #-1,d0
    rts
.endproc
