; retrocore: style=strict
;; The tick and the battery's clock: interrupts 8 and 70h, and INT 1Ah.

;; The ticks of a day, whose low word this is. The high word is 18h.
DAY_TICKS_LOW = $00B0

;; The microseconds of one of the clock's periodic interrupts.
CLOCK_PERIOD = 976

;; The bit of <CMOS_CONTROL> for the periodic interrupt.
PERIODIC_BIT = $40

;; The bit of <CMOS_CONTROL> for the alarm.
ALARM_BIT = $20

;; The bit of the clock's register A while it changes the time.
CHANGING_BIT = $80

;; Counts a tick, and stops the diskettes' motors in time: interrupt 8.
.proc TickInterrupt
    push ds
    push ax
    push dx
    push DATA_SEGMENT
    pop ds
    inc word [Ticks]
    jnz NotHigh
    inc word [Ticks + 2]
    NotHigh:
    cmp word [Ticks + 2],$18
    jb NotMidnight
    cmp word [Ticks],DAY_TICKS_LOW
    jb NotMidnight
    sub ax,ax
    mov [Ticks],ax
    mov [Ticks + 2],ax
    mov byte [MidnightPassed],1

    NotMidnight:
    dec byte [MotorTicks]
    jnz KeepMotors
    and byte [MotorState],$F0
    mov dx,DISKETTE_OUTPUT
    mov al,$0C
    out dx,al

    KeepMotors:
    int $1C
    cli
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    pop dx
    pop ax
    pop ds
    iret
.endproc

;; Sets the ticks from the battery's clock.
.proc SetTicks
    mov ah,2
    int $1A
    jc Done

    ; 65543.33 in an hour, 1092.39 in a minute and 18.21 in a second. BX adds up the hundredths.
    sub di,di
    mov al,ch
    call FromBcd
    push ax
    mov bl,33
    mul bl
    mov bx,ax
    pop ax
    mov di,ax
    push dx
    mov dx,7
    mul dx
    pop dx
    mov si,ax
    mov al,cl
    call FromBcd
    push ax
    mov ah,39
    mul ah
    add bx,ax
    pop ax
    push dx
    mov dx,1092
    mul dx
    add si,ax
    adc di,dx
    pop dx
    mov al,dh
    call FromBcd
    push ax
    mov ah,21
    mul ah
    add bx,ax
    pop ax
    mov ah,18
    mul ah
    add si,ax
    adc di,0

    ; 65543 an hour is 65536, which <Ticks>'s high word counts, and 7.
    mov ax,bx
    sub dx,dx
    mov bx,100
    div bx
    add si,ax
    adc di,0
    mov cx,di
    mov dx,si
    mov ah,1
    int $1A
    Done:
    ret
.endproc

;; Turns a BCD byte into a number.
;; In: AL = the byte
;; Out: AX = the number
.proc FromBcd
    mov ah,al
    and al,$0F
    shr ah,4
    aad
    ret
.endproc

;; The tick's and the battery's clock's services: INT 1Ah.
;; In: AH = the service, 0 to 7
.proc ClockService
    EnterService
    and byte [bp+Caller::FLAGS],~CARRY_FLAG & $FF
    mov bl,ah
    cmp bl,7
    ja Fail
    sub bh,bh
    shl bx,1
    cs
    call [bx + Services - ROM_BASE]
    jnc Done
    Fail:
    or byte [bp+Caller::FLAGS],CARRY_FLAG
    Done:
    LeaveService

    ;; The services' routines. Each returns with carry set on an error.
    Services:
    .word ReadTicks - ROM_BASE, WriteTicks - ROM_BASE, ReadTime - ROM_BASE, WriteTime - ROM_BASE
    .word ReadDate - ROM_BASE, WriteDate - ROM_BASE, SetAlarm - ROM_BASE, ClearAlarm - ROM_BASE
.endproc

;; Returns the ticks since midnight, and whether midnight has passed since the last time.
.proc ReadTicks
    cli
    mov al,[MidnightPassed]
    mov byte [MidnightPassed],0
    mov cx,[Ticks + 2]
    mov dx,[Ticks]
    mov [bp+Caller::AL_BYTE],al
    mov [bp+Caller::CL_BYTE],cx
    mov [bp+Caller::DL_BYTE],dx
    clc
    ret
.endproc

;; Sets the ticks since midnight.
.proc WriteTicks
    cli
    mov [Ticks],dx
    mov [Ticks + 2],cx
    mov byte [MidnightPassed],0
    clc
    ret
.endproc

;; Waits until the battery's clock isn't changing the time, with interrupts off.
;; Out: carry = set when it has no good time
.proc WaitClock
    cli
    Wait:
    ReadCmos CMOS_RATE
    test al,CHANGING_BIT
    jnz Wait

    ; Register D's bit 7 is off when the battery has failed.
    ReadCmos $0D
    shl al,1
    cmc
    ret
.endproc

;; Returns the time: hours, minutes and seconds in BCD, and whether the clock knows of daylight saving time.
.proc ReadTime
    call WaitClock
    jc Done
    ReadCmos $00
    mov [bp+Caller::DH_BYTE],al
    ReadCmos $02
    mov [bp+Caller::CL_BYTE],al
    ReadCmos CMOS_CONTROL
    and al,1
    mov [bp+Caller::DL_BYTE],al
    ReadCmos $04
    mov [bp+Caller::CH_BYTE],al
    clc
    Done:
    ret
.endproc

;; Returns the date: century, year, month and day in BCD.
.proc ReadDate
    call WaitClock
    jc Done
    ReadCmos $07
    mov [bp+Caller::DL_BYTE],al
    ReadCmos $08
    mov [bp+Caller::DH_BYTE],al
    ReadCmos $09
    mov [bp+Caller::CL_BYTE],al
    ReadCmos CMOS_CENTURY
    mov [bp+Caller::CH_BYTE],al
    clc
    Done:
    ret
.endproc

;; Writes a byte to the battery's memory.
;; In: AL = the address
;;     AH = the byte
.proc WriteCmos
    out CMOS_ADDRESS,al
    mov al,ah
    out CMOS_DATA,al
    ret
.endproc

;; Stops the clock while a program sets it.
;; Out: BL = what <CMOS_CONTROL> held
.proc StopClock
    cli
    ReadCmos CMOS_CONTROL
    mov bl,al
    or al,$80
    mov ah,al
    mov al,CMOS_CONTROL
    jmp WriteCmos
.endproc

;; Sets the time.
.proc WriteTime
    call StopClock
    mov ah,dh
    mov al,$00
    call WriteCmos
    mov ah,cl
    mov al,$02
    call WriteCmos
    mov ah,ch
    mov al,$04
    call WriteCmos

    ; 24 hours, in BCD, and daylight saving time as the caller says.
    mov ah,bl
    and ah,$60
    or ah,$02
    and dl,1
    or ah,dl
    mov al,CMOS_CONTROL
    call WriteCmos
    clc
    ret
.endproc

;; Sets the date.
.proc WriteDate
    call StopClock
    mov ah,dl
    mov al,$07
    call WriteCmos
    mov ah,dh
    mov al,$08
    call WriteCmos
    mov ah,cl
    mov al,$09
    call WriteCmos
    mov ah,ch
    mov al,CMOS_CENTURY
    call WriteCmos
    mov ah,bl
    and ah,$7F
    mov al,CMOS_CONTROL
    call WriteCmos
    clc
    ret
.endproc

;; Sets the alarm, which INT 4Ah answers, unless one is set.
.proc SetAlarm
    call WaitClock
    jc Done
    ReadCmos CMOS_CONTROL
    test al,ALARM_BIT
    stc
    jnz Done
    mov ah,dh
    mov al,$01
    call WriteCmos
    mov ah,cl
    mov al,$03
    call WriteCmos
    mov ah,ch
    mov al,$05
    call WriteCmos
    mov ah,ALARM_BIT
    call EnableClockInterrupt
    clc
    Done:
    ret
.endproc

;; Turns the alarm off.
.proc ClearAlarm
    cli
    ReadCmos CMOS_CONTROL
    and al,~ALARM_BIT & $7F
    mov ah,al
    mov al,CMOS_CONTROL
    call WriteCmos
    clc
    ret
.endproc

;; Turns one of the clock's interrupts on, and lets interrupt 70h through.
;; In: AH = <ALARM_BIT> or <PERIODIC_BIT>
.proc EnableClockInterrupt
    in al,SLAVE_PIC + 1
    and al,$FE
    out SLAVE_PIC + 1,al

    ; The chip also notes what would have interrupted while its interrupt was off. Reading that forgets it, and the
    ; other interrupt too, so not when that is on.
    ReadCmos CMOS_CONTROL
    and al,$7F
    or ah,al
    test al,PERIODIC_BIT | ALARM_BIT
    jnz Enable
    ReadCmos CMOS_INTERRUPTS
    Enable:
    mov al,CMOS_CONTROL
    jmp WriteCmos
.endproc

;; The battery's clock's interrupt, 70h: counts a wait down, and calls INT 4Ah for the alarm.
.proc ClockInterrupt
    push ds
    push ax
    push di
    push DATA_SEGMENT
    pop ds
    ReadCmos CMOS_CONTROL
    mov ah,al
    ReadCmos CMOS_INTERRUPTS
    and ah,al
    test ah,PERIODIC_BIT
    jz NoPeriod
    sub word [WaitCount],CLOCK_PERIOD
    sbb word [WaitCount + 2],0
    jnc NoPeriod

    ; The time is over: say so, and stop the periods.
    push ax
    call StopPeriods
    mov byte [WaitActive],0
    push es
    les di,[WaitFlag]
    es
    or byte [di],$80
    pop es
    pop ax

    NoPeriod:
    test ah,ALARM_BIT
    jz Done
    int $4A
    cli
    Done:
    pop di
    pop ax
    pop ds
    jmp SlaveInterrupt
.endproc

;; Turns the clock's periodic interrupt off.
.proc StopPeriods
    ReadCmos CMOS_CONTROL
    and al,~PERIODIC_BIT & $7F
    mov ah,al
    mov al,CMOS_CONTROL
    jmp WriteCmos
.endproc
