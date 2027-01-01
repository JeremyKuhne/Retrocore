; retrocore: style=strict

;; The printers' services.

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 2
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DS
;; Also: PRINTER_IO (PCTR83)
.proc PrinterServices
    sti
    push ds
    push dx
    push si
    push cx
    push bx
.if VERSION >= 3
    call SetDataSegment
    mov si, dx
    mov bl, [si+PrinterTimeouts]
.else
    mov si, BIOS_DATA
    mov ds, si
    mov si, dx
.endif
    shl si, 1
    mov dx, [si+PrinterPorts]
    or dx, dx
    jz Return
    or ah, ah
    jz Print
    dec ah
    jz Reset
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
.if VERSION = 2
    mov bl, 20
.endif
.if VERSION = 1
    mov bl, 10
.endif
.if VERSION <= 2
    xor cx, cx
.endif
    out dx, al                          ; the data's port
    inc dx
    NextRound:
.if VERSION >= 3
    sub cx, cx
    Wait:
.endif
    in al, dx
    mov ah, al
    test al, $80                        ; not busy?
    jnz Strobe
.if VERSION >= 3
    loop Wait
.else
    loop NextRound
.endif
    dec bl
    jnz NextRound
    or ah, 1
    and ah, $F9
    jmps HaveStatus

    ; A pulse on the strobe takes the character.
    Strobe:
    mov al, $0D
    inc dx
    out dx, al
    mov al, $0C
    out dx, al
    pop ax
    ReadStatus:
    push ax                             ; AL is kept here
    ReadPort:
    mov dx, [si+PrinterPorts]
    inc dx
    in al, dx
    mov ah, al
    and ah, $F8
    HaveStatus:
    pop dx
    mov al, dl
    xor ah, $48                         ; these two are 0 when they are so
    jmps Return
    Reset:
    push ax
.if VERSION >= 3
    inc dx
    inc dx
.else
    add dx, 2
.endif
    mov al, 8                           ; selected, and the reset on
    out dx, al
    mov ax, 1000
    Hold:
    dec ax
    jnz Hold
    mov al, $0C                         ; the reset off, and no line feed of its own
    out dx, al
    jmps ReadPort
.endproc

.if VERSION = 3

;; Where the test of the first 16K of memory returns to, before there is memory for a stack. IBM's listing calls it C2,
;; as the XT's calls its own, which is in `StartupXt.asm`.
ClearReturn:
    .word ClearMemory-ROM_BASE
.endif

.if VERSION >= 3
    .res $FF045-*, $FF
.endif
