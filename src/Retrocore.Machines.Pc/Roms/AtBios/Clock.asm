; retrocore: style=strict

;; The clock and the date, the clock's and the timer's interrupts, and the printing of the screen.

;; Interrupt $1A: the ticks since midnight, and the clock that has a battery.
;; In: AH = 0 to read the ticks, 1 to set them, 2 to read the time, 3 to set it, 4 to read the date, 5 to set it, 6 to
;;     set the alarm, 7 to turn it off; CX and DX as each function has them
;; Out: carry = set when the clock doesn't work, when the alarm is set already, or, in the versions of 1985, when there
;;     is no such function; CX and DX as each function has them, in the versions of 1985 AH = 0
;;     unless there is no such function
;; Keeps: DS
;; Also: TIME_OF_DAY_1 (PCAT86)
.proc ClockServices
    sti
.if VERSION >= 2
    cmp ah, 8
    cmc                                 ; carry = set when there is no such function
    jc Return
.endif
    push ds
    call SetDataSegment
.if VERSION >= 2
    push si
    shr ax, 8
    add ax, ax
    mov si, ax
    cli
    cs
    call word [si+ClockFunctions-ROM_BASE]
    sti
    mov ah, 0
    pop si
    pop ds
    ;; Also: TIME_9 (PCAT86)
    Return:
    retf 2                              ; drops the flags that the interrupt saved
.else
    or ah, ah
    jz GetTicks
    dec ah
    jz PutTicks
    cmp ah, 7
    jge Done
    jmps TryClock
    nop
    ;; Also: T1 (PCAT84)
    Done:
    sti
    pop ds
    iret
    ;; Also: T1_A (PCAT84)
    Failed:
    stc
    pop ds
    retf 2                              ; drops the flags that the interrupt saved
    ;; Also: T2 (PCAT84)
    GetTicks:
    cli
    mov al, [MidnightPassed]
    mov byte [MidnightPassed], 0
    mov cx, [TicksHigh]
    mov dx, [Ticks]
    jmps Done
    ;; Also: T3 (PCAT84)
    PutTicks:
    cli
    mov [Ticks], dx
    mov [TicksHigh], cx
    mov byte [MidnightPassed], 0
    jmps Done
    ;; Also: RTC_0 (PCAT84)
    TryClock:
    dec ah
    jz ReadTime
    dec ah
    jz SetTime
    jmp ReadDate::TryOthers
.endif
.endproc

.if VERSION >= 2

;; What <ClockServices> calls, by AH.
;; Also: RTC_TB (PCAT86)
ClockFunctions:
    .word ReadTicks-ROM_BASE
    .word SetTicks-ROM_BASE
    .word ReadTime-ROM_BASE
    .word SetTime-ROM_BASE
    .word ReadDate-ROM_BASE
    .word SetDate-ROM_BASE
    .word SetAlarm-ROM_BASE
    .word EndAlarm-ROM_BASE

;; Function 0.
;; Out: CX:DX = <TicksHigh> and <Ticks>, AL = <MidnightPassed>, which becomes 0
;; Also: RTC_00 (PCAT86)
.proc ReadTicks
    mov al, [MidnightPassed]
    mov byte [MidnightPassed], 0
    mov cx, [TicksHigh]
    mov dx, [Ticks]
    ret
.endproc

;; Function 1.
;; In: CX:DX = the ticks
;; Also: RTC_10 (PCAT86)
.proc SetTicks
    mov [Ticks], dx
    mov [TicksHigh], cx
    mov byte [MidnightPassed], 0
    ret
.endproc

;; Function 2.
;; Out: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 1 when summer time is on, carry = set when
;;     the clock doesn't work
;; Also: RTC_20 (PCAT86)
.proc ReadTime
    call WaitForClock
    jc Done
    mov al, ClockSeconds
    call ReadCmos
    mov dh, al
    mov al, ClockStatusB
    call ReadCmos
    and al, %00000001
    mov dl, al
    mov al, ClockMinutes
    call ReadCmos
    mov cl, al
    mov al, ClockHours
    call ReadCmos
    mov ch, al
    clc
    ;; Also: RTC_29 (PCAT86)
    Done:
    ret
.endproc

;; Function 3.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 1 for summer time to begin and end by itself
;; Also: RTC_30 (PCAT86)
.proc SetTime
    call WaitForClock
    jnc IsRunning
    call StartClock
    ;; Also: RTC_35 (PCAT86)
    IsRunning:
    mov ah, dh
    mov al, ClockSeconds
    call WriteCmos
    mov ah, cl
    mov al, ClockMinutes
    call WriteCmos
    mov ah, ch
    mov al, ClockHours
    call WriteCmos
    mov ax, BOTH*ClockStatusB
    call ReadCmos
    and al, %01100010                   ; lets the clock go on
    or al, %00000010                    ; 24 hours
    and dl, %00000001
    or al, dl
    xchg ah, al
    call WriteCmos
    clc
    ret
.endproc

;; Function 4.
;; Out: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD, carry = set when the clock doesn't
;;     work
;; Also: RTC_40 (PCAT86)
.proc ReadDate
    call WaitForClock
    jc Done
    mov al, ClockDay
    call ReadCmos
    mov dl, al
    mov al, ClockMonth
    call ReadCmos
    mov dh, al
    mov al, ClockYear
    call ReadCmos
    mov cl, al
    mov al, CmosCentury
    call ReadCmos
    mov ch, al
    clc
    ;; Also: RTC_49 (PCAT86)
    Done:
    ret
.endproc

;; Function 5.
;; In: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD
;; Also: RTC_50 (PCAT86)
.proc SetDate
    call WaitForClock
    jnc IsRunning
    call StartClock
    ;; Also: RTC_55 (PCAT86)
    IsRunning:
    mov ax, 6                           ; the day of the week, 0, which nothing uses
    call WriteCmos
    mov ah, dl
    mov al, ClockDay
    call WriteCmos
    mov ah, dh
    mov al, ClockMonth
    call WriteCmos
    mov ah, cl
    mov al, ClockYear
    call WriteCmos
    mov ah, ch
    mov al, CmosCentury
    call WriteCmos
    mov ax, BOTH*ClockStatusB
    call ReadCmos
    and al, $7F                         ; let the clock go on
    xchg ah, al
    call WriteCmos
    clc
    ret
.endproc

;; Function 6: has interrupt $4A come every day at a time.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD
;; Out: carry = set when the alarm is on already
;; Also: RTC_60 (PCAT86)
.proc SetAlarm
    mov al, ClockStatusB
    call ReadCmos
    test al, $20                        ; is the alarm's interrupt on?
    stc
    jnz Done
    call WaitForClock
    jnc IsRunning
    call StartClock
    ;; Also: RTC_65 (PCAT86)
    IsRunning:
    mov ah, dh
    mov al, ClockAlarmSeconds
    call WriteCmos
    mov ah, cl
    mov al, ClockAlarmMinutes
    call WriteCmos
    mov ah, ch
    mov al, ClockAlarmHours
    call WriteCmos
    in al, SecondInterruptMask
    and al, $FE                         ; the clock's interrupt on: IRQ 8
    out SecondInterruptMask, al
    mov ax, BOTH*ClockStatusB
    call ReadCmos
    and al, $7F
    or al, $20
    xchg ah, al
    call WriteCmos
    clc
    ;; Also: RTC_69 (PCAT86)
    Done:
    mov ax, 0
    ret
.endproc

;; Function 7.
;; Also: RTC_70 (PCAT86)
.proc EndAlarm
    mov ax, BOTH*ClockStatusB
    call ReadCmos
    and al, $57                         ; the alarm's interrupt off, and let the clock go on
    xchg ah, al
    call WriteCmos
    clc
    ret
.endproc

;; Sets the clock going, stopped for its first setting: a crystal of 32,768 Hz, a periodic interrupt 1,024 times a
;; second, and 24 hours.
;; Also: RTC_STA (PCAT86)
.proc StartClock
    mov ax, $26*HIGH+ClockStatusA
    call WriteCmos
    mov ax, $82*HIGH+ClockStatusB
    call WriteCmos
    mov al, ClockStatusC                ; drop the interrupts that have come up
    call ReadCmos
    mov al, ClockStatusD
    call ReadCmos
    ret
.endproc

;; Waits until the clock doesn't change, which leaves 244 microseconds.
;; Out: carry = set when that takes too long, interrupt = clear
;; Keeps: CX
;; Also: UPD_IPR (PCAT86)
.proc WaitForClock
    push cx
    mov cx, 800*WAIT_SCALE
    ;; Also: UPD_10 (PCAT86)
    Wait:
    mov al, ClockStatusA
    cli
    call ReadCmos
    test al, $80
    jz Done
    sti
    loop Wait
    xor ax, ax                          ; AX = 0
    stc
    ;; Also: UPD_90 (PCAT86)
    Done:
    pop cx
    cli
    ret
.endproc
.endif

.if VERSION = 1

;; Function 2.
;; Out: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 0, carry = set when the clock doesn't work
;; Also: RTC_GET_TIME (PCAT84), RTC_2 (PCAT84)
.proc ReadTime
    call WaitForClock
    jnc IsRunning
    jmps ClockServices::Failed
    ;; Also: RTC_2A (PCAT84)
    IsRunning:
    cli
    mov dl, $FE                         ; 2 before the seconds
    call NextButOneClockByte
    in al, CmosData
    mov dh, al
    call NextButOneClockByte
    in al, CmosData
    mov cl, al
    call NextButOneClockByte
    in al, CmosData
    mov ch, al
    mov dl, 0
    jmps ClockServices::Done
.endproc

;; Function 3.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 1 for summer time to begin and end by itself
;; Also: RTC_SET_TIME (PCAT84), RTC_3 (PCAT84)
.proc SetTime
    call WaitForClock
    jnc IsRunning
    call StartClock
    ;; Also: RTC_3A (PCAT84)
    IsRunning:
    cli
    push dx
    mov dl, $FE
    call NextButOneClockByte
    mov al, dh
    out CmosData, al
    call NextButOneClockByte
    mov al, cl
    out CmosData, al
    call NextButOneClockByte
    mov al, ch
    out CmosData, al
    mov dl, $0A                         ; <ClockStatusB>
    call NextClockByte
    pop dx
    in al, CmosData
    and al, $23                         ; lets the clock go on
    or al, dl
    or al, 2                            ; 24 hours
    push ax
    mov dl, $0A
    call NextClockByte
    pop ax
    out CmosData, al
    jmp ClockServices::Done
.endproc

;; Function 4. Functions 5 to 7 come by its end.
;; Out: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD, carry = set when the clock doesn't
;;     work
;; Also: RTC_GET_DATE (PCAT84), RTC_4 (PCAT84)
.proc ReadDate
    call WaitForClock
    jnc IsRunning
    jmp ClockServices::Failed
    ;; Also: RTC_4A (PCAT84)
    IsRunning:
    cli
    mov dl, 6                           ; 1 before the day
    call NextClockByte
    in al, CmosData
    mov ch, al
    call NextClockByte
    in al, CmosData
    mov dh, al
    call NextClockByte
    in al, CmosData
    mov cl, al
    mov dl, $31                         ; <CmosCentury>
    call NextClockByte
    in al, CmosData
    mov dl, ch
    mov ch, al
    jmp ClockServices::Done
    ;; Also: RTC_1 (PCAT84)
    TryOthers:
    dec ah
    jz ReadDate
    dec ah
    jz SetDate
    dec ah
    jz SetAlarm
    jmp EndAlarm
.endproc

;; Function 5.
;; In: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD
;; Also: RTC_SET_DATE (PCAT84), RTC_5 (PCAT84)
.proc SetDate
    call WaitForClock
    jnc IsRunning
    call StartClock
    ;; Also: RTC_5A (PCAT84)
    IsRunning:
    cli
    push cx
    mov ch, dl
    mov dl, 5
    call NextClockByte
    mov al, 0                           ; the day of the week, which nothing uses
    out CmosData, al
    call NextClockByte
    mov al, ch
    out CmosData, al
    call NextClockByte
    mov al, dh
    out CmosData, al
    call NextClockByte
    mov al, cl
    out CmosData, al
    mov dl, $0A                         ; <ClockStatusB>
    call NextClockByte
    in al, CmosData
    and al, $7F                         ; let the clock go on
    out CmosData, al
    pop cx
    mov dl, $31                         ; <CmosCentury>
    call NextClockByte
    mov al, ch
    out CmosData, al
    jmp ClockServices::Done
.endproc

;; Function 6: has interrupt $4A come every day at a time.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD
;; Out: carry = set when the alarm is on already
;; Also: RTC_SET_ALARM (PCAT84), RTC_6 (PCAT84)
.proc SetAlarm
    mov dl, $0A                         ; <ClockStatusB>
    call NextClockByte
    in al, CmosData
    test al, $20                        ; is the alarm's interrupt on?
    jz NotSet
    xor ax, ax
    jmp ClockServices::Failed
    ;; Also: RTC_6A (PCAT84)
    NotSet:
    call WaitForClock
    jnc IsRunning
    call StartClock
    ;; Also: RTC_6B (PCAT84)
    IsRunning:
    cli
    mov dl, $FF                         ; 2 before the alarm's seconds
    call NextButOneClockByte
    mov al, dh
    out CmosData, al
    call NextButOneClockByte
    mov al, cl
    out CmosData, al
    call NextButOneClockByte
    mov al, ch
    out CmosData, al
    in al, SecondInterruptMask
    and al, $FE                         ; the clock's interrupt on: IRQ 8
    out SecondInterruptMask, al
    mov dl, $0A
    call NextClockByte
    in al, CmosData
    and al, $7F
    or al, $20
    push ax
    mov dl, $0A
    call NextClockByte
    pop ax
    out CmosData, al
    jmp ClockServices::Done
.endproc

;; Function 7.
;; Also: RTC_RESET_ALARM (PCAT84), RTC_7 (PCAT84)
.proc EndAlarm
    cli
    mov dl, $0A                         ; <ClockStatusB>
    call NextClockByte
    in al, CmosData
    and al, $57                         ; the alarm's interrupt off, and let the clock go on
    push ax
    mov dl, $0A
    call NextClockByte
    pop ax
    out CmosData, al
    jmp ClockServices::Done
.endproc

;; Chooses the next byte of the clock's memory, for <CmosData>.
;; In: DL = the number of the last one
;; Out: DL = the byte's number
;; Also: RTC_TIMEBIOS_SUBR (PCAT84), PORT_INC (PCAT84)
.proc NextClockByte
    inc dl
    mov al, dl
    out CmosAddress, al
    ret
.endproc

;; Chooses the byte after the next one of the clock's memory, for <CmosData>. The alarm's bytes are between the time's.
;; In: DL = the number of the last one
;; Out: DL = the byte's number
;; Also: PORT_INC_2 (PCAT84)
.proc NextButOneClockByte
    add dl, 2
    mov al, dl
    out CmosAddress, al
    ret
.endproc

;; Sets the clock going, stopped for its first setting: a crystal of 32,768 Hz, a periodic interrupt 1,024 times a
;; second, and 24 hours.
;; Keeps: DX
;; Also: INITIALIZE_STATUS (PCAT84)
.proc StartClock
    push dx
    mov dl, 9
    call NextClockByte
    mov al, $26
    out CmosData, al
    call NextClockByte
    mov al, $82
    out CmosData, al
    call NextClockByte                  ; drop the interrupts that have come up
    in al, CmosData
    call NextClockByte
    in al, CmosData
    pop dx
    ret
.endproc

;; Waits until the clock doesn't change, which leaves 244 microseconds.
;; Out: carry = set when that takes too long
;; Keeps: CX, DX
;; Also: UPD_IN_IPR (PCAT84)
.proc WaitForClock
    push cx
    mov cx, 600
    ;; Also: UPDATE (PCAT84)
    Wait:
    mov al, $0A                         ; <ClockStatusA>
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $80
    jz Done
    loop Wait
    xor ax, ax                          ; AX = 0
    stc
    ;; Also: UPD_IN_PREND (PCAT84)
    Done:
    pop cx
    ret
.endproc
.endif

;; Interrupt $70: the clock's. It comes 1,024 times a second for <MarkLater> and <WaitForTime>, and once a day for the
;; alarm.
;; Keeps: AX, DS, DI
;; Also: RTC_INT (PCAT86)
.proc ClockInterrupt
.if VERSION = 1
    sti
.endif
    push ds
    push ax
.if VERSION >= 2
    push di
    ;; Also: RTC_I_1 (PCAT86)
    Look:
    mov ax, (ClockStatusB+NMI_OFF)*HIGH+ClockStatusC+NMI_OFF
    out CmosAddress, al
    nop
    in al, CmosData
    test al, %01100000                  ; did the clock ask for it?
    jz End
    xchg ah, al
    out CmosAddress, al
    nop
.else
    push dx
    push di
    mov dl, $0A
    call NextClockByte
    in al, CmosData
    mov ah, al
    call NextClockByte
.endif
    in al, CmosData
    and al, ah                          ; of the interrupts that are on
.if VERSION >= 2
    test al, %01000000
    jz TryAlarm
.else
    push ax
    test al, $40
    jz TryAlarm
.endif
    call SetDataSegment

    ; The time that is left, in microseconds. When it is over the periodic interrupt goes off, and the byte that the
    ; program chose is marked. In the version of 1984 it is over as soon as the high word is 0, up to 65 milliseconds
    ; early.
    sub word [WaitTime], 976
    sbb word [WaitTimeHigh], 0
.if VERSION >= 2
    jnc TryAlarm
    push ax
    mov ax, BOTH*(ClockStatusB+NMI_OFF)
    out CmosAddress, al
    nop
.else
    ja TryAlarm
    mov dl, $0A
    call NextClockByte
.endif
    in al, CmosData
    and al, $BF
.if VERSION >= 2
    xchg al, ah
    out CmosAddress, al
    xchg al, ah
.else
    push ax
    mov dl, $0A
    call NextClockByte
    pop ax
.endif
    out CmosData, al
    mov byte [WaitState], 0
    lds di, [WaitFlagOffset]
    mov byte [di], $80
.if VERSION >= 2
    pop ax
    ;; Also: RTC_I_5 (PCAT86)
    TryAlarm:
    test al, %00100000
    jz LookAgain
    mov al, ClockStatusD
    out CmosAddress, al
    sti
    push dx
    int $4A
    pop dx
    cli
    ;; Also: RTC_I_7 (PCAT86)
    LookAgain:
    jmps Look
    ;; Also: RTC_I_9 (PCAT86)
    End:
    mov al, ClockStatusD                ; so that the clock's address isn't left at a byte that matters
    out CmosAddress, al
.else
    ;; Also: RTC_INT_9 (PCAT84)
    TryAlarm:
    pop ax
    test al, $20
    jz End
    int $4A
    ;; Also: RTC_INT_10 (PCAT84)
    End:
.endif
    mov al, END_OF_INTERRUPT
    out SecondInterruptControl, al
    out InterruptControl, al
    pop di
.if VERSION = 1
    pop dx
.endif
    pop ax
    pop ds
    iret
.endproc

.if VERSION = 1

;; Interrupt 8: the timer's, 18.2 times a second. It counts the ticks since midnight, turns the diskette drives' motors
;; off, and calls interrupt $1C for the programs.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT_1 (PCAT86)
.proc TimerInterrupt
    sti
    push ds
    push ax
    push dx
    call SetDataSegment
    inc word [Ticks]
    jnz CheckDay
    inc word [TicksHigh]
    CheckDay:
    cmp word [TicksHigh], 24
    jnz CountMotor
    cmp word [Ticks], $00B0
    jnz CountMotor
    sub ax, ax
    mov [TicksHigh], ax
    mov [Ticks], ax
    mov byte [MidnightPassed], 1
    ;; Also: T5 (PCAT86)
    CountMotor:
    dec byte [MotorCount]
    jnz CallProgram
    and byte [MotorsOn], $F0
    mov al, $0C
    mov dx, DisketteControl
    out dx, al
    ;; Also: T6 (PCAT86)
    CallProgram:
    int $1C
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop dx
    pop ax
    pop ds
    iret
.endproc
.endif

;; Interrupt 5: prints the screen's text. <PrintScreenState> is 1 meanwhile, 0 when it is done, and $FF after an error.
;; Keeps: all
;; Also: PRINT_SCREEN_1 (PCAT86)
.proc PrintScreen
.if VERSION = 1
    sti
.endif
    push ds
    push ax
    push bx
    push cx
    push dx
.if VERSION >= 2
    call SetDataSegment
    cmp byte [PrintScreenState], 1
    je Done                             ; it prints already
    mov byte [PrintScreenState], 1
    sti
    mov ah, $0F
.else
    mov ax, PRINT_SCREEN_DATA
    mov ds, ax
    cmp byte [PrintScreenState], 1
    jz Done
    mov byte [PrintScreenState], 1
    mov ah, 15
.endif
    int $10
    mov cl, ah                          ; the columns
.if VERSION >= 2
    mov ch, [LastRow]
    inc ch
    xor dx, dx
    mov ah, 2
    int $17                             ; is the printer there?
    xor ah, $80
    test ah, $A0                        ; busy or without paper
    jnz NoPrinter
.else
    mov ch, 25
.endif
    call PrintNewLine
    push cx
    mov ah, 3                           ; where the cursor is
    int $10
    pop cx
    push dx
    xor dx, dx
    ;; Also: PRI10 (PCAT86)
    NextCharacter:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    or al, al
.if VERSION >= 2
    jnz HaveCharacter                   ; 0 prints as a space
    mov al, ' '
    ;; Also: PRI20 (PCAT86)
    HaveCharacter:
.else
    jnz HaveCharacter
    mov al, ' '
    ;; Also: PRI20 (PCAT86)
    HaveCharacter:
.endif
    push dx
    xor dx, dx
    xor ah, ah
    int $17
    pop dx
    test ah, $29                        ; without paper, an error, or a time out
    jnz Failed
    inc dl
    cmp cl, dl
    jnz NextCharacter
    xor dl, dl
    mov ah, dl
    push dx
    call PrintNewLine
    pop dx
    inc dh
    cmp ch, dh
    jnz NextCharacter
    pop dx
    mov ah, 2
    int $10
.if VERSION >= 2
    cli
.endif
    mov byte [PrintScreenState], 0
    jmps Done
    ;; Also: PRI70 (PCAT86)
    Failed:
    pop dx
    mov ah, 2
    int $10
.if VERSION >= 2
    ;; Also: PRI80 (PCAT86)
    NoPrinter:
    cli
.endif
    mov byte [PrintScreenState], $FF
    ;; Also: PRI90 (PCAT86)
    Done:
    pop dx
    pop cx
    pop bx
    pop ax
    pop ds
    iret
.endproc

;; Goes to a new line on the printer.
;; Keeps: CX
;; Also: CRLF (PCAT86)
.proc PrintNewLine
    xor dx, dx
.if VERSION >= 2
    mov ax, CARRIAGE_RETURN
    int $17
    mov ax, LINE_FEED
.else
    xor ah, ah
    mov al, $0A
    int $17
    xor ah, ah
    mov al, $0D
.endif
    int $17
    ret
.if VERSION = 1
    .res $F6000-*, $CC
.endif
.endproc

.if VERSION >= 2

;; Interrupt 8: the timer's, 18.2 times a second. It counts the ticks since midnight, turns the diskette drives' motors
;; off, and calls interrupt $1C for the programs.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT_1 (PCAT86)
.proc TimerInterrupt
    sti
    push ds
    push ax
    push dx
    call SetDataSegment
    inc word [Ticks]
    jnz CheckDay
    inc word [TicksHigh]
    CheckDay:
    cmp word [TicksHigh], 24            ; $1800B0 ticks are 24 hours
    jnz CountMotor
    cmp word [Ticks], $00B0
    jnz CountMotor
    sub ax, ax
    mov [TicksHigh], ax
    mov [Ticks], ax
    mov byte [MidnightPassed], 1
    CountMotor:
    dec byte [MotorCount]
    jnz CallProgram
    and byte [MotorsOn], $F0
    mov al, $0C                         ; the motors off, with interrupts and DMA on, and no reset
    mov dx, DisketteControl
    out dx, al
    CallProgram:
    int $1C
    pop dx
    mov al, END_OF_INTERRUPT
    cli
    out InterruptControl, al
    pop ax
    pop ds
    iret
    .res $F6000-*, $CC
.endproc
.endif
