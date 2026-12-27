; retrocore: style=strict

;; Short services, and what the others share: the registers on the stack, the addresses of characters and dots, the
;; beep, the clock and the timer's interrupt.

;; Interrupt $11: what the machine has.
;; Out: AX = <Equipment>
;; Keeps: BX, DS
.proc ReadEquipment
    push bx
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    lea bx, [Equipment]
    mov ax, [bx]
    pop ds
    pop bx
    iret
.endproc

;; Interrupt $12: how much memory there is.
;; Out: AX = <MemorySize>, in kilobytes
;; Keeps: BX, DS
.proc ReadMemorySize
    push bx
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    lea bx, [MemorySize]
    mov ax, [bx]
    pop ds
    pop bx
    iret
.endproc

;; Saves an interrupt's registers for <RestoreRegisters>. From the stack's top they are ES, DS, BP, DI, SI, DX, CX and
;; BX, a word each, so a service that gives CX back puts it at [BP+12].
;; Out: BP = where they are on the stack, interrupts on
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
.proc SaveRegisters
    sti
    push cx
    push dx
    push si
    push di
    push bp
    push ds
    push es
    mov bp, sp

    ; The return address, whose place BX takes.
    push word [bp+14]
    mov [bp+14], bx
    ret
.endproc

;; Ends an interrupt that began with <SaveRegisters>.
.proc RestoreRegisters
    pop es
    pop ds
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    iret
.endproc

;; Checks the number of a service's function.
;; In: AH = the function, DI = twice the number of functions
;; Out: DI = twice the function, for a table of words, DS = the BIOS's segment, carry = set when there is no such
;;     function
;; Keeps: AX, BX, CX, DX, SI, BP, ES
.proc CheckFunction
    push ax
    mov al, ah
    xor ah, ah
    shl ax, 1
    cmp ax, di
    mov di, ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    jae None
    clc
    ret
    None:
    stc
    ret
.endproc

;; In: BL = 0 for the place in DX, or 1 for the cursor's, DH = the row, DL = the column, BH = the page, which counts
;;     only in the text modes
;; Out: ES:BX = the character's place in the display's memory
;; Keeps: AX, CX, DX, SI, DI, BP, DS
.proc FindTextPlace
    push ax
    push dx
    push di
.if VERSION = 2
    mov ax, [Equipment]
    and al, $30
    cmp al, $30
    mov ax, MONOCHROME_MEMORY
    je Monochrome
.else
    mov ax, MONOCHROME_MEMORY
.endif
    cmp byte [DisplayMode], 7
    jne Color

    ; The monochrome display has one page.
    Monochrome:
    xor bh, bh
    mov es, ax
    jmps HaveSegment

    ; <COLOR_MEMORY>.
    Color:
    add ah, 8
    mov es, ax
    cmp byte [DisplayMode], 4
    jl HaveSegment
    xor bh, bh
    HaveSegment:
    cmp bl, 0
    je FindPage
    mov bl, bh
    call GetCursorPlace

    ; DI: the page's start.
    FindPage:
    xor di, di
    cmp byte [DisplayMode], 7
    je FindRow
    push dx
    mov ax, [PageLength]
    mov bl, bh
    xor bh, bh
    mul bx
    add di, ax
    pop dx
    FindRow:
    xor ah, ah
    mov al, dh
    mul byte [Columns]
    shl ax, 1
    xor dh, dh
    shl dx, 1
    add ax, dx
    mov bx, ax
    add bx, di
    pop di
    pop dx
    pop ax
    ret
.endproc

;; The place of a character's first line in a graphics mode.
;; In: DH = the row, DL = the column
;; Out: BX = its offset in <DisplaySegment>
;; Keeps: AX
.proc FindGraphicsPlace
    call FindDotOfCharacter
    ; Falls into <FindDotPlace>.
.endproc

;; The place of a dot in a graphics mode.
;; In: CX = the column, DX = the line
;; Out: BX = its byte's offset in <DisplaySegment>, CL = how many bits are to the right of the dot in its byte
;; Keeps: AX
.proc FindDotPlace
    push ax
    push cx
    push dx
    cmp byte [DisplayMode], 8
    jne Not8
    jmps Mode8
    nop
    Not8:
    cmp byte [DisplayMode], 9
    jne Not9
    jmp Mode9
    Not9:
    cmp byte [DisplayMode], 10
    jne Mode4To6
    jmp Mode10

    ; 80 bytes for two lines, one in each bank, and four dots in a byte, or eight in mode 6.
    Mode4To6:
    mov ax, $0028
    and dx, $FFFE
    mul dx
    shr cx, 1
    shr cx, 1
    cmp byte [DisplayMode], 6
    jne HaveColumn
    shr cx, 1
    HaveColumn:
    add ax, cx
    add ah, $80

    ; Bit 0 of the line is the bank.
    pop bx
    test bx, 1
    je HaveBank
    add ah, 32
    HaveBank:
    mov bx, ax
    pop ax
    cmp byte [DisplayMode], 6
    jne FourColors
    mov cx, 8
    div cx
    mov cl, 7
    sub cl, dl
    jmps Return
    FourColors:
    mov cx, 4
    div cx
    shl dx, 1
    mov cl, 6
    sub cl, dl
    Return:
    pop ax
    ret

    ; Mode 8: two dots in a byte.
    Mode8:
    mov ax, $0028
    and dx, $FFFE
    mul dx
    shr cx, 1
    add ax, cx
    add ah, $80
    pop bx
    test bx, 1
    je HaveBank8
    add ah, 32
    HaveBank8:
    mov bx, ax
    pop ax
    mov cx, 2
    div cx
    mov cx, 4
    and dl, dl
    je Return8
    mov cx, 0
    Return8:
    jmps Return

    ; Mode 9: 160 bytes for four lines, one in each bank, and two dots in a byte.
    Mode9:
    mov ax, $0050
    and dx, $FFFC
    shr dx, 1
    mul dx
    shr cx, 1
    add ax, cx
    add ah, $80

    ; Bits 0 and 1 of the line are the bank.
    pop bx
    and bx, $0003
    cmp bx, 3
    jb Bank2
    add ah, 32
    Bank2:
    cmp bx, 2
    jb Bank1
    add ah, 32
    Bank1:
    cmp bx, 1
    jb HaveBank9
    add ah, 32
    HaveBank9:
    mov bx, ax
    pop ax
    mov cx, 2
    div cx
    mov cx, 4
    and dl, dl
    je Return9
    mov cx, 0
    Return9:
    jmps Return

    ; Mode 10: the same, with eight dots in two bytes.
    Mode10:
    mov ax, $0050
    and dx, $FFFC
    shr dx, 1
    mul dx
    shr cx, 1
    shr cx, 1
    and cx, $FFFE
    add ax, cx
    add ah, $80
    pop bx
    and bx, $0003
    cmp bx, 3
    jb Bank2Of10
    add ah, 32
    Bank2Of10:
    cmp bx, 2
    jb Bank1Of10
    add ah, 32
    Bank1Of10:
    cmp bx, 1
    jb HaveBank10
    add ah, 32
    HaveBank10:
    mov bx, ax
    pop ax
    mov cx, 8
    div cx
    mov cx, 7
    sub cx, dx
    jmp Return
.endproc

;; Out: CX = the column of a character's first dot, DX = its line
;; In: DH = the row, DL = the column
;; Keeps: AX, BX
.proc FindDotOfCharacter
    xor ch, ch
    mov cl, dl
    shl cx, 1
    shl cx, 1
    shl cx, 1
    mov dl, dh
    xor dh, dh
    shl dx, 1
    shl dx, 1
    shl dx, 1
    ret
.endproc

;; In: BL = the page
;; Out: DH = the cursor's row, DL = its column
;; Keeps: AX, BX, CX
.proc GetCursorPlace
    push bx
    xor bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    pop bx
    ret
.endproc

;; Moves two places by a row of text: down when the window scrolls up, or up.
;; In: SI = a place, DI = another, BP = the stack of <ScrollWindow>
;; Out: SI = its new place, DI = the other's
;; Keeps: AX, BX, CX, DX
.proc NextTextRow
    push dx
    mov dx, [Columns]
    shl dx, 1
    cmp word [bp+4], 0
    jne Up
    add si, dx
    add di, dx
    jmps Return
    nop
    Up:
    sub si, dx
    sub di, dx
    Return:
    pop dx
    ret
.endproc

;; Moves two places by a row of characters in a graphics mode: down when the window scrolls up, or up.
;; In: SI = a place, DI = another, BP = the stack of <ScrollGraphics>
;; Out: SI = its new place, DI = the other's
;; Keeps: AX, BX, CX, DX
.proc NextGraphicsRow
    push ax
    mov ax, $0140
    cmp word [bp+4], 0
    je Move
    neg ax
    Move:
    add si, ax
    add di, ax
    pop ax
    ret
.endproc

;; Turns a color adapter's picture off in modes 2 and 3, at the next vertical retrace, so that a scroll makes no snow.
;; Keeps: AX, BX, CX, DX
.proc HidePicture
    push ax
    push dx
    call CheckSnow
    jae Return
    mov dx, VideoArray
    cli
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    sti
    mov dx, ColorMode
    mov al, [ModeRegister]
    and al, $37
    out dx, al
    Return:
    pop dx
    pop ax
    ret
.endproc

;; Turns the picture on again after <HidePicture>.
;; Keeps: BX, CX
.proc ShowPicture
    call CheckSnow
    jae Return
    mov dx, ColorMode
    mov al, [ModeRegister]
    out dx, al
    Return:
    ret
.endproc

;; Sounds the speaker for a short time.
;; Keeps: AX, BX, CX, DX
.proc Beep
    push ax
.if VERSION = 2
    push cx

    ; A square wave of 1,193,182/1792 = 666 Hz from counter 2.
    mov al, TIMER2_SQUARE
    out TimerControl, al
    mov ax, $0700
    out Timer2, al
    mov al, ah
    out Timer2, al
    in al, BoardControl
    mov ah, al
    or al, 3
    out BoardControl, al
    mov cx, $4000
.else
    push bx
    push cx

    ; 32 cycles, each a loop with the speaker's cone out and one with it in.
    mov bx, 32
    in al, BoardControl
    push ax
    Cycle:
    and al, $FC
    out BoardControl, al
    mov cx, 288
.endif
    HoldOut:
    loop HoldOut
.if VERSION = 2
    mov al, ah
.else
    or al, 2
    out BoardControl, al
    mov cx, 288
    HoldIn:
    loop HoldIn
    dec bx
    jne Cycle
    pop ax
.endif
    out BoardControl, al
    pop cx
.if VERSION = 1
    pop bx
.endif
    pop ax
    ret
.endproc

;; Out: carry = set in modes 2 and 3, in which a color adapter makes snow
;; Keeps: AX, BX, CX, DX
.proc CheckSnow
    cmp byte [DisplayMode], 2
    jl No
    cmp byte [DisplayMode], 3
    jg No
    stc
    ret
    No:
    clc
    ret
.endproc

;; Interrupt $1A: the clock's services, and which sound the machine gives out.
;; In: AH = 0 to read the time, 1 to set it, $80 to choose the sound, CX = the time's high word, DX = its low word, in
;;     ticks since midnight, AL = the sound: 0, the timer; 2, the expansion bus; 3, the sound chip
;; Out: for function 0, CX = the time's high word, DX = its low word, AL = not 0 when midnight passed since the last
;;     call
;; Keeps: DS
.proc TimeServices
    push ds
    cs
    mov ds, [DataSegment-ROM_BASE]
    cmp ah, $80
    je ChooseSound
    or ah, ah
    je Read
    dec ah
    je Set
    jmps Return
    Read:
    mov dx, [Ticks]
    mov cx, [TicksHigh]
    mov al, [MidnightPassed]
    mov byte [MidnightPassed], 0
    jmps Return
    Set:
    mov byte [MidnightPassed], 0
    mov [Ticks], dx
    mov [TicksHigh], cx
    xor ah, ah
    Return:
    pop ds
    iret

    ; Bits 5 and 6 of <BoardControl>.
    ChooseSound:
    push cx
    mov ah, al
    in al, BoardControl
    and al, $9F
    and ah, 3
    mov cl, 5
    rol ah, cl
    or al, ah
    out BoardControl, al
    pop cx
    jmps Return
.endproc

;; Interrupt 8, 18.2 times a second: counts the ticks, stops the diskette's motor in time, and calls interrupt $1C for
;; the programs.
;; Keeps: AX, DX, DS
.proc TimerInterrupt
    push ax
    push dx
    push ds
    xor dx, dx
    cs
    mov ds, [DataSegment-ROM_BASE]
    inc word [Ticks]
    jne CheckMidnight
    inc word [TicksHigh]

    ; A day has $1800B0 ticks.
    CheckMidnight:
    cmp word [Ticks], $00B0
    jne CheckMotor
    cmp word [TicksHigh], 24
    jne CheckMotor
    inc byte [MidnightPassed]
    mov [Ticks], dx
    mov [TicksHigh], dx

    ; $0F selects drive 3, with no motor on.
    CheckMotor:
    dec byte [MotorCount]
    jne CallProgram
    mov dx, DisketteControl
    mov al, $0F
    out dx, al
    and byte [MotorsOn], $F0
    CallProgram:
    int $1C
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop ds
    pop dx
    pop ax
    iret
.if VERSION = 1
    .repeat 489
    .word $ADDE
.endrepeat
    .byte $FF
.endif
.endproc
