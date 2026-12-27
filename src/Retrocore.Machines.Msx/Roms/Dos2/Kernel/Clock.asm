; retrocore: style=strict

;; The functions for the date and time, which come from the computer's clock chip.
;;
;; The chip, a Ricoh RP-5C01, has 13 registers of 4 bits in each of its blocks, and three more to control it:
;; <CLOCK_MODE>, <CLOCK_TEST> and <CLOCK_RESET>. The first block has the time and date in decimal digits, from the ones
;; of the seconds to the tens of the year, which counts from 1980. The second has the alarm, and here also whether the
;; clock counts 24 hours and which year is a leap year.

;; In the second block: the years since a leap year.
CLOCK_LEAP_YEAR = 11

;; Gives the date and the day of the week. Function <DOS_GDATE>.
;; Out: HL = the year, D = the month, E = the day, C = the day of the week, 0 for Sunday, A = 0
.proc GetDate
    CALL ReadClock
    LD C,D
    LD B,0
    LD E,L
    LD D,H
    LD HL,1980
    ADD HL,BC

    ; The day of the week moves on by one a year, and by one more after each leap day.
    LD A,D
    CP 3                                ; January and February are before it
    LD A,C
    SBC A,-4 & $FF
    AND %11111100
    RRCA
    RRCA
    ADD A,C
    PUSH HL
    LD HL,MonthOffsets - 1
    LD C,D
    ADD HL,BC
    ADD A,[HL]
    POP HL
    ADD A,E
    Reduce:
    SUB 7
    JR NC,Reduce
    ADD A,7
    LD C,A
    XOR A
    RET
.endproc

;; How far the first day of each month moves the day of the week.
MonthOffsets:
    .byte 1, 4, 4, 7, 9, 12, 14, 17, 20, 22, 25, 27

;; Sets the date. Function <DOS_SDATE>.
;; In: HL = the year, D = the month, E = the day
;; Out: A = 0 and C = 0, or A = <DOSERR_IDATE> and C = $FF for a date that doesn't exist
.proc SetDate
    LD BC,-1980 & $FFFF
    ADD HL,BC
    JR NC,Bad
    LD A,H
    OR A
    JR NZ,Bad
    LD A,L
    CP 100                              ; the years to 2079
    JR NC,Bad
    LD B,A
    LD A,D
    DEC A
    CP 12
    JR NC,Bad
    LD HL,MonthLengths
    ADD A,L
    LD L,A
    JR NC,HaveMonth
    INC H
    HaveMonth:
    CP <MonthLengths + 1                ; February
    JR NZ,CheckDay
    LD A,B
    AND 3                               ; a leap year
    JR NZ,CheckDay
    LD HL,LeapMonthLength
    CheckDay:
    LD A,E
    DEC A
    CP [HL]
    JR NC,Bad
    LD L,E
    LD H,D
    LD D,B
    CALL WriteDate
    XOR A
    LD C,A
    RET
    Bad:
    LD C,DOSERR_NCOMP
    LD A,DOSERR_IDATE
    RET
.endproc

;; The number of days in each month.
MonthLengths:
    .byte 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31

;; The number of days in February of a leap year.
LeapMonthLength:
    .byte 29

;; Gives the time. Function <DOS_GTIME>.
;; Out: H = the hours, L = the minutes, D = the seconds, E = 0, A = 0
.proc GetTime
    CALL ReadClock
    LD H,B
    LD L,C
    LD D,E
    LD E,0
    XOR A
    RET
.endproc

;; Sets the time. Function <DOS_STIME>.
;; In: H = the hours, L = the minutes, D = the seconds
;; Out: A = 0 and C = 0, or A = <DOSERR_ITIME> and C = $FF for a time that doesn't exist
.proc SetTime
    LD A,H
    CP 24
    JR NC,Bad
    LD A,L
    CP 60
    JR NC,Bad
    LD A,D
    CP 60
    JR NC,Bad
    LD B,H
    LD C,L
    LD E,D
    CALL WriteTime
    XOR A
    LD C,A
    RET
    Bad:
    LD C,DOSERR_NCOMP
    LD A,DOSERR_ITIME
    RET
.endproc

;; Has the clock count 24 hours, takes it out of its test mode, and lets it run.
.proc StartClock
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    IN A,[ClockData]
    AND 4
    LD B,A
    INC A                               ; the second block, with the time stopped
    OUT [ClockData],A
    LD A,CLOCK_24_HOURS
    OUT [ClockSelect],A
    LD A,1
    OUT [ClockData],A
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    LD A,B
    OUT [ClockData],A

    ; The registers keep their values over the write to the test register.
    LD BC,13 << 8
    Read:
    LD A,C
    OUT [ClockSelect],A
    IN A,[ClockData]
    PUSH AF
    INC C
    DJNZ Read
    LD A,CLOCK_TEST
    OUT [ClockSelect],A
    LD A,0
    OUT [ClockData],A
    LD B,13
    Write:
    DEC C
    POP DE
    LD A,C
    OUT [ClockSelect],A
    LD A,D
    OUT [ClockData],A
    DJNZ Write
.endproc

;; Lets the time run.
;; Keeps: BC, DE, HL
.proc RunClock
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    IN A,[ClockData]
    OR %00001000
    OUT [ClockData],A
    RET
.endproc

;; Stops the time, and selects the clock's first block.
;; Out: A = the mode
;; Keeps: BC, DE, HL
.proc StopClock
    LD A,CLOCK_MODE
    OUT [ClockSelect],A
    IN A,[ClockData]
    AND %00000100
    OUT [ClockData],A
    RET
.endproc

;; Reads the date and time.
;; Out: D = the year from 1980, H = the month, L = the day, B = the hours, C = the minutes, E = the seconds
.proc ReadClock
    CALL StopClock
    LD E,13                             ; the register after the year's tens
    CALL ReadPair
    LD D,A
    CALL ReadPair
    LD H,A
    CALL ReadPair
    LD L,A
    DEC E                               ; the day of the week is left out
    CALL ReadPair
    LD B,A
    CALL ReadPair
    LD C,A
    CALL ReadPair
    LD E,A
    JP RunClock
.endproc

;; Reads two digits.
;; In: E = the register after that of the tens
;; Out: A = the number, E = the register of the ones
;; Keeps: BC, D, HL
.proc ReadPair
    PUSH BC
    CALL ReadDigit
    LD B,A
    ADD A,A
    ADD A,A
    ADD A,B
    ADD A,A
    LD B,A
    CALL ReadDigit
    ADD A,B
    POP BC
    RET
.endproc

;; Reads a digit.
;; In: E = the register after its own
;; Out: A = the digit, E = its register
;; Keeps: BC, D, HL
.proc ReadDigit
    DEC E
    LD A,E
    OUT [ClockSelect],A
    IN A,[ClockData]
    AND %00001111
    RET
.endproc

;; Sets the clock's time and lets it run.
;; In: B = the hours, C = the minutes, E = the seconds
.proc WriteTime
    LD L,E
    LD H,C
    LD D,B
    CALL StopClock
    LD A,CLOCK_RESET
    OUT [ClockSelect],A
    LD A,%00000010
    OUT [ClockData],A
    LD E,0                              ; the register for the ones of the seconds
    JR WritePairs
.endproc

;; Sets the clock's date and lets it run.
;; In: D = the year from 1980, H = the month, L = the day
.proc WriteDate
    CALL StopClock
    OR 1                                ; the second block
    OUT [ClockData],A
    LD A,CLOCK_LEAP_YEAR
    OUT [ClockSelect],A
    LD A,D
    OUT [ClockData],A
    CALL StopClock
    CALL StopClock
    LD E,7                              ; the register for the ones of the day
.endproc

;; Writes three numbers and lets the clock run.
;; In: E = the first register, L, H and D = the numbers
.proc WritePairs
    LD A,L
    CALL WritePair
    LD A,H
    CALL WritePair
    LD A,D
    CALL WritePair
    JP RunClock
.endproc

;; Writes a number of two digits.
;; In: A = the number, E = the register of the ones
;; Out: E = the register after that of the tens
;; Keeps: D, HL
.proc WritePair
    LD C,A
    XOR A
    LD B,8
    NextBit:
    RLC C
    ADC A,A
    DAA                                 ; the number doubles in decimal
    DJNZ NextBit
    CALL WriteDigit
    RRCA                                ; the tens
    RRCA
    RRCA
    RRCA
.endproc

;; Writes a digit.
;; In: A = the digit, E = its register
;; Out: A = the digit, E = the next register
;; Keeps: C, D, HL
.proc WriteDigit
    LD B,A
    LD A,E
    OUT [ClockSelect],A
    LD A,B
    OUT [ClockData],A
    INC E
    RET
.endproc
