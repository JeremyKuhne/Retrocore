; retrocore: style=strict

;; The serial ports' services, interrupt $14.

;; What an 8250 divides its clock by, 1.8432 MHz over 16, for 110, 150, 300, 600, 1200, 2400, 4800 and 9600 baud.
BaudDivisors:
    .word 1047, 768, 384, 192, 96, 48, 24, 12


;; Interrupt $14: a serial port's services. A port that isn't there gets 0 in AH, and another
;; function no answer.
;; In: AH = 0 to set the port up, 1 to send, 2 to receive, 3 to read the status, AL = the character to send, or how to
;;     set it up: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX = the port,
;;     0 or 1
;; Out: AH = the line's status, of which function 2 gives only the errors, or 0 after a character was sent; after a time
;;     out, bit 7 is set, with the line's errors for function 1, and with all errors for function 2, AL = the modem's
;;     status, or the character sent or received, or 0 when none came
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc SerialServices
    call SaveRegisters
    mov di, 8
    nop
    call CheckFunction
    jb BadSerialFunction

    ; CX: the port's time out. DX: its first address.
    mov bx, dx
    xor cx, cx
    mov cl, [bx+SerialTimeouts]
    shl bx, 1
    mov dx, [bx+SerialPorts]
    or dx, dx
    jne Found
    xor ah, ah
    jmp EndSerialServices
    Found:
    cs
    jmp word [di+SerialFunctions-ROM_BASE]
.endproc

;; The four functions of <SerialServices>.
SerialFunctions:
    .word SetUpSerial-ROM_BASE, SendSerial-ROM_BASE, ReceiveSerial-ROM_BASE, ReadSerialStatus-ROM_BASE

;; Ends <SerialServices> for a function that it doesn't have.
.proc BadSerialFunction
    jmp EndSerialServices
.endproc

;; Function 0 of <SerialServices>.
;; In: AL = how to set the port up, DX = its first address
.proc SetUpSerial
    mov ah, al

    ; Bit 7 of the line control makes the first two addresses the divisor.
    mov al, $80
    add dx, 3
    out dx, al
    dec dx
    dec dx

    ; Bits 5 to 7, times 2.
    mov bl, ah
    and bl, $E0
    mov cl, 4
    shr bl, cl
    xor bh, bh
    cs
    mov cx, [bx+BaudDivisors-ROM_BASE]
    mov al, ch
    out dx, al
    mov al, cl
    dec dx
    out dx, al
    mov al, ah
    and al, $1F

    ; Then the line control as wanted, and no interrupts.
    add dx, 3
    out dx, al
    sub dx, 3
    inc dx
    xor al, al
    out dx, al
    dec dx
    jmp ReadSerialStatus
.endproc

;; Function 1 of <SerialServices>.
;; In: AL = the character, DX = the port's first address, CX = its time out
.proc SendSerial
    mov ah, al

    ; The terminal is ready and asks to send.
    mov al, 3
    add dx, 4
    out dx, al
    inc dx
    inc dx
    xor bx, bx

    ; Until the modem is ready or lets it send, bits 5 and 4.
    WaitForModem:
    in al, dx
    test al, $30
    je NotReady
    xor bx, bx
    dec dx

    ; Until the last character is gone.
    WaitForRoom:
    in al, dx
    test al, $20
    jne Send
    dec bx
    jne WaitForRoom
    loop WaitForRoom
    jmps TimeOut
    Send:
    sub dx, 5
    mov al, ah
    out dx, al
    xchg ah, al
    xor ah, ah
    jmps EndSerialServices
    NotReady:
    dec bx
    jne WaitForModem
    loop WaitForModem
    dec dx
    TimeOut:
    in al, dx

    ; The line's errors and the time out.
    or al, $80
    xchg ah, al
    and ah, $9E
    jmps EndSerialServices
.endproc

;; Function 2 of <SerialServices>.
;; In: DX = the port's first address, CX = its time out
.proc ReceiveSerial
    ; The terminal is ready.
    mov al, 1
    add dx, 4
    out dx, al
    sub dx, 4
    xor bx, bx
    WaitForModem:
    add dx, 6
    in al, dx
    sub dx, 6
    test al, $20
    jne ModemReady
    dec bx
    jne WaitForModem
    loop WaitForModem
    jmps TimeOut
    ModemReady:
    xor bx, bx
    WaitForCharacter:
    add dx, 5
    in al, dx
    sub dx, 5
    test al, 1
    je NoCharacter
    mov ah, al

    ; Only the line's errors.
    and ah, $1E
    in al, dx
    jmps EndSerialServices
    NoCharacter:
    dec bx
    jne WaitForCharacter
    loop WaitForCharacter
    TimeOut:
    xor ah, ah
    add dx, 5
    in al, dx

    ; All of the line's errors and the time out.
    or al, $80
    xchg ah, al
    or ah, $9E
    jmps EndSerialServices
.endproc

;; Function 3 of <SerialServices>.
;; In: DX = the port's first address
.proc ReadSerialStatus
    add dx, 5
    in al, dx
    mov ah, al
    inc dx
    in al, dx
    ; Falls into <EndSerialServices>.
.endproc

;; Ends <SerialServices>.
.proc EndSerialServices
    jmp RestoreRegisters
.if VERSION = 2
    .res $FE82E-*, $FF
.else
    .res $FE82E-*
.endif
.endproc
