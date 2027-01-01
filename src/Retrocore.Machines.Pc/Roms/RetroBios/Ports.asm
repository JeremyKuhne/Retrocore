; retrocore: style=strict
;; The printer's and the serial port's services, INT 17h and 14h, and the printing of the screen, INT 5.

;; Uses a printer: INT 17h.
;; In: AH = 0 to print AL, 1 to start the printer, 2 for its state
;;     DX = the printer, 0 to 2
;; Out: AH = its state, and unchanged when there is none
.proc PrinterService
    EnterService
    sti
    cmp dx,2
    ja Done
    mov si,dx
    mov bl,[si+PrinterLimits]
    shl si,1
    mov dx,[si+PrinterPorts]
    or dx,dx
    jz Done
    or ah,ah
    jz Print
    dec ah
    jz Initialize
    dec ah
    jnz Done

    Status:
    inc dx
    in al,dx
    and al,$F8
    Return:

    ; The printer's lines for an acknowledge and an error are low when they are on.
    xor al,$48
    mov [bp+Caller::AH_BYTE],al
    Done:
    LeaveService

    Print:
    out dx,al
    inc dx
    in al,dx
    test al,$80
    jnz Ready

    ; It is busy: wait, about a second for each that the limit counts.
    mov ax,$90FE
    int $15
    sub cx,cx
    Wait:
    call WaitRefresh
    in al,dx
    test al,$80
    jnz Ready
    loop Wait
    dec bl
    jnz Wait
    and al,$F8
    or al,$01
    jmps Return

    ; Pulse the strobe.
    Ready:
    inc dx
    mov al,$0D
    cli
    out dx,al
    jmps Strobe
    Strobe:
    mov al,$0C
    out dx,al
    sti
    dec dx
    dec dx
    jmps Status

    Initialize:
    add dx,2
    mov al,$08
    out dx,al
    mov cx,4
    Hold:
    call WaitRefresh
    loop Hold
    mov al,$0C
    out dx,al
    dec dx
    dec dx
    jmps Status
.endproc

; The serial port's registers, after its address.

;; The line's settings.
SERIAL_LINE_CONTROL = 3
;; The modem's lines that the port drives.
SERIAL_MODEM_CONTROL = 4
;; The line's state.
SERIAL_LINE_STATUS = 5
;; The modem's state.
SERIAL_MODEM_STATUS = 6

;; Uses a serial port: INT 14h.
;; In: AH = 0 to set it as AL says, 1 to send AL, 2 to receive, 3 for its state
;;     DX = the port, 0 to 3
;; Out: AH = the line's state
;;      AL = the modem's state, or the character received
.proc SerialService
    EnterService
    sti
    cmp dx,3
    ja Done
    mov si,dx
    mov bl,[si+SerialLimits]
    shl si,1
    mov dx,[si+SerialPorts]
    or dx,dx
    jz Done
    mov si,dx
    or ah,ah
    jz Set
    dec ah
    jz Send
    dec ah
    jz Receive
    dec ah
    jnz Done

    State:
    lea dx,[si+SERIAL_LINE_STATUS]
    in al,dx
    mov [bp+Caller::AH_BYTE],al
    inc dx
    in al,dx
    mov [bp+Caller::AL_BYTE],al
    Done:
    LeaveService

    ; The speed is in bits 5 to 7, and the rest is the line's settings.
    Set:
    mov bl,al
    shr bl,5
    sub bh,bh
    shl bx,1
    cs
    mov cx,[bx + Divisors - ROM_BASE]
    mov ah,al
    lea dx,[si+SERIAL_LINE_CONTROL]
    mov al,$80
    out dx,al
    mov dx,si
    mov al,cl
    out dx,al
    inc dx
    mov al,ch
    out dx,al
    lea dx,[si+SERIAL_LINE_CONTROL]
    mov al,ah
    and al,$1F
    out dx,al
    lea dx,[si+1]
    sub al,al
    out dx,al
    jmps State

    ; Sending waits for the modem, and for the last character to go.
    Send:
    mov bh,$03
    mov cx,$3020
    call Ready
    jc Limit
    mov dx,si
    mov al,[bp+Caller::AL_BYTE]
    out dx,al
    jmps Answer
    Receive:
    mov bh,$01
    mov cx,$2001
    call Ready
    jc Limit
    mov dx,si
    in al,dx
    mov [bp+Caller::AL_BYTE],al
    and ah,$1E
    Answer:
    mov [bp+Caller::AH_BYTE],ah
    jmps Done
    Limit:
    or ah,$80
    jmps Answer

    ;; The timer's divisors for 110, 150, 300, 600, 1200, 2400, 4800 and 9600 bits a second.
    Divisors:
    .word 1047, 768, 384, 192, 96, 48, 24, 12

    ; Turns on the modem lines in BH, and waits until the modem has those in CH and the line those in CL. BL is the
    ; limit, about a second each. AH is the line's state, and carry says that the time was over.
    Ready:
    lea dx,[si+SERIAL_MODEM_CONTROL]
    mov al,bh
    out dx,al
    sub di,di
    Wait:
    lea dx,[si+SERIAL_LINE_STATUS]
    in al,dx
    mov ah,al
    inc dx
    in al,dx
    and al,ch
    cmp al,ch
    jne NotYet
    mov al,ah
    and al,cl
    cmp al,cl
    je IsReady
    NotYet:
    push ax
    call WaitRefresh
    pop ax
    dec di
    jnz Wait
    dec bl
    jnz Wait
    stc
    ret
    IsReady:
    clc
    ret
.endproc

;; Prints the screen's characters on the first printer: INT 5.
.proc PrintScreen
    EnterService
    sti
    cmp byte [PrintScreenState],1
    je Leave
    mov byte [PrintScreenState],1
    mov ah,$0F
    int $10
    mov cl,ah
    push cx
    push bx
    mov ah,3
    int $10
    pop bx
    pop cx
    push dx
    push bx
    call NewPrinterLine
    jnz Failed
    sub dx,dx
    Next:
    mov ah,2
    int $10
    mov ah,8
    int $10
    or al,al
    jnz Print
    mov al,' '
    Print:
    push dx
    sub dx,dx
    sub ah,ah
    int $17
    pop dx
    test ah,$29
    jnz Failed
    inc dl
    cmp dl,cl
    jb Next
    call NewPrinterLine
    jnz Failed
    sub dl,dl
    inc dh
    cmp dh,25
    jb Next
    mov ch,0
    jmps Restore
    Failed:
    mov ch,$FF
    Restore:
    pop bx
    pop dx
    mov ah,2
    int $10
    mov [PrintScreenState],ch
    Leave:
    LeaveService
.endproc

;; Sends the first printer a carriage return and a line feed.
;; Out: zero = clear on an error
;; Keeps: BX, CX, DX
.proc NewPrinterLine
    push dx
    sub dx,dx
    mov ax,13
    int $17
    test ah,$29
    jnz Done
    mov ax,10
    int $17
    test ah,$29
    Done:
    pop dx
    ret
.endproc
