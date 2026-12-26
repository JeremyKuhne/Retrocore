; retrocore: style=strict

;; The printer's services for a printer on the serial port.

;; The part of <PrinterServices> for a machine without a parallel printer: the last serial port is the printer. It
;; answers as a parallel printer would.
;; In: AH = 0 to print a character, 1 to set the printer up, 2 to read its status, AL = the character, CH = the high
;; byte of <Equipment>
;; Out: AH = the printer's status
;; Also: REPRINT (JRTR83), B1_A (JRTR83)
.proc PrintToSerial
    sub dx, dx
    test ch, %00000100                  ; two serial ports?
    je HaveSerialPort
    inc dx
    HaveSerialPort:
    or ah, ah
    jz Print
    dec ah
    jz SetUp
    dec ah
    jnz Return
    push ax
    mov ah, 3
    int $14
    call TranslateError
    pop ax
    or dh, dh
    jz Ready
    mov ah, dh
    and ah, $FE
    jmps Return
    Ready:
    mov ah, $90                         ; selected, and not busy
    Return:
    jmp PrinterServices::Return

    ; The serial port waits ten times longer than for another device, and a bit more.
    SetUp:
    mov si, dx
    mov al, [PrinterTimeouts]
    add al, $0A
    mov [si+SerialTimeouts], al
    push ax
    mov al, $87                         ; 1,200 bits a second, no parity, two stop bits and 8 bits
    sub ah, ah
    int $14
    call TranslateError
    pop ax
    mov ah, dh
    or ah, ah
    je Return
    mov ah, $A8                         ; no printer: $20 for out of paper, $80 and $08 for an error
    jmps Return
    Print:
    push ax
    mov ah, 1
    int $14
    call TranslateError
    pop ax
    or dh, dh
    jz Printed
    mov ah, dh
    jmps Return
    Printed:
    mov ah, $10
    jmps Return
.endproc

;; Makes a serial port's status into a printer's error.
;; In: AH = the line's status
;; Out: DH = 8 for an error of the line, 9 after a time out, else 0
;; Keeps: AX, BX, CX, DL
;; Also: FAKE (JRTR83)
.proc TranslateError
    xor dh, dh
    test ah, %00011110
    jz CheckTimeOut
    mov dh, %00001000
    ret
    CheckTimeOut:
    test ah, $80
    jz Done
    mov dh, 9
    Done:
    ret
.endproc
