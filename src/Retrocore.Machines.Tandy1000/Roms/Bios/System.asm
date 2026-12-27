; retrocore: style=strict

;; The vectors, the printing of the screen, and where the processor starts.

.if VERSION = 2

;; Where an IBM PC has its <TimeServices>.
.proc OldTimeServices
    jmp TimeServices
    .res $FFEA5-*, $FF
.endproc

;; Where an IBM PC has its <TimerInterrupt>.
.proc OldTimerInterrupt
    jmp TimerInterrupt
    .res $FFEF3-*, $FF
.else
    .repeat 66
    .word $ADDE
.endrepeat
    .byte $FF
.endif
.if VERSION = 2
.endproc
.endif

;; The offsets of interrupts 8 to 31: the timer, the keyboard, the hard disk, the two serial ports, the vertical
;; retrace, the diskette and the printer, and then $10 to $1F, of which <ModeTable>, <DisketteTable> and <HighFont> are
;; no code.
Vectors:
.if VERSION = 2
    .word OldTimerInterrupt-ROM_BASE, KeyboardInterrupt-ROM_BASE, UnexpectedInterrupt-ROM_BASE
.else
    .word TimerInterrupt-ROM_BASE, KeyboardInterrupt-ROM_BASE, UnexpectedInterrupt-ROM_BASE
.endif
    .word UnexpectedInterrupt-ROM_BASE, UnexpectedInterrupt-ROM_BASE, UnexpectedInterrupt-ROM_BASE
    .word DisketteInterrupt-ROM_BASE, UnexpectedInterrupt-ROM_BASE
    .word DisplayServices-ROM_BASE, ReadEquipment-ROM_BASE, ReadMemorySize-ROM_BASE
.if VERSION = 2
    .word OldDisketteServices-ROM_BASE, SerialServices-ROM_BASE, CassetteServices-ROM_BASE
    .word KeyboardServices-ROM_BASE, PrinterServices-ROM_BASE, StartWithoutSystem-ROM_BASE
    .word BootServices-ROM_BASE, OldTimeServices-ROM_BASE, DoNothing-ROM_BASE
.else
    .word DisketteServices-ROM_BASE, SerialServices-ROM_BASE, CassetteServices-ROM_BASE
    .word KeyboardServices-ROM_BASE, PrinterServices-ROM_BASE, StartWithoutSystem-ROM_BASE
    .word BootServices-ROM_BASE, TimeServices-ROM_BASE, DoNothing-ROM_BASE
.endif
    .word DoNothing-ROM_BASE, ModeTable-ROM_BASE, DisketteTable-ROM_BASE
    .word HighFont-ROM_BASE

;; The offsets of interrupts 0 to 7.
FirstVectors:
    .word DoNothing-ROM_BASE, DoNothing-ROM_BASE, DoNothing-ROM_BASE
    .word DoNothing-ROM_BASE, DoNothing-ROM_BASE, PrintScreen-ROM_BASE
    .word DoNothing-ROM_BASE, DoNothing-ROM_BASE

;; What <LowFontVector> gets.
LowFontOffset:
    .word Font-ROM_BASE

;; The BIOS's segment of variables, for interrupts.
DataSegment:
    .word BIOS_DATA
.if VERSION = 2
    .res $FFF53-*, $FF
.else
    .res $FFF53-*
.endif

;; An interrupt that does nothing.
.proc DoNothing
    iret
.endproc

;; Interrupt 5: prints the screen's characters on the first printer, and puts the cursor back. That is right only for
;; page 0: from another page the cursor gets page 0's place, and <PrintScreenState> stays 1, so nothing prints any more.
;; Keeps: AX, BX, CX, DX, DS
.proc PrintScreen
    push ax
    push bx
    push cx
    push dx
    push ds
    mov ax, PRINT_SCREEN_DATA
    mov ds, ax
    xor bx, bx

    ; Not while it is printing already.
    cmp byte [bx], 1
    je Return
    mov byte [bx], 1
    sti
    mov ah, 3
    int $10

    ; CL: the columns.
    push dx
    mov ah, 15
    int $10
    mov cl, ah
    call PrintNewLine
    xor dx, dx
    NextColumn:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    cmp al, 0

    ; A character 0 is a blank.
    jne Print
    mov al, 32
    Print:
    call PrintOne
    jne Stop
    inc dl
    cmp dl, cl
    jne NextColumn
    call PrintNewLine
    xor dl, dl
    inc dh
    cmp dh, 25
    jne NextColumn
    mov cl, 0
    Stop:
    pop dx
    mov ah, 2
    int $10

    ; CL: 0, or $FF after an error.
    mov [bx], cl
    Return:
    pop ds
    pop dx
    pop cx
    pop bx
    pop ax
    iret
.endproc

;; Prints a character for <PrintScreen>.
;; In: AL = the character
;; Out: zero = clear after an error or a time out, CL = $FF then
;; Keeps: DX
.proc PrintOne
    push dx
    xor ah, ah
    xor dx, dx
    int $17
    and ah, 9
    cmp ah, 0
    je Return
    mov cl, $FF
    Return:
    pop dx
    ret
.endproc

;; Goes to the printer's next line for <PrintScreen>. After an error it doesn't return, but stops the printing.
.proc PrintNewLine
    mov al, CARRIAGE_RETURN
    call PrintOne
    jne Stop
    mov al, LINE_FEED
    call PrintOne
    jne Stop
    ret
    Stop:
    pop dx
    jmps PrintScreen::Stop
.if VERSION = 2
    .res $FFFF0-*, $FF
.else
    .res $FFFF0-*
.endif
.endproc

;; Where the processor starts.
.proc PowerOn
    jmpf BIOS_SEGMENT:Restart-ROM_BASE
.endproc

;; When Tandy finished this BIOS.
BiosDate:
.if VERSION = 2
    .byte "07/14/86"
.else
    .byte "03/05/85"
.endif
    .res $100000-*, $FF
