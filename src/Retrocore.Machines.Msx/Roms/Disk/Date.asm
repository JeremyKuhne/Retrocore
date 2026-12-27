; retrocore: style=strict

;; MSX-DOS's date and time ($5496-$5603).
;;
;; Dates are worked with as days since January 1, 1980, in <DayCount>, up to 2099. Every fourth year is a leap year.

;; Gives the date and the time as a directory has them.
;; Out: BC = the date: the year from 1980 in bits 9 to 15, the month in 5 to 8 and the day in 0 to 4; DE = the time: the
;;   hour in bits 11 to 15, the minute in 5 to 10 and half the second in 0 to 4
.proc PackDate
    CALL HookPackDate
    CALL GetDateAndTime

    ; The time.
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,A
    RL B
    ADD A,A
    RL B
    ADD A,A
    RL B
    SRL D
    OR D
    LD E,A
    LD D,B

    ; The date.
    LD BC,[Month]
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    RL B
    LD C,A
    LD A,[Day]
    OR C
    LD C,A
    RET
.endproc

;; Reads the clock, and works out the date from its count of days if there is no clock.
;; Out: B = the hour, C = the minute, D = the second, E = 0; <Year>, <Month>, <Day> and <Weekday> are set
.proc GetDateAndTime
    CALL ReadClock
    JR C,HasClock

    ; Without a clock: is the date known already?
    PUSH DE
    PUSH HL
    LD DE,[DayCount]
    OR A
    SBC HL,DE
    POP HL
    POP DE
    RET Z
    LD [DayCount],HL
    PUSH BC
    PUSH DE

    ; Take whole periods of four years, parts of a year, and months from the days.
    LD C,L
    LD B,H
    LD DE,DAYS_IN_FOUR_YEARS
    CALL Divide
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,A
    LD B,0                              ; eight parts of a year in four years
    LD DE,YearParts
    CALL SubtractPeriods
    SRL A
    JR NC,HasYear
    LD DE,YEAR_PART_DAYS
    ADD HL,DE
    HasYear:
    CALL SetYear
    LD A,1
    LD DE,MonthDays+1
    CALL SubtractPeriods
    LD [Month],A
    INC L
    LD A,L
    LD [Day],A
    Finish:
    CALL SetDate::SetWeekday
    POP DE
    POP BC
    RET
    HasClock:
    PUSH BC
    PUSH DE
    LD HL,[Year]
    CALL CountDays
    JR Finish
.endproc

;; Takes the lengths in a table from a number of days, as long as they fit.
;; In: HL = the days, DE = the table, A = a count, B = 0
;; Out: HL = the days left, A = the count and one more for each length, DE = past the length that didn't fit
.proc SubtractPeriods
    EX DE,HL
    LD C,[HL]
    INC HL
    EX DE,HL
    OR A
    SBC HL,BC
    JR C,TooLong
    INC A
    JR SubtractPeriods
    TooLong:
    ADD HL,BC
    RET
.endproc

;; Sets the year, and February's days.
;; In: A = the year from 1980
.proc SetYear
    CALL HookSetYear
    LD [Year],A
    ;; Sets only February's days for the year in A.
    SetFebruary:
    AND 3
    LD A,28
    JR NZ,PutDays
    INC A
    PutDays:
    LD [MonthDays+2],A
    RET
.endproc

;; The days of four years, the first a leap year, in two parts for each year: 200 days, and the rest.
YearParts:
    .byte $C8, $A6
    .byte $C8, $A5
    .byte $C8, $A5
    .byte $C8, $A5

;; Function $2A: gives the date.
;; Out: HL = the year, D = the month, E = the day, A = the day of the week, 0 for Sunday
.proc GetDate
    XOR A
    LD [ResultGoesToHl],A
    CALL GetDateAndTime
    LD HL,[Year]
    LD DE,FIRST_YEAR
    ADD HL,DE
    LD DE,[Day]
    LD A,[Weekday]
    RET
.endproc

;; Function $2B: sets the date.
;; In: HL = the year, 1980 to 2099, D = the month, E = the day
;; Out: A = 0, or $FF for a wrong date
.proc SetDate
    LD BC,$10000 - FIRST_YEAR
    ADD HL,BC
    JR NC,WrongDate
    LD A,H
    OR A
    JR NZ,WrongDate
    LD A,L
    CP YEARS
    JR NC,WrongDate
    CALL SetYear::SetFebruary
    INC E
    DEC E
    JR Z,WrongDate
    LD A,D
    OR A
    JR Z,WrongDate
    CP 13
    JR NC,WrongDate
    PUSH HL
    LD HL,MonthDays
    ADD A,L
    LD L,A
    JR NC,HasMonth
    INC H
    HasMonth:
    LD A,[HL]
    POP HL
    CP E
    JR C,WrongDate
    LD [Day],DE
    CALL CountDays
    CALL SetClockDate
    ;; Works out <Weekday> from <DayCount>, and returns A = 0.
    SetWeekday:
    LD BC,[DayCount]                    ; the first day of 1980 was a Tuesday
    LD DE,7
    INC BC
    INC BC
    CALL Divide
    LD A,L
    LD [Weekday],A
    XOR A
    RET
    WrongDate:
    LD A,$FF
    RET
.endproc

;; Counts the days since January 1, 1980.
;; In: L = the year from 1980, <Month>, <Day>
;; Out: HL = the days, also in <DayCount>
.proc CountDays
    LD A,L
    CALL SetYear
    LD C,L
    SRL C
    SRL C
    LD B,0
    LD DE,DAYS_IN_FOUR_YEARS
    CALL Multiply
    LD L,C
    LD H,B

    ; Add the parts of a year, the months and the days.
    LD A,[Year]
    AND 3
    ADD A,A
    LD DE,YearParts
    LD B,0
    INC A
    CALL AddPeriods
    LD DE,MonthDays+1
    LD A,[Month]
    CALL AddPeriods
    LD A,[Day]
    DEC A
    LD C,A
    ADD HL,BC
    LD [DayCount],HL
    RET
.endproc

;; Adds the first lengths in a table to a number of days.
;; In: HL = the days, DE = the table, A = the number of lengths and 1 more, B = 0
;; Out: HL = the sum
.proc AddPeriods
    DEC A
    RET Z
    EX DE,HL
    LD C,[HL]
    INC HL
    EX DE,HL
    ADD HL,BC
    JR AddPeriods
.endproc

;; Function $2C: gives the time.
;; Out: H = the hour, L = the minute, D = the second, E = 0
.proc GetTime
    XOR A
    LD [ResultGoesToHl],A
    CALL GetDateAndTime
    LD H,B
    LD L,C
    XOR A
    RET
.endproc

;; Function $2D: sets the time, if the computer has a clock.
;; In: H = the hour, L = the minute, D = the second, E = its hundredths, which are only checked
;; Out: A = 0, or $FF for a wrong time
.proc SetTime
    LD B,H
    LD C,L
    LD A,B
    CP $18
    JR NC,SetDate::WrongDate
    LD A,$3B
    CP C
    JR C,SetDate::WrongDate
    CP D
    JR C,SetDate::WrongDate
    LD A,E
    CP $64
    JR NC,SetDate::WrongDate
    CALL SetClockTime
    XOR A
    RET
.endproc

;; Function $2E: tells the drivers whether to check what they write.
;; In: E = not 0 to check
.proc SetVerify
    LD A,E
    LD [VerifyWrites],A
    RET
.endproc
