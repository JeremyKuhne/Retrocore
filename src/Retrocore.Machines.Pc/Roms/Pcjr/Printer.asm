; retrocore: style=strict

;; The printers' services, and pieces of the keyboard and factory tests that fill the space after them.

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer. A serial
;; printer on the modem's port, when there is no other, has its own service.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;; 0 to 2
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;; is not busy
;; Keeps: AL, BX, CX, DX, SI, DS
;; Also: PRINTER_IO (JRTR83)
.proc PrinterServices
    sti
    push ds
    push dx
    push si
    push cx
    push bx
    call SetDataSegment
    mov cx, [Equipment]
    test ch, %00100000                  ; a serial printer
    jz UseParallel
    mov bx, [PrinterPorts]
    cmp bx, $02F8
    jne UseParallel
    jmp PrintToSerial
    UseParallel:
    mov si, dx
    mov bl, [si+PrinterTimeouts]
    shl si, 1
    mov dx, [si+PrinterPorts]
    or dx, dx
    jz Return
    or ah, ah
    jz Print
    dec ah
    jz ResetPrinter
    dec ah
    jz ReadStatus
    Return:
    pop bx
    pop cx
    pop si
    pop dx
    pop ds
    iret
    Print:
    push ax
    out dx, al
    inc dx
    NextRound:
    sub cx, cx
    Wait:
    in al, dx
    mov ah, al
    test al, $80
    jnz Strobe
    loop Wait
    dec bl
    jnz NextRound
    or ah, 1
    and ah, $F9
    jmps HaveStatus
    Strobe:
    mov al, $0D
    inc dx
    out dx, al
    mov al, $0C
    out dx, al
    pop ax
    ReadStatus:
    push ax
    ReadPort:
    mov dx, [si+PrinterPorts]
    inc dx
    in al, dx
    mov ah, al
    and ah, $F8
    HaveStatus:
    pop dx
    mov al, dl
    xor ah, $48
    jmps Return
    ResetPrinter:
    push ax
    inc dx
    inc dx
    mov al, 8
    out dx, al
    mov ax, 1000
    Hold:
    dec ax
    jnz Hold
    mov al, $0C
    out dx, al
    jmps ReadPort
    .res $FF065-*
.endproc

;; The address of <DisplayServices> in the PC's BIOS.
.proc DisplayEntry
    jmp DisplayServices
.endproc

;; Interrupt $48 during the tests: keeps a key's scan code at the start of <KeyBuffer>. The stack may have run into the
;; memory below it: that is error $2000.
;; In: AL = the scan code
;; Also: KEY_SCAN_SAVE (JRTR83)
.proc SaveScanCode
    call SetDataSegment
    mov si, KeyBuffer
    mov [si], al
    mov ax, sp                          ; $E0 or more, when SP has gone below 0
    and ah, %11100000
    jz Done
    xor al, al
    out NmiMask, al
    mov bx, $2000
    mov si, KeyboardErrorLetter-ROM_BASE
    call ShowError
    ;; Also: KS_1 (JRTR83)
    Done:
    iret
.endproc

;; Sets an 8250 to 9,600 bits a second, with 8 bits, odd parity and two stop bits.
;; In: DX = its line control register's port
;; Out: DX = its first port
;; Also: S8250 (JRTR83)
.proc SetUpFactoryPort
    mov al, $80
    out dx, al
    jmps *+2
    sub dx, 3
    mov al, 12
    out dx, al                          ; 1.7898 MHz over 12 and 16, near 9,600
    jmps *+2
    inc dx
    mov al, 0
    out dx, al
    jmps *+2
    inc dx
    inc dx
    mov al, %00001111
    out dx, al
    jmps *+2
    sub dx, 3
    in al, dx
    ret
.endproc
