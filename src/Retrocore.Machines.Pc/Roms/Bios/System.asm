; retrocore: style=strict

;; The time of day, the interrupts' vectors, printing the screen, and the first instruction.

;; Interrupt $1A: the time of day, in ticks of which there are 18.2 a second.
;; In: AH = 0 to read it, 1 to set it to CX and DX
;; Out: CX = <TicksHigh>, DX = <Ticks>, AL = <MidnightPassed>, for function 0
;; Keeps: DS
;; Also: TIME_OF_DAY (PCTR83)
.proc TimeServices
    sti
    push ds
.if VERSION >= 3
    call SetDataSegment
.else
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
.endif
    or ah, ah
    jz ReadTime
    dec ah
    jz SetTime
    Return:
    sti
    pop ds
    iret
    ReadTime:
    cli
    mov al, [MidnightPassed]
    mov byte [MidnightPassed], 0
    mov cx, [TicksHigh]
    mov dx, [Ticks]
    jmps Return
    SetTime:
    cli
    mov [Ticks], dx
    mov [TicksHigh], cx
    mov byte [MidnightPassed], 0
    jmps Return
.if VERSION >= 3
    .res $FFEA5-*, $FF
.endif
.endproc

;; Interrupt 8: a tick of the timer. Counts the time, turns the diskette drives' motors off when their time is up, and
;; calls interrupt $1C, which a program may take.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT (PCTR83)
.proc TimerInterrupt
    sti
    push ds
    push ax
    push dx
.if VERSION >= 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    inc word [Ticks]
    jnz HaveTime
    inc word [TicksHigh]

    ; 24 hours are $1800B0 ticks.
    HaveTime:
    cmp word [TicksHigh], 24
    jnz CountMotor
    cmp word [Ticks], $00B0
    jnz CountMotor
.if VERSION >= 3
    sub ax, ax
    mov [TicksHigh], ax
    mov [Ticks], ax
.else
    mov word [TicksHigh], 0
    mov word [Ticks], 0
.endif
    mov byte [MidnightPassed], 1
    CountMotor:
    dec byte [MotorCount]
    jnz Finish
    and byte [MotorsOn], $F0
    mov al, $0C                         ; interrupts and DMA on, and no motor
    mov dx, DisketteControl
    out dx, al
    Finish:
    int $1C
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop dx
    pop ax
    pop ds
    iret
.endproc

.if VERSION = 3

;; The expansion unit is bad.
;; Also: F3B (PCTR83)
ExpansionMessage:
    .byte "1801", CARRIAGE_RETURN, LINE_FEED
.endif

.if VERSION >= 4
    .res $FFEF3-*, $FF
.endif

;; The services for interrupts 8 to $1F. The startup puts them into the vectors.
;; Also: VECTOR_TABLE (PCTR83)
VectorTable:
.if VERSION >= 3
    ; The offsets alone.
    .word TimerInterrupt-ROM_BASE
    .word KeyboardInterrupt-ROM_BASE
.if VERSION = 3
    .word EndInterrupt-ROM_BASE
    .word EndInterrupt-ROM_BASE
    .word EndInterrupt-ROM_BASE
    .word EndInterrupt-ROM_BASE
.else
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
.endif
    .word DisketteInterrupt-ROM_BASE
.if VERSION = 3
    .word EndInterrupt-ROM_BASE
.else
    .word UnexpectedInterrupt-ROM_BASE
.endif
    .word DisplayServices-ROM_BASE
    .word ReadEquipment-ROM_BASE
    .word ReadMemorySize-ROM_BASE
    .word DisketteServices-ROM_BASE
    .word SerialServices-ROM_BASE
    .word CassetteServices-ROM_BASE
    .word KeyboardServices-ROM_BASE
    .word PrinterServices-ROM_BASE
    .word $0000                         ; <BasicVector>
    .word BootServices-ROM_BASE
    .word TimeServices-ROM_BASE
.if VERSION = 3
    .word DoNothing-ROM_BASE
    .word DoNothing-ROM_BASE
.else
    .word UnexpectedInterrupt::Return-ROM_BASE
    .word UnexpectedInterrupt::Return-ROM_BASE
.endif
    .word ModeTables-ROM_BASE
    .word DisketteTable-ROM_BASE
    .word 0                             ; <FontVector>
.else
    .word TimerInterrupt-ROM_BASE, BIOS_SEGMENT
    .word KeyboardInterrupt-ROM_BASE, BIOS_SEGMENT
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word DisketteInterrupt-ROM_BASE, BIOS_SEGMENT
    .word 0, 0
    .word DisplayServices-ROM_BASE, BIOS_SEGMENT
    .word ReadEquipment-ROM_BASE, BIOS_SEGMENT
    .word ReadMemorySize-ROM_BASE, BIOS_SEGMENT
    .word DisketteServices-ROM_BASE, BIOS_SEGMENT
    .word SerialServices-ROM_BASE, BIOS_SEGMENT
    .word CassetteServices-ROM_BASE, BIOS_SEGMENT
    .word KeyboardServices-ROM_BASE, BIOS_SEGMENT
    .word PrinterServices-ROM_BASE, BIOS_SEGMENT
    .word $0000, $F600                  ; <BasicVector>
    .word BootServices-ROM_BASE, BIOS_SEGMENT
    .word TimeServices-ROM_BASE, BIOS_SEGMENT
    .word DoNothing-ROM_BASE, BIOS_SEGMENT
    .word DoNothing-ROM_BASE, BIOS_SEGMENT
    .word ModeTables-ROM_BASE, BIOS_SEGMENT
    .word DisketteTable-ROM_BASE, BIOS_SEGMENT
    .word 0, 0                          ; <FontVector>
.endif

.if VERSION = 3

;; A parity error in the board's memory.
;; Also: D2 (PCTR83)
BoardParityMessage:
    .byte "PARITY CHECK 1", CARRIAGE_RETURN, LINE_FEED

;; The keyboard is bad.
;; Also: F1 (PCTR83)
KeyboardMessage:
    .byte " 301", CARRIAGE_RETURN, LINE_FEED

;; The cassette's circuits are bad.
;; Also: F2 (PCTR83)
CassetteMessage:
    .byte "131", CARRIAGE_RETURN, LINE_FEED

;; Out: DS = <BIOS_DATA>
;; Keeps: AX
;; Also: DDS (PCTR83)
.proc SetDataSegment
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    ret
    .res $FFF47-*, $FF
.endproc
.endif

.if VERSION >= 4
    .res $FFF23-*, $FF
.endif

.if VERSION = 3

;; An interrupt that nothing expects: turns all of the hardware's interrupts off. The startup's tests see by AH that it
;; came.
;; Out: AH = 1
;; Also: D11 (PCTR83)
.proc UnexpectedInterrupt
    mov ah, 1
    push ax
    mov al, $FF
    out InterruptMask, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop ax
    ; Falls into <DoNothing>.
.endproc
.endif

.if VERSION >= 4

;; An interrupt that nothing expects: turns it off, when it is one of the hardware's, and keeps which it was in
;; <InterruptSeen>.
;; Keeps: AX, DX, DS
;; Also: D11 (XTTR83)
.proc UnexpectedInterrupt
    push ds
    push dx
    push ax
    call SetDataSegment
    mov al, $0B                         ; <InterruptControl> gives the interrupt that is being served
    out InterruptControl, al
    nop
    in al, InterruptControl
    mov ah, al
    or al, ah
    jnz Mask
    mov ah, $FF                         ; none is, so a program called it
    jmps Keep
    ;; Also: HW_INT (XTTR83)
    Mask:
    in al, InterruptMask
    or al, ah
    out InterruptMask, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    ;; Also: SET_INTR_FLAG (XTTR83)
    Keep:
    mov [InterruptSeen], ah
    pop ax
    pop dx
    pop ds
    ;; The interrupts that a program may take have only this, until it does.
    ;; Also: DUMMY_RETURN (XTTR83)
    Return:
    iret
    .res $FFF53-*, $FF
.endproc
.endif

;; The interrupts that a program may take, until it does. The XT's vectors have <UnexpectedInterrupt::Return> for them,
;; and this is there only because the PC's BIOS has it here.
;; Also: DUMMY_RETURN (PCTR83)
.proc DoNothing
    iret
.endproc

;; Interrupt 5: prints the page that shows, unless that is going on already. <PrintScreenState> tells how it went.
;; Keeps: AX, BX, CX, DX, DS
;; Also: PRINT_SCREEN (PCTR83)
.proc PrintScreen
    sti
    push ds
    push ax
    push bx
    push cx
    push dx
    mov ax, PRINT_SCREEN_DATA
    mov ds, ax
    cmp byte [PrintScreenState], 1
    jz Done
    mov byte [PrintScreenState], 1
    mov ah, 15
    int $10

    ; CH has the rows, and CL the columns.
    mov cl, ah
    mov ch, 25
    call PrintNewLine
    push cx
    mov ah, 3
    int $10
    pop cx
    push dx                             ; where the cursor was
    xor dx, dx
    ;; Also: PRI10 (PCTR83)
    NextCharacter:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    or al, al
    jnz HaveCharacter
    mov al, ' '
    ;; Also: PRI15 (PCTR83)
    HaveCharacter:
    push dx
    xor dx, dx
    xor ah, ah
    int $17
    pop dx
    test ah, $25                        ; a time out, or out of paper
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
    mov byte [PrintScreenState], 0
    jmps Done
    ;; Also: ERR10 (PCTR83)
    Failed:
    pop dx
    mov ah, 2
    int $10
    mov byte [PrintScreenState], $FF
    ;; Also: EXIT (PCTR83)
    Done:
    pop dx
    pop cx
    pop bx
    pop ax
    pop ds
    iret
.endproc

;; Starts a new line on the first printer.
;; Out: AH = the printer's status, DX = 0
;; Also: CRLF (PCTR83)
.proc PrintNewLine
    xor dx, dx
    xor ah, ah
    mov al, $0A                         ; a line feed
    int $17
    xor ah, ah
    mov al, $0D                         ; a carriage return
    int $17
    ret
.if VERSION <= 2
    .res $FFFF0-*, $FF
.endif
.endproc

.if VERSION = 3

;; A parity error in the memory on the expansion bus.
;; Also: D1 (PCTR83)
ExpansionParityMessage:
    .byte "PARITY CHECK 2", CARRIAGE_RETURN, LINE_FEED

;; The diskette controller or drive 0 is bad.
;; Also: F3 (PCTR83)
DisketteMessage:
    .byte "601", CARRIAGE_RETURN, LINE_FEED
    .res $FFFF0-*, $FF
.endif

.if VERSION >= 4

;; Shows a segment as an address, with a 0 and a blank after it.
;; In: DX = the segment
;; Out: AH = <DisplayMode>, BH = 0, CL = 4
;; Keeps: DX
;; Also: PRT_SEG (XTTR83)
.proc PrintSegment
    mov al, dh
    call PrintByte
    mov al, dl
    call PrintByte
    mov al, '0'
    call PrintCharacter
    mov al, ' '
    call PrintCharacter
    ret
    .res $FFFF0-*, $FF
.endproc
.endif

;; The first instruction, at the address where the 8088 starts.
.proc PowerOn
    jmpf BIOS_SEGMENT:TestProcessor-ROM_BASE
.endproc

ReleaseDate:
.if VERSION = 5
    .byte "11/08/82"
.endif
.if VERSION = 4
    .byte "08/16/82"
.endif
.if VERSION = 3
    .byte "10/27/82"
.endif
.if VERSION = 2
    .byte "10/19/81"
.endif
.if VERSION = 1
    .byte "04/24/81"
.endif
.if VERSION >= 4
    .byte $FF

;; Which machine it is, for programs: $FF, a PC, or $FE, an XT. The first version has the PC's.
MachineModel:
.if VERSION = 4
    .byte $FF
.else
    .byte $FE
.endif
.endif

;; Makes the sum of the ROM's bytes 0, with the bytes before it.
RomChecksum:
.if VERSION = 5
    .byte $28
.endif
.if VERSION = 4
    .byte $73
.endif
.if VERSION = 3
    .byte $FF, $FF, $77
.endif
.if VERSION = 2
    .byte $FF, $FF, $9B
.endif
.if VERSION = 1
    .byte $FF, $FF, $EB
.endif
