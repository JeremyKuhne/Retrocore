; retrocore: style=strict

;; The clock chip, an RP5C01, for the date and the time ($40B8-$41F3).
;;
;; It has 13 registers of four bits in each of four banks, and three more that all share: register 13 chooses the bank
;; and stops or runs the clock, and 15 starts the second at hand again. Bank 0 has the time and the date, a digit in
;; each register.

;; Looks for a clock chip and starts it, on a 24-hour day.
;;
;; Computers that lack one keep only a date that the user enters, in <StoredDate>.
;; Out: HasClock = $FF if there is one
.proc FindClock
    ; Its bank 2 is memory: change a register's bits and see if they stay so.
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    LD A,CLOCK_RUNS | 2
    OUT [ClockData],A
    XOR A
    OUT [ClockSelect],A
    LD B,$0F
    TestValue:
    IN A,[ClockData]
    AND $0F
    XOR B
    OUT [ClockData],A
    LD C,A
    NOP
    IN A,[ClockData]
    AND $0F
    CP C
    RET NZ
    XOR B
    OUT [ClockData],A
    DJNZ TestValue

    ; There is one: 24 hours a day, in bank 1.
    LD A,$FF
    LD [HasClock],A
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    LD A,CLOCK_RUNS | 1
    OUT [ClockData],A
    LD A,CLOCK_24_HOURS
    OUT [ClockSelect],A
    LD A,1
    OUT [ClockData],A

    ; Stop it, and read the time, so that its test register can be cleared without a change.
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    XOR A
    OUT [ClockData],A
    LD BC,$0D00
    SaveRegister:
    LD A,C
    OUT [ClockSelect],A
    IN A,[ClockData]
    PUSH AF
    INC C
    DJNZ SaveRegister
    LD A,CLOCK_TEST
    OUT [ClockSelect],A
    XOR A
    OUT [ClockData],A
    LD B,$0D
    RestoreRegister:
    DEC C
    LD A,C
    OUT [ClockSelect],A
    POP AF
    OUT [ClockData],A
    DJNZ RestoreRegister
    JR RunClock
.endproc

;; Sets the clock's date, or keeps the date if there is no clock.
;; In: HL = the days since 1980 began; <Year>, <Month> and <Day> = the same date
.proc SetClockDate
    LD [StoredDate],HL
    LD A,[HasClock]
    AND A
    RET Z
    LD A,[Year]
    LD B,A
    LD A,[Month]
    LD C,A
    LD A,[Day]
    LD D,A
    LD E,7                              ; the register of the day
    CALL StopClock
    JR SetClockTime::WriteThree
.endproc

;; Sets the clock's time. Without a clock it does nothing.
;; In: B = the hour, C = the minute, D = the second
.proc SetClockTime
    LD A,[HasClock]
    AND A
    RET Z
    LD E,0                              ; the register of the seconds
    CALL StopClock
    LD A,CLOCK_RESET
    OUT [ClockSelect],A
    LD A,CLOCK_RESET_FRACTION
    OUT [ClockData],A
    ;; Writes three numbers, two registers each, from E on: D, C and B.
    WriteThree:
    LD H,D
    CALL WriteClockNumber
    LD H,C
    CALL WriteClockNumber
    LD H,B
    CALL WriteClockNumber
.endproc

;; Lets the clock run, in the bank that is chosen.
;; Out: A = what register 13 has now
.proc RunClock
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    IN A,[ClockData]
    OR CLOCK_RUNS
    Write:
    OUT [ClockData],A
    RET
.endproc

;; Chooses the clock's bank 0 and stops it, for its registers to be written or read.
.proc StopClock
    CALL RunClock
    AND 4
    JR RunClock::Write
.endproc

;; Writes a number of two digits.
;; In: H = the number, E = the first register, the ones'
;; Out: E = the register after them
.proc WriteClockNumber
    ; To two decimal digits, a bit at a time.
    XOR A
    LD L,8
    NextBit:
    RLC H
    ADC A,A
    DAA
    DEC L
    JR NZ,NextBit
    CALL WriteDigit
    RRCA
    RRCA
    RRCA
    RRCA
    WriteDigit:
    PUSH AF
    LD A,E
    INC E
    OUT [ClockSelect],A
    POP AF
    JR RunClock::Write
.endproc

;; Reads the date and the time.
;; Out: carry = set if there is a clock. With it, <Year>, <Month> and <Day> are set, and B = the hour, C = the minute,
;;   D = the second. Without it, HL = the days since 1980 began, and A, B, C, D and E = 0
.proc ReadClock
    LD A,[HasClock]
    AND A
    LD B,A
    LD C,A
    LD D,A
    LD E,A
    LD HL,[StoredDate]
    RET Z
    CALL StopClock
    LD E,CLOCK_YEAR_TENS+1
    CALL ReadClockNumber
    CALL SetYear
    CALL ReadClockNumber
    LD [Month],A
    CALL ReadClockNumber
    LD [Day],A
    DEC E                               ; past the day of the week
    CALL ReadClockNumber
    LD B,A
    CALL ReadClockNumber
    LD C,A
    CALL ReadClockNumber
    CALL RunClock
    SCF
    RET
.endproc

;; Reads a number of two digits.
;; In: E = the register after the tens'
;; Out: A = the number, E = the register of the ones
.proc ReadClockNumber
    XOR A
    CALL AddClockDigit
    ADD A,A                             ; ten times the tens: four times, and once more, and twice that
    ADD A,A
    ADD A,D
    ADD A,A
.endproc

;; Adds the digit in the register before.
;; In: A = a number, E = the register
;; Out: A = the sum, D = the sum, E = the register before
.proc AddClockDigit
    LD D,A
    DEC E
    LD A,E
    OUT [ClockSelect],A
    IN A,[ClockData]
    AND $0F
    ADD A,D
    LD D,A
    RET
.endproc

;; The version, for people who look at the ROM.
VersionText:
    .byte " MSX-DOS ver. 2.2 Copyright 1984 by Microsoft "

;; Function $0C: gives the version of CP/M that MSX-DOS is like.
;; Out: A = $22, B = 0
.proc GetVersion
    LD B,0
    LD A,CPM_VERSION
    RET
.endproc
