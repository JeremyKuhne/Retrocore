; retrocore: style=strict

;; The services for the serial adapters, and a message of the startup's.

;; What the 8250 divides its clock of 1.8432 MHz by, for 110, 150, 300, 600, 1,200, 2,400, 4,800 and 9,600 bits a
;; second.
;; Also: A1 (PCTR83)
BaudDivisors:
    .word 1047
    .word 768
    .word 384
    .word 192
    .word 96
    .word 48
    .word 24
    .word 12

.if VERSION >= 3

;; Interrupt $14: a serial adapter's services. An adapter that isn't there, or another function, gets no answer.
;; In: AH = 0 to set the adapter up, 1 to send, 2 to receive, 3 to read the status, AL = the character to send, or how
;;     to set it up: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX = the
;;     adapter, 0 to 3
;; Out: AH = the line's status, of which a receive gives the errors alone; after a time out, the last status read, the
;;     line's or the modem's, with bit 7 set, AL = the modem's status, or the character sent or received, or 0 after a
;;     receive's time out
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO (PCTR83)
.proc SerialServices
    sti
    push ds
    push dx
    push si
    push di
    push cx
    push bx

    ; SI is the place in <SerialPorts>, and DI in <SerialTimeouts>.
    mov si, dx
    mov di, dx
    shl si, 1
    call SetDataSegment
    mov dx, [si]                        ; <SerialPorts> is at 0
    or dx, dx
    jz Return
    or ah, ah
    jz SetUp
    dec ah
    jz Send
    dec ah
    jz Receive
    Status:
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

    ; Bit 7 of the line control makes the first two ports the divisor.
    SetUp:
    mov ah, al
    add dx, 3
    mov al, $80
    out dx, al

    ; Bits 5 to 7 go to bits 1 to 3.
    mov dl, ah
    mov cl, 4
    rol dl, cl
    and dx, $000E
    mov di, BaudDivisors-ROM_BASE
    add di, dx
    mov dx, [si]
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
    and al, $1F                         ; the word length, the stop bits and the parity
    out dx, al
    dec dx
    dec dx
    mov al, 0                           ; no interrupts
    out dx, al
    jmps ReadStatus

    ; The terminal is ready, and asks to send.
    Send:
    push ax
    add dx, 4
    mov al, 3
    out dx, al
    inc dx
    inc dx
    mov bh, $30                         ; the modem is ready, and clear to send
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
    mov bh, $20                         ; the 8250 can take a character
    call WaitForStatus
    jnz SendTimeOut
    sub dx, 5
    pop cx
    mov al, cl
    out dx, al
    jmps Return

    ; The terminal is ready.
    Receive:
    add dx, 4
    mov al, 1
    out dx, al
    inc dx
    inc dx
    mov bh, $20                         ; the modem is ready
    call WaitForStatus
    jnz TimeOut
    dec dx
    mov bh, 1                           ; a character has come
    call WaitForStatus
    jnz TimeOut
    and ah, %00011110                   ; overrun, parity, framing and break
    mov dx, [si]
    in al, dx
    jmp Return

    ; The line's status, and then the modem's.
    ReadStatus:
    mov dx, [si]
    add dx, 5
    in al, dx
    mov ah, al
    inc dx
    in al, dx
    jmp Return
.endproc
.endif

.if VERSION <= 2

;; Interrupt $14: a serial adapter's services. An adapter that isn't there, or another function, gets no answer.
;; The 1981 versions wait for a character until Ctrl and Break.
;; In: AH = 0 to set the adapter up, 1 to send, 2 to receive, 3 to read the status, AL = the character to send, or how
;;     to set it up: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX = the
;;     adapter, 0 to 3
;; Out: AH = the line's status, of which a receive gives the errors alone, or 0 after a character was sent; after a time
;;     out bit 7 is set, but not in version 1 when a send finds the modem not ready, AL = the modem's status, or the
;;     character sent or received, or the line's status when Ctrl and Break ended a receive
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO (PCTR83)
.proc SerialServices
    sti
    push ds
    push dx
    push si
    push di
    push cx
    mov si, dx
    shl si, 1
    mov dx, BIOS_DATA
    mov ds, dx
    mov dx, [si+SerialPorts]
    or dx, dx
    jz Return
    or ah, ah
    jz SetUp
    dec ah
    jz Send
    dec ah
    jnz Status
    jmp Receive
    Status:
    dec ah
    jnz Return
    jmp ReadStatus
    Return:
    pop cx
    pop di
    pop si
    pop dx
    pop ds
    iret

    ; Bit 7 of the line control makes the first two ports the divisor.
    SetUp:
    mov ah, al
    add dx, 3
    mov al, $80
    out dx, al

    ; Bits 5 to 7 go to bits 1 to 3.
    mov dl, ah
    rol dl, 1
    rol dl, 1
    rol dl, 1
    rol dl, 1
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
    and al, $1F                         ; the word length, the stop bits and the parity
    out dx, al
    sub dx, 2
    mov al, 0                           ; no interrupts
    out dx, al
    jmps ReadStatus

    ; The terminal is ready, and asks to send. Each of the three waits is 65,536 reads of the port.
    Send:
    push ax
    add dx, 4
    mov al, 3
    out dx, al
    xor cx, cx
    add dx, 2
    WaitForModem:
    in al, dx
    test al, $20                        ; is the modem ready?
    jnz WaitForClear
    loop WaitForModem
    pop ax
.if VERSION = 2
    or ah, $80
.else
    or ah, 80                           ; 80, not $80: no time out for the caller to see
.endif
    jmps Return
    WaitForClear:
    sub cx, cx
    NextClear:
    in al, dx
    test al, $10                        ; is it clear to send?
    jnz WaitForSender
    loop NextClear
    pop ax
    or ah, $80
    jmps Return
    WaitForSender:
    dec dx
    sub cx, cx
    NextSender:
    in al, dx
    test al, $20                        ; can the 8250 take a character?
    jnz SendIt
    loop NextSender
    pop ax
    or ah, $80
    jmps Return
    SendIt:
    sub dx, 5
    pop cx
    mov al, cl
    out dx, al
    jmp Return
    Receive:
    and byte [BreakPressed], $7F        ; Ctrl and Break end the wait for a character

    ; The terminal is ready.
    add dx, 4
    mov al, 1
    out dx, al
    add dx, 2
    sub cx, cx
    NextReady:
    in al, dx
    test al, $20                        ; is the modem ready?
    jnz WaitForCharacter
    loop NextReady
    ReceiveTimeOut:
    mov ah, $80
    jmp Return
    WaitForCharacter:
    dec dx

    ; There is no time out here.
    NextCharacter:
    in al, dx
    test al, 1                          ; has a character come?
    jnz HaveCharacter
    test byte [BreakPressed], $80
    jz NextCharacter
    jmps ReceiveTimeOut
    HaveCharacter:
    and al, %00011110                   ; overrun, parity, framing and break
    mov ah, al
    mov dx, [si+SerialPorts]
    in al, dx
    jmp Return

    ; The line's status, and then the modem's.
    ReadStatus:
    mov dx, [si+SerialPorts]
    add dx, 5
    in al, dx
    mov ah, al
    inc dx
    in al, dx
    jmp Return
.endproc
.endif

.if VERSION >= 3

;; Waits until bits of a port are all 1.
;; In: BH = the bits, DX = the port, DI = the adapter, 0 to 3
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCTR83)
.proc WaitForStatus
    mov bl, [di+SerialTimeouts]
    ;; Also: WFS0 (PCTR83)
    NextRound:
    sub cx, cx
    ;; Also: WFS1 (PCTR83)
    NextRead:
    in al, dx
    mov ah, al
    and al, bh
    cmp al, bh
    je Done
    loop NextRead
    dec bl
    jnz NextRound
    or bh, bh                           ; not zero
    ;; Also: WFS_END (PCTR83)
    Done:
    ret
.endproc

.endif

.if VERSION = 3

;; Tells of a ROM whose sum is wrong: shows its segment, or for one at $C8000 or below, a display's, beeps once long and
;; twice short.
;; In: DS = the ROM's segment
;; Keeps: AX, DX
;; Also: ROM_ERR (PCTR83)
.proc RomError
    push dx
    push ax
    mov dx, ds
    cmp dx, $C800
    jle BeepOnly
    mov al, dh
    call PrintByte
    mov al, dl
    call PrintByte
    mov si, RomMessage-ROM_BASE
    call PrintMessage
    ;; Also: ROM_ERR_END (PCTR83)
    Done:
    pop ax
    pop dx
    ret
    ;; Also: ROM_ERR_BEEP (PCTR83)
    BeepOnly:
    mov dx, $0102
    call ErrorBeeps
    jmps Done
.endproc
.endif

.if VERSION >= 4

;; What the startup shows after a fault, and waits for the key.
;; Also: F3D (XTTR83)
ResumeMessage:
    .byte "ERROR. (RESUME = ", $22, "F1", $22, " KEY)", CARRIAGE_RETURN, LINE_FEED
    .res $FE82E-*, $FF
.endif
