; retrocore: style=strict

;; The serial ports: their services and their test. The tests' count is here too.

;; Tells the factory's equipment that the next test begins: its number, which counts down.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MFG_UP (PCJR83)
.proc NextTest
    push ax
    push ds
    mov ax, TEST_DATA
    mov ds, ax
    mov al, [TestNumber]
    out FactoryPort, al
    dec al
    mov [TestNumber], al
    pop ds
    pop ax
    ret
    .res $FE6F2-*
.endproc

;; The address of <BootServices> in the PC's BIOS.
.proc BootEntry
    jmp BootServices
.endproc

;; Lets a serial port's interrupt through, and forgets one that has come.
;; In: DI = the offset of the interrupt's mask, in the ROM
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: SUI (PCJR83)
.proc AllowSerialInterrupt
    push ax
    sti
    cs
    mov ah, [di]
    and [LastInterrupt], ah
    in al, InterruptMask
    and al, ah
    out InterruptMask, al
    pop ax
    ret
.endproc

;; Waits for the interrupt controller to have passed on a serial port's interrupt.
;; In: DI = the offset of the interrupt's mask, in the ROM
;; Out: carry = set if it hasn't come
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: C5059 (PCJR83)
.proc WaitForController
    push cx
    sub cx, cx
    cs
    mov al, [di]
    xor al, $FF
    NextLook:
    test [LastInterrupt], al
    jne Done
    loop NextLook

    ; The last test left carry clear for the other end.
    stc
    Done:
    pop cx
    ret
.endproc

;; Waits until an 8250 has no interrupt for the processor.
;; In: DX = the port of its interrupt identification
;; Out: carry = set if it still has one, AL = the last identification
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: W8250C (PCJR83)
.proc WaitForNoInterrupt
    push cx
    sub cx, cx
    NextLook:
    in al, dx
    cmp al, 1
    je None
    loop NextLook
    stc
    jmps Done
    None:
    clc
    Done:
    pop cx
    ret
.endproc

;; What the 8250 divides its clock of 1.7898 MHz by, for 110, 150, 300, 600, 1,200, 2,400 and 4,800 bits a second. The
;; last is 4,800 again, as the PCjr can't keep up with 9,600.
;; Also: A1 (PCJR83)
BaudDivisors:
    .word 1017
    .word 746
    .word 373
    .word 186
    .word 93
    .word 47
    .word 23
    .word 23

;; Interrupt $14: a serial port's services. A port that isn't there, or another function, gets no answer.
;; In: AH = 0 to set the port up, 1 to send, 2 to receive, 3 to read the status, AL = how to set it up, or the character
;; to send: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX = the port, 0 or 1
;; Out: AH = the line's status, or after a time out bit 7 and what the port that it waited for gave last, which is often
;; the modem's status, AL = the modem's status, or the character sent or received
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO (PCJR83)
.proc SerialServices
    sti
    push ds
    push dx
    push si
    push di
    push cx
    push bx
    mov si, dx
    mov di, dx
    shl si, 1
    call SetDataSegment
    mov dx, [si+SerialPorts]
    or dx, dx
    jz Return
    or ah, ah
    jz SetUp
    dec ah
    jz Send
    dec ah
    jz Receive
    dec ah
    jnz Return
    jmp ReadStatus
    Return:
    pop bx
    pop cx
    pop di
    pop si
    pop dx
    pop ds
    iret
    SetUp:
    mov ah, al
    add dx, 3
    mov al, $80
    out dx, al
    mov dl, ah
    mov cl, 4
    rol dl, cl
    and dx, $000E
    mov di, BaudDivisors-ROM_BASE
    add di, dx
    mov dx, [si+SerialPorts]
    inc dx
    cs
    mov al, [di+1]
    out dx, al
    dec dx
    cs
    mov al, [di]
    out dx, al
    add dx, 3
    mov al, ah
    and al, $1F
    out dx, al
    dec dx
    dec dx
    mov al, 0
    out dx, al
    jmps ReadStatus
    Send:
    push ax
    add dx, 4
    mov al, 3
    out dx, al
    inc dx
    inc dx
    mov bh, $30
    call WaitForStatus
    je Ready
    SendTimeOut:
    pop cx
    mov al, cl
    TimeOut:
    or ah, $80
    jmps Return
    Ready:
    dec dx
    mov bh, $20
    call WaitForStatus
    jnz SendTimeOut
    sub dx, 5
    pop cx
    mov al, cl
    out dx, al
    jmps Return
    Receive:
    add dx, 4
    mov al, 1
    out dx, al
    inc dx
    inc dx
    mov bh, $20
    call WaitForStatus
    jnz TimeOut
    dec dx
    WaitForCharacter:
    in al, dx
    test al, 1
    jnz HaveCharacter
    test byte [BreakPressed], $80       ; Ctrl and Break end the wait for a character
    jz WaitForCharacter
    jmps TimeOut
    HaveCharacter:
    and al, %00011110
    mov ah, al
    mov dx, [si+SerialPorts]
    in al, dx
    jmp Return
    ReadStatus:
    mov dx, [si+SerialPorts]
    add dx, 5
    in al, dx
    mov ah, al
    inc dx
    in al, dx
    jmp Return
.endproc

;; Waits until bits of a port are all 1.
;; In: BH = the bits, DX = the port, DI = the serial port's number
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCJR83)
.proc WaitForStatus
    mov bl, [di+SerialTimeouts]
    ;; Also: WFS0 (PCJR83)
    NextRound:
    sub cx, cx
    ;; Also: WFS1 (PCJR83)
    NextRead:
    in al, dx
    mov ah, al
    and al, bh
    cmp al, bh
    je Done
    loop NextRead
    dec bl
    jnz NextRound
    or bh, bh
    ;; Also: WFS_END (PCJR83)
    Done:
    ret
.endproc

;; Reads counter 1 of the timer.
;; Out: AX = its count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: READ_TIME (PCJR83)
.proc ReadTimer1
    mov al, $40
    out TimerControl, al
    push ax
    pop ax
    in al, Timer1
    mov ah, al
    push ax
    pop ax
    in al, Timer1
    xchg al, ah
    ret
    .res $FE82E-*
.endproc

;; The address of <KeyboardServices> in the PC's BIOS.
.proc KeyboardServicesEntry
    jmp KeyboardServices
.endproc

;; Tests an 8250: its registers' zeros, each interrupt that it can make, and characters that it sends to itself.
;; In: DX = its first port
;; Out: carry = set after an error, BH = $23 for the serial port and $24 for the modem, BL = the error: 2 to 5, a
;; register's zeros, 6 on, the interrupts in turn, $10 for the interrupt controller, and $10 more when an interrupt
;; doesn't end
;; Also: UART (PCJR83)
.proc TestSerialPort
    push ds
    in al, InterruptMask
    push ax
    or al, %00000001                    ; no ticks meanwhile
    out InterruptMask, al
    pushf
    push dx
    call SetDataSegment
    call CheckSerialZeros
    jnc ZerosRight
    jmp SetFailed
    ZerosRight:
    mov di, PrinterPortTableEnd-ROM_BASE
    xor si, si
    cmp dh, 2
    jne HaveMask
    inc si
    inc di
    HaveMask:
    call AllowSerialInterrupt
    inc bl
    inc dx

    ; Interrupt: a byte has come.
    mov al, 1
    out dx, al
    push bx
    add dx, 4
    mov ah, 1
    mov bx, $0400
    mov cx, 3
    call TestSerialInterrupt
    pop bx
    cmp al, $FF
    je ToFailed
    call WaitForController
    jc ToControllerFailed
    dec dx
    dec dx
    in al, dx
    inc dx
    inc dx
    call WaitForNoInterrupt
    jnc TestSend
    jmp NotEnded
    TestSend:
    call AllowSerialInterrupt
    inc bl

    ; Interrupt: ready to send. Not all makes of the 8250 do it the same way, so its not coming is no error.
    dec dx
    mov al, 2
    out dx, al
    jmps *+2
    inc dx
    sub cx, cx
    WaitForEmpty:
    in al, dx
    cmp al, 2
    je SendCame
    loop WaitForEmpty
    jmps TestLineStatus
    SendCame:
    call WaitForController
    jc ToControllerFailed
    call WaitForNoInterrupt
    jnc TestLineStatus
    jmp NotEnded
    ToFailed:
    jmps Failed
    ToControllerFailed:
    jmps ControllerFailed

    ; Interrupt: the line's status, for each of an overrun, a parity error, a framing error and a break.
    TestLineStatus:
    dec dx
    mov al, 4
    out dx, al
    add dx, 4
    mov cx, 3
    mov bp, 4
    mov ah, 2
    NextLineBit:
    call AllowSerialInterrupt
    inc bl
    push bx
    mov bx, $0601
    call TestSerialInterrupt
    pop bx
    and al, %00011110
    cmp al, ah
    jne Failed
    call WaitForController
    jc ControllerFailed
    sub dx, 3
    call WaitForNoInterrupt
    jc NotEnded
    dec bp
    je TestModemStatus
    shl ah, 1
    add dx, 3
    jmps NextLineBit

    ; Interrupt: the modem's status, for a change of each of four lines.
    TestModemStatus:
    add dx, 4
    in al, dx
    jmps *+2
    sub dx, 5
    mov al, 8
    out dx, al
    add dx, 5
    mov cx, 4
    mov bp, 4
    mov ah, 1
    NextModemBit:
    call AllowSerialInterrupt
    inc bl
    push bx
    mov bx, 1
    call TestSerialInterrupt
    pop bx
    and al, %00001111
    cmp al, ah
    jne Failed
    call WaitForController
    jc ControllerFailed
    sub dx, 4
    call WaitForNoInterrupt
    jc NotEnded
    dec bp
    je TestLoop
    shl ah, 1
    add dx, 4
    jmps NextModemBit
    ControllerFailed:
    mov bl, $10
    Failed:
    jmps SetFailed
    TestLoop:
    inc dx
    call SetUpFactoryPort

    ; Loop mode: what the 8250 sends comes back in. The test that sends is in the ROM's tests.
    add dx, 4
    in al, dx
    jmps *+2
    or al, %00010000
    out dx, al
    jmps *+2
    inc dx
    inc dx
    in al, dx
    jmps *+2
    sub dx, 6
    in al, dx
    inc dx
    mov al, 0
    int $84
    mov cl, 0
    jnc CleanUp
    NotEnded:
    add bl, $10
    SetFailed:
    mov cl, 1
    CleanUp:
    pop dx
    push bx
    call CheckSerialZeros
    pop bx
    cs
    mov ah, [di]
    and [LastInterrupt], ah
    xor ah, $FF
    in al, InterruptMask
    or al, ah
    out InterruptMask, al
    popf
    or cl, cl
    je Passed
    mov bh, $24
    cmp dh, 2
    jne HavePort
    mov bh, $23
    HavePort:
    stc
    jmps Return
    Passed:
    clc
    Return:
    pop ax
    out InterruptMask, al
    pop ds
    ret
    .res $FE987-*
.endproc

;; The address of <KeyboardInterrupt> in the PC's BIOS.
.proc KeyboardInterruptEntry
    jmp KeyboardInterrupt
.endproc
