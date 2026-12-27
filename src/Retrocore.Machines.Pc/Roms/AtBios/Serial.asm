; retrocore: style=strict

;; The services for the serial adapters.

;; Interrupt $14: a serial adapter's services. An adapter that isn't there, or another function, gets no answer.
;; In: AH = 0 to set the adapter up, 1 to send, 2 to receive, 3 to read the status, AL = how to set it up, or the
;;     character to send: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX =
;;     the adapter, 0 to 3, or in the version of November 15, 1985 only 0 or 1
;; Out: AH = the line's status, with bit 7 set after a time out, or the modem's when it was the modem that wasn't ready,
;;     AL = the modem's status, or the character received
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO_1 (PCAT86)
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
.if VERSION = 3
    shr dx, 1
    jnz Return                          ; only the first two, as DX was shifted once
.endif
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
    ;; Also: A2 (PCAT86)
    Status:
    dec ah
    jnz Return
    jmp ReadStatus
    ;; Also: A3 (PCAT86)
    Return:
    pop bx
    pop cx
    pop di
    pop si
    pop dx
    pop ds
    iret

    ; Bit 7 of the line control makes the first two ports the divisor.
    ;; Also: A4 (PCAT86)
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
    mov dx, [si+SerialPorts]
    inc dx
    cs
    mov al, [di+1]
    out dx, al
    dec dx
    jmps *+2
    cs
    mov al, [di]
    out dx, al
    add dx, 3
    mov al, ah
    and al, $1F                         ; the word length, the stop bits and the parity
    out dx, al
    dec dx
    dec dx
    jmps *+2
    mov al, 0                           ; no interrupts
    out dx, al
    jmps ReadStatus

    ; The terminal is ready, and asks to send.
    ;; Also: A5 (PCAT86)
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
;; In: BH = the bits, DX = the port, DI = the adapter, 0 to 3
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCAT86)
.proc WaitForStatus
    mov bl, [di+SerialTimeouts]
    push bp
    push bx
    pop bp

    ; Four rounds of 65,536 reads for each count in <SerialTimeouts>.
    and bp, $00FF
    rcl bp, 1
    rcl bp, 1
    ;; Also: WFS0 (PCAT86)
    NextRound:
    sub cx, cx
    ;; Also: WFS1 (PCAT86)
    NextRead:
    in al, dx
    mov ah, al
    and al, bh
    cmp al, bh
    je Done
    loop NextRead
    dec bp
    jnz NextRound
    or bh, bh                           ; not zero
    ;; Also: WFS_END (PCAT86)
    Done:
    pop bp
    ret
.endproc
