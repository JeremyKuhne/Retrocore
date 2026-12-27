; retrocore: style=strict

;; The diskette drives' table, and the printers' services, interrupt $17.

;; How the diskette drives are used, which <DisketteTableVector> has at first. A step takes 8 ms and the head loads in 4
;; ms, the motor stops after 37 ticks, a sector has 512 bytes and a track 9 of them, the gap between two is 42 bytes, or
;; 80 in a format, which fills them with $F6, the head shakes for 25 times about 4 ms at 4.77 MHz, and the motor starts
;; in 4 times 65,536 loops.
DisketteTable:
    ; The two bytes of the controller's command 3, and the motor's ticks.
    .byte $CF, $02, 37

    ; The size of a sector, 128 bytes two times doubled, their number, the gap, the length that doesn't count with that
    ; size, the gap of a format, and what fills it.
    .byte 2, 9, 42, $FF, 80, $F6

    ; The head's and the motor's times.
    .byte 25, 4

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 2
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DI, BP, DS, ES
.proc PrinterServices
    call SaveRegisters
    mov di, 6
    nop
    call CheckFunction
    jb BadPrinterFunction

    ; CX: the printer's time out. DX: its first address.
    mov bx, dx
    xor cx, cx
    mov cl, [bx+PrinterTimeouts]
    shl bx, 1
    mov dx, [bx+PrinterPorts]
    or dx, dx
    je EndPrinterServices
    cs
    jmp word [di+PrinterFunctions-ROM_BASE]
.endproc

;; The three functions of <PrinterServices>.
PrinterFunctions:
    .word PrintCharacter-ROM_BASE, ResetPrinter-ROM_BASE, ReadPrinterStatus-ROM_BASE

;; Ends <PrinterServices> for a function that it doesn't have.
.proc BadPrinterFunction
    jmps EndPrinterServices
.endproc

;; Function 0 of <PrinterServices>.
;; In: AL = the character, DX = the printer's first address, CX = its time out
.proc PrintCharacter
    mov ah, al
    xor bx, bx
    inc dx
    WaitForPrinter:
    in al, dx
    test al, $80
    je Busy

    ; The character, and then a short strobe.
    mov al, ah
    dec dx
    out dx, al
    inc dx
    inc dx
    pushf
    cli
    mov al, $0D
    out dx, al
    mov al, $0C
    out dx, al
    popf
    mov cl, ah
    jmps AnswerWithoutTimeOut
    Busy:
    dec bx
    jne WaitForPrinter
    loop WaitForPrinter

    ; Bit 0 of the status: the time out.
    mov ch, 1
    mov cl, ah
    jmps AnswerWithStatus
.endproc

;; Function 1 of <PrinterServices>.
;; In: DX = the printer's first address
.proc ResetPrinter
    mov cl, al
    inc dx
    inc dx
    mov al, 8
    out dx, al
    push cx
    mov cx, 50
    Pause:
    loop Pause
    pop cx
    mov al, $0C
    out dx, al
    ; Falls into <AnswerWithoutTimeOut>.
.endproc

;; Ends <PrinterServices> without a time out.
;; In: DX = the printer's control register, CL = AL's value for the caller
.proc AnswerWithoutTimeOut
    dec dx
    xor ch, ch
    jmps AnswerWithStatus
.endproc

;; Function 2 of <PrinterServices>.
;; In: DX = the printer's first address
.proc ReadPrinterStatus
    mov cl, al
    inc dx
    ; Falls into <AnswerWithStatus>.
.endproc

;; Reads the printer's status and ends <PrinterServices>.
;; In: DX = the printer's status register, CH = 1 after a time out, CL = AL's value for the caller
.proc AnswerWithStatus
    in al, dx
    and al, $F8

    ; The acknowledgment and the error are 0 when they are true.
    xor al, $48
    mov ah, al
    or ah, ch
    mov al, cl
    ; Falls into <EndPrinterServices>.
.endproc

;; Ends <PrinterServices>.
.proc EndPrinterServices
    jmp RestoreRegisters
.if VERSION = 2
    .res $FF065-*, $FF
.else
    .res $FF065-*
.endif
.endproc
