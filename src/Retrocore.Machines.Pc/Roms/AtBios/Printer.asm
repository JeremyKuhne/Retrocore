; retrocore: style=strict

;; The printers' services.

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 3
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DS
;; Also: PRINTER_IO_1 (PCAT86)
.proc PrinterServices
    sti
    push ds
.if VERSION >= 2
    push si
    push dx
.else
    push dx
    push si
.endif
    push cx
    push bx
    call SetDataSegment
    mov si, dx
.if VERSION = 3
    shr dx, 2                           ; no such printer
    jnz Return
.endif
    mov bl, [si+PrinterTimeouts]
    shl si, 1
    mov dx, [si+PrinterPorts]
    or dx, dx
.if VERSION >= 2
    jz Return
    or ah, ah
    jz Print
    dec ah
    jz Reset
    dec ah
    jz ReadStatus
    Return:
.else
    jz Return
    or ah, ah
    jz Print
    dec ah
    jz Reset
    dec ah
    jz ReadStatus
    Return:
.endif
    pop bx
    pop cx
.if VERSION >= 2
    pop dx
    pop si
.else
    pop si
    pop dx
.endif
    pop ds
    iret
.if VERSION >= 2
    Print:
.else
    Print:
.endif
    push ax
    out dx, al                          ; the data's port
    inc dx
    push bx
    in al, dx
    test al, $80                        ; not busy, so the wait ends at once
.if VERSION >= 2
    jnz StartWaiting
.else
    jnz StartWaiting
.endif
    mov ax, $90FE
    int $15                             ; another task may run until the printer is ready
.if VERSION >= 2
    ; Four rounds of 65,536 reads for each count in <PrinterTimeouts>.
    StartWaiting:
    sub bh, bh
    rcl bx, 2
    NextRound:
    sub cx, cx
    Wait:
.else
    ; Four rounds of 65,536 reads for each count in <PrinterTimeouts>.
    ;; Also: B2_A (PCAT84)
    StartWaiting:
    sub bh, bh
    rcl bx, 1
    rcl bx, 1
    NextRound:
    sub cx, cx
    Wait:
.endif
    in al, dx
    mov ah, al
    test al, $80                        ; not busy?
.if VERSION >= 2
    jnz Strobe
    loop Wait
    dec bx
    jnz NextRound
.else
    jnz Strobe
    loop Wait
    dec bx
    jnz NextRound
.endif
    pop bx
    or ah, 1
    and ah, $F9
.if VERSION >= 2
    jmps HaveStatus
    Strobe:
.else
    jmps HaveStatus
    Strobe:
.endif
    pop bx

    ; A pulse on the strobe takes the character.
    mov al, $0D
    inc dx
.if VERSION >= 2
    cli
    out dx, al
    jmps *+2
    jmps *+2
    mov al, $0C
    out dx, al
    sti
    pop ax
    ReadStatus:
    push ax                             ; AL is kept here
    ReadPort:
.else
    out dx, al
    mov al, $0C
    jmps *+2
    out dx, al
    pop ax
    ReadStatus:
    push ax                             ; AL is kept here
    ReadPort:
.endif
    mov dx, [si+PrinterPorts]
    inc dx
    in al, dx                           ; again, now that the lines are steady
.if VERSION >= 2
    in al, dx                           ; again, now that the lines are steady
.endif
    mov ah, al
    and ah, $F8
.if VERSION >= 2
    HaveStatus:
.else
    HaveStatus:
.endif
    pop dx
    mov al, dl
    xor ah, $48                         ; these two are 0 when they are so
.if VERSION >= 2
    jmps Return
    Reset:
.else
    jmps Return
    Reset:
.endif
    push ax
    inc dx
    inc dx
    mov al, 8                           ; selected, and the reset on
    out dx, al
    mov ax, 1000*4
.if VERSION >= 2
    Hold:
    dec ax
    jnz Hold
.else
    Hold:
    dec ax
    jnz Hold
.endif
    mov al, $0C                         ; the reset off, and no line feed of its own
    out dx, al
.if VERSION >= 2
    jmps ReadPort
.else
    jmps ReadPort
.endif
.endproc
