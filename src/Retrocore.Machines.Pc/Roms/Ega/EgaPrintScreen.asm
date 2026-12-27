; retrocore: style=strict

;; Printing the screen.

;; Interrupt 5, once a program has asked for it with <ReadStateOrPrint>: prints the screen's characters on the first
;; printer. Unlike the PC's own, it prints all the rows when there are more than 25.
;; Out: PrintScreenState = 0 when it is done, $FF when the printer failed; when another one is still printing, nothing
;;     happens
;; Keeps: AX, BX, CX, DX, DS
;; Also: PRINT_SCREEN (EGATR84)
.proc PrintScreen
    sti
    push ds
    push ax
    push bx
    push cx
    push dx
    call SetDataSegment
    cmp byte [PrintScreenState], 1
    je Done
    mov byte [PrintScreenState], 1

    ; CL = the columns, CH = the rows.
    mov ah, $0F
    int $10
    mov cl, ah
    mov ch, [LastRow]
    inc ch
    call EndPrinterLine

    ; The cursor is kept.
    push cx
    mov ah, 3
    int $10
    pop cx
    push dx
    xor dx, dx
    NextCharacter:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    or al, al
    jne HaveCharacter
    mov al, $20                         ; a space for a character 0
    HaveCharacter:
    push dx
    xor dx, dx
    xor ah, ah
    int $17
    pop dx
    test ah, $29                        ; no paper, a fault, or no answer in time
    jne Failed
    inc dl
    cmp cl, dl
    jne NextCharacter
    xor dl, dl
    mov ah, dl
    push dx
    call EndPrinterLine
    pop dx
    inc dh
    cmp ch, dh
    jne NextCharacter

    ; The cursor as it was.
    pop dx
    mov ah, 2
    int $10
    mov byte [PrintScreenState], 0
    jmps Done
    Failed:
    pop dx
    mov ah, 2
    int $10
    mov byte [PrintScreenState], $FF
    Done:
    pop dx
    pop cx
    pop bx
    pop ax
    pop ds
    iret
.endproc

;; Ends a line on the first printer.
;; Out: AH = the printer's status, DX = 0
;; Also: CRLF (EGATR84)
.proc EndPrinterLine
    xor dx, dx
    xor ah, ah
    mov al, $0D
    int $17
    xor ah, ah
    mov al, $0A
    int $17
    ret
.endproc
