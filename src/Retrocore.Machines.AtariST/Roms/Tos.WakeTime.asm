; retrocore: style=strict
;; TOS 2.06: THE TIME TO WAKE AT
;;
;; The XBIOS call that sets the alarm of the clock chip, which turns the ST Book on, and the day of the week. Tos.asm
;; describes the system as a whole.

;; Works out the day of the week of a date.
;; In: a2 = the date, as GEMDOS has it
;; Out: d0 = the day, 0 for Sunday
.proc GetWeekday
    ; The first day of 1980 was a Tuesday. Each year has the next begin a day later, and each fourth another day.
    moveq #2,d2
    move.w a2,d0
    lsr.w #8,d0
    lsr.w #1,d0
    add.w d0,d2
    move.w d0,d1
    lsr.w #2,d1
    add.w d1,d2

    ; The first two months of a leap year come before the day that it has more.
    move.w a2,d1
    lsr.w #5,d1
    and.w #$F,d1
    and.w #3,d0
    bne HasLeapDay
    cmp.w #2,d1
    bhi HasLeapDay
    subq.w #1,d2

    ; The days before the month, and in the month.
    HasLeapDay:
    subq.w #1,d1
    add.w d1,d1
    add.w [DaysBefore,pc,d1.w],d2
    move.w a2,d1
    and.w #$1F,d1
    add.w d1,d2
    divu #7,d2
    swap d2
    moveq #0,d0
    move.w d2,d0
    rts
.endproc

;; The days of a year before each month.
DaysBefore:
    .dbyt $0000, $001F, $003B, $005A, $0078, $0097, $00B5, $00D4
    .dbyt $00F3, $0111, $0130, $014E

;; The XBIOS call `Waketime`: takes the date and the time at which the clock chip's alarm is to turn the computer on.
;; They are only kept in <WakeTime>; the chip gets them from a call with 1, which nothing in the ROM makes.
;; Out: d0 = with a date and a time: 0 when they are kept or when there is no clock chip, 1 when that is not after now,
;;   2 when it is not before a kept one that is still to come, and 4 or 5 when it is the same day and minute of another
;;   month; with 0, which turns the alarm off, 3, or -1 when there is no clock chip; with -1 the kept date and time;
;;   with 1, 0, or -1 when the alarm was for now
.proc SetWakeTime
    .enum Frame
        WAKE_TIME = 4
    .endenum
    move.l [Frame::WAKE_TIME,a7],d0
    beq.w TurnOff
    cmp.l #-1,d0
    beq.w TellTime
    cmp.l #1,d0
    beq.w SetChip

    ; Now and then, in whole minutes.
    bsr.w ReadClock
    cmp.l #-1,d0
    beq.w Done
    move.l [Frame::WAKE_TIME,a7],d1
    and.b #WHOLE_MINUTES,d0
    and.b #WHOLE_MINUTES,d1
    cmp.l d1,d0
    bcc IsPast

    ; An alarm that is set and still to come stays when it is the earlier one.
    move.l [WakeTime],d2
    beq IsEarlier
    cmp.l d2,d0
    bhi IsEarlier
    cmp.l d2,d1
    bcc IsLater

    ; The alarm has only a day of the month, so it would come at once for the same day and time in another month. It is
    ; set to the first of that month instead, or for the first to tomorrow.
    IsEarlier:
    movea.l d0,a0
    move.l d1,d2
    and.l #WITHOUT_MONTH,d2
    and.l #WITHOUT_MONTH,d0
    cmp.l d2,d0
    beq IsSameDay
    move.l d1,[WakeTime]
    moveq #0,d0
    rts
    IsSameDay:
    and.l #$1F0000,d2
    cmp.l #$10000,d2
    beq IsFirst
    and.l #WITHOUT_DAY,d1
    or.l #$10000,d1
    move.l d1,[WakeTime]
    moveq #4,d0
    rts
    IsFirst:
    move.l a0,d0
    add.l #$10000,d0
    move.l d0,[WakeTime]
    moveq #5,d0
    rts
    IsPast:
    moveq #1,d0
    rts
    IsLater:
    moveq #2,d0
    rts
    TellTime:
    move.l [WakeTime],d0
    rts
    TurnOff:
    bsr.w FindClock
    bcs.w WriteClock::Fails
    bclr #CLOCK_ALARM_BIT,[ClockRegister::MODE,a0]
    move.b #CLOCK_RESETS_ALARM | CLOCK_NO_PULSES,[ClockRegister::RESET,a0]
    clr.l [WakeTime]
    moveq #3,d0
    rts

    ; With 1: the alarm's registers get what <WakeTime> says, if it is still to come.
    SetChip:
    bsr.w ReadClock
    cmp.l #-1,d0
    beq.w Done
    move.l [WakeTime],d1
    beq.w Done
    and.b #WHOLE_MINUTES,d1
    move.l d1,d2
    and.b #WHOLE_MINUTES,d0
    cmp.l d1,d0
    bhi Done
    bne IsToCome

    ; The seconds of this minute. As they are 0 here, the minute counts as over from its start.
    and.b #$1F,d2
    cmp.b #7,d2
    bcs IsNow
    IsToCome:
    movea.w #ClockChip & $FFFF,a0
    bset #CLOCK_BANK_BIT,[ClockRegister::MODE,a0]
    move.l [WakeTime],d1
    move.w d1,d0
    lsr.w #5,d0
    and.l #$3F,d0
    divu #$A,d0
    move.b d0,[ClockRegister::ALARM + 2,a0]
    swap d0
    move.b d0,[ClockRegister::ALARM,a0]
    move.w d1,d0
    lsr.w #8,d0
    lsr.w #3,d0
    ext.l d0
    divu #$A,d0
    move.b d0,[ClockRegister::ALARM_HOUR + 2,a0]
    swap d0
    move.b d0,[ClockRegister::ALARM_HOUR,a0]
    move.l d1,d0
    swap d0
    and.w #$1F,d0
    ext.l d0
    divu #$A,d0
    move.b d0,[ClockRegister::ALARM_DAY + 2,a0]
    swap d0
    move.b d0,[ClockRegister::ALARM_DAY,a0]
    movea.w [WakeTime],a2
    bsr.w GetWeekday
    move.b d0,[ClockRegister::ALARM_WEEKDAY,a0]
    bset #CLOCK_ALARM_BIT,[ClockRegister::MODE,a0]
    bclr #CLOCK_BANK_BIT,[ClockRegister::MODE,a0]
    Done:
    moveq #0,d0
    rts
    IsNow:
    clr.l [WakeTime]
    moveq #-1,d0
    rts
.endproc
