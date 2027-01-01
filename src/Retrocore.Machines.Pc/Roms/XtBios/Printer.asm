; retrocore: style=strict

;; The printers' services.

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gives AH the status $29.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 3
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: BX, CX, DX, SI, DS
;;
;; AL stays too where a printer is there.
;; Also: PRINTER_IO_1 (PCAT86)
.proc PrinterServices
    sti
    push dx
    push bx
    cmp dx, 3
    ja NoPrinter
    mov bh, al
    push ds
    call SetDataSegment
    push si
    mov si, dx
    mov bl, [si+PrinterTimeouts]
    shl si, 1
    mov dx, [si+PrinterPorts]
    pop si
    pop ds
    or dx, dx
    jz NoPrinter
    or ah, ah
    jz Print
    dec ah
    jz Reset
    dec ah
    jz ReadStatus
    NoPrinter:
    mov ah, $29
    Return:
    pop bx
    pop dx
    iret
    Print:
    out dx, al                          ; the data's port
    inc dx
    in al, dx
    in al, dx                           ; again, now that the lines are steady
    test al, $80                        ; not busy, so the wait ends at once
    jnz StartWaiting
    mov ax, $90FE
    int $15                             ; another task may run until the printer is ready

    ; 65,536 reads for each count in <PrinterTimeouts>.
    StartWaiting:
    push cx
    sub cx, cx
    Wait:
    in al, dx
    mov ah, al
    test al, $80                        ; not busy?
    jnz Strobe
    loop Wait
    dec bl
    jnz Wait
    pop cx
    or ah, 1
    and ah, $F9
    jmps HaveStatus
    Strobe:
    pop cx

    ; A pulse on the strobe takes the character.
    mov al, $0D
    inc dx
    cli
    out dx, al
    jmps *+2
    mov al, $0C
    out dx, al
    sti
    dec dx
    dec dx
    ReadStatus:
    inc dx
    in al, dx
    in al, dx                           ; again, now that the lines are steady
    and al, $F8
    mov ah, al
    HaveStatus:
    mov al, bh
    xor ah, $48                         ; these two are 0 when they are so
    jmps Return
    Reset:
    inc dx
    inc dx
    mov al, 8                           ; selected, and the reset on
    out dx, al
    mov ax, 1000
    Hold:
    dec ax
    jnz Hold
    mov al, $0C                         ; the reset off, and no line feed of its own
    out dx, al
    dec dx
    dec dx
    jmps ReadStatus
.endproc
