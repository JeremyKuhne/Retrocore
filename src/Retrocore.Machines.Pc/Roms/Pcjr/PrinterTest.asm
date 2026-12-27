; retrocore: style=strict

;; The tests of the parallel printers: A to D in the menu.

;; Interrupt $8D: tests a printer, or the adapter with a plug that leads its lines back into it.
;; In: AH = 0 or 1 to show the picture, 'A' or 'B' for the first and the second printer, 'C' or 'D' for their adapters,
;; or $FF as 'C'
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
.proc TestPrinter
    xor bx, bx
    xor di, di
    mov dx, [PrinterPorts]              ; the first printer
    or ah, ah
    je ShowPicture
    cmp ah, 1
    jne CheckTests
    mov bl, $5A
    jmps ShowPicture
    CheckTests:
    mov ch, 1
    cmp ah, 'A'
    je ToTestPrinting
    cmp ah, 'C'
    je TestAdapter
    cmp ah, $FF
    je TestAdapter
    mov dx, [PrinterPorts+2]            ; the second printer
    inc di
    mov ch, 2
    cmp ah, 'B'
    je ToTestPrinting
    cmp ah, 'D'
    je TestAdapter
    iret
    ToTestPrinting:
    jmp TestPrinting
    ShowPicture:
    push dx
    mov bp, PrinterPicture-ROM_BASE
    mov al, 11
    int $81
    int $82
    pop ax
    cmp ax, SERIAL_PORT
    mov al, 0
    je HaveNumber
    int $11
    mov cl, 14
    shr ax, cl
    HaveNumber:
    cmp al, 1
    pushf
    cmp bl, $5A
    je Service
    mov bp, OnePrinterText-ROM_BASE
    popf
    jl NoPrinter
    je ShowLetters
    mov bp, TwoPrintersText-ROM_BASE
    jmps ShowLetters
    NoPrinter:
    mov bp, NoPrinterText-ROM_BASE
    jmps ShowLetters
    Service:
    mov bp, OnePrinterServiceText-ROM_BASE
    popf
    jl NoPrinterService
    je ShowLetters
    mov bp, TwoPrintersServiceText-ROM_BASE
    jmps ShowLetters
    NoPrinterService:
    mov bp, NoPrinterServiceText-ROM_BASE
    ShowLetters:
    int $82
    iret

    ; The data register must hold each value, and the control register each of its bits.
    TestAdapter:
    call CheckPrinter
    mov bl, $5A
    call ReadPrinterControl
    push ax
    TestRegisters:
    xor ax, ax
    mov cx, 256
    NextValue:
    out dx, al
    in al, dx
    cmp al, ah
    jne DataError
    add ax, $0101
    loop NextValue
    out dx, al
    mov al, $EF
    call SetPrinterControl
    call ReadPrinterControl
    and al, $0F
    cmp al, $0F
    jne ControlError
    mov cx, 3
    mov ax, $0101
    NextLine:
    call SetPrinterControl
    push cx
    mov cx, $1000
    Wait:
    loop Wait
    pop cx
    call ReadPrinterControl
    and al, $17
    cmp al, ah
    jne ControlError
    rol ax, 1
    loop NextLine
    cmp al, 0
    mov ax, 0
    mov cl, 1
    jne NextLine
    cmp bl, $5A
    je TestPlug
    jmp Print
    DataError:
    mov bh, 'E'
    jmps RestoreControl
    ControlError:
    mov bh, 'F'
    jmps RestoreControl
    StatusError:
    mov bh, 'G'
    jmps RestoreControl
    InterruptError:
    mov bh, 'H'
    RestoreControl:
    pop ax
    call SetPrinterControl
    Finish:
    mov bl, 0
    xor dx, dx
    or bh, bh
    je Return
    mov dh, bh
    cmp dh, 'E'
    jle Return
    mov dh, 'E'
    Return:
    stc
    retf 2

    ; The plug leads the data's and the control's lines to the status lines.
    TestPlug:
    call ReadPrinterStatus
    cmp al, $30
    jne StatusError
    mov al, 1
    out dx, al
    call ReadPrinterStatus
    cmp al, $38
    jne StatusError
    mov al, 0
    out dx, al
    mov al, 1
    call SetPrinterControl
    call ReadPrinterStatus
    cmp al, $20
    jne StatusError
    mov al, 2
    call SetPrinterControl
    call ReadPrinterStatus
    cmp al, $10
    jne StatusError
    mov cx, 2
    mov ax, $4004
    NextPlugLine:
    call SetPrinterControl
    push ax
    call ReadPrinterStatus
    or ah, $30
    cmp al, ah
    pop ax
    jne StatusError
    rol ax, 1
    loop NextPlugLine
    mov al, $0C
    call SetPrinterControl
    mov al, 1
    out dx, al
    call ReadPrinterStatus
    cmp al, $F8
    jne StatusError

    ; The printer's interrupt must come when it is on, and only then.
    mov al, 0
    call SetPrinterControl
    call TryPrinterInterrupt
    cmp al, 0
    je CheckInterrupt
    jmps ToInterruptError
    CheckInterrupt:
    mov al, $10
    call SetPrinterControl
    call TryPrinterInterrupt
    cmp al, 1
    je ToRestoreControl
    ToInterruptError:
    jmp InterruptError
    ToRestoreControl:
    jmp RestoreControl

    ; The printer is reset, and must be ready after a while.
    TestPrinting:
    call CheckPrinter
    mov al, 0
    call SetPrinterControl
    mov cx, 256
    WaitReset:
    loop WaitReset
    mov al, $0C
    call SetPrinterControl
    push ax
    WaitReady1:
    loop WaitReady1
    WaitReady2:
    loop WaitReady2
    WaitReady3:
    loop WaitReady3
    call ReadPrinterStatus
    mov bh, 'B'
    cmp al, $D8
    jne NotReady
    jmp TestRegisters
    NotReady:
    cmp al, $60
    je ToRestoreControlToo
    inc bh
    ToRestoreControlToo:
    jmp RestoreControl
    Print:
    pop ax
    call SetPrinterControl
    push cs
    pop ds

    ; A table of bytes tells what is printed: a number of codes, the codes, a number of rows, and the first character
    ; of each row of 16. $FF ends it. Then come codes, up to $FE.
    mov si, PrinterTestCodes-ROM_BASE
    xor ax, ax
    xor cx, cx
    NextGroup:
    lodsb
    cmp al, $FF
    je NextPart
    mov cl, al
    NextCode:
    lodsb
    call PrintOne
    loop NextCode
    lodsb
    mov cl, al
    NextRow:
    lodsb
    call PrintRow
    loop NextRow
    jmps NextGroup
    NextPart:
    lodsb
    cmp al, $FF
    je PrintSpread
    cmp al, $FE
    je Printed
    call PrintOne
    jmps NextPart
    PrintSpread:
    call PrintGraphicsRow
    jmps NextPart
    Printed:
    mov bh, 0
    jmp Finish
.endproc

;; Reads a printer's status lines.
;; In: DX = the printer's port
;; Out: AL = the status, without the bits that aren't lines
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
.proc ReadPrinterStatus
    inc dx
    in al, dx
    dec dx
    and al, $F8
    ret
.endproc

;; Reads a printer's control register.
;; In: DX = the printer's port
;; Out: AL = the register
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
.proc ReadPrinterControl
    inc dx
    inc dx
    in al, dx
    dec dx
    dec dx
    ret
.endproc

;; Sets a printer's control register.
;; In: AL = the value, DX = the printer's port
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc SetPrinterControl
    inc dx
    inc dx
    out dx, al
    dec dx
    dec dx
    ret
.endproc

;; Finds whether the printer's interrupt comes.
;; In: DX = the printer's port
;; Out: AL = 1 if it does, or 0
;; Keeps: BX, DX, SI, DI, BP, DS, ES
.proc TryPrinterInterrupt
    in al, InterruptMask
    push ax
    and al, $7F
    out InterruptMask, al
    sti
    xor cx, cx
    Wait:
    loop Wait
    mov byte [LastInterrupt], 0         ; <UnexpectedInterrupt> puts the interrupt's bit here
    call ReadPrinterControl
    xor al, 4
    call SetPrinterControl
    xor al, 4
    call SetPrinterControl
    WaitForInterrupt:
    loop WaitForInterrupt
    pop ax
    out InterruptMask, al
    mov al, 0
    cmp byte [LastInterrupt], $80
    jne Return
    mov al, 1
    Return:
    ret
.endproc

;; Prints the 16 characters from one on, and ends the line.
;; In: AL = the first, DI = the printer's number
;; Keeps: CX, DX, SI, DI, BP, DS, ES
.proc PrintRow
    push cx
    mov cl, 16
    call PrintSome
    inc cx
    mov al, $0D
    call PrintSome
    inc cx
    mov al, $0A
    call PrintSome
    pop cx
    ret
.endproc

;; Prints a character.
;; In: AL = the character, DI = the printer's number
;; Keeps: CX, DX, SI, DI, BP, DS, ES
.proc PrintOne
    push cx
    mov cl, 1
    call PrintSome
    pop cx
    ret
.endproc

;; Prints characters, each of which has the code after the last one's. An error ends the test.
;; In: AL = the first, CL = how many, DI = the printer's number
;; Out: CX = 0, AL = the code after the last one's
.proc PrintSome
    xchg dx, di
    int $17
    xchg dx, di
    test ah, $28
    jne Error
    mov ah, 0
    inc ax
    loop PrintSome
    ret
    Error:
    add sp, 4
    mov bh, 'D'
    jmp TestPrinter::RestoreControl
.endproc

;; Finds whether the machine has a printer adapter. Without it the test ends with an error.
;; In: CH = 1 for the first, 2 for the second, DX = its port
.proc CheckPrinter
    cmp dx, SERIAL_PORT
    jne CountAdapters
    mov al, 0
    jmps HaveNumber
    CountAdapters:
    int $11
    mov cl, 14
    shr ax, cl
    HaveNumber:
    cmp al, ch
    jge Return
    mov bh, 'A'
    add sp, 2
    jmp TestPrinter::Finish
    Return:
    ret
.endproc

;; Prints a box for a printer's graphics, 20 columns wide and 8 dots high, and 9 blank columns. Its last 0 is past the
;; 29 columns that the commands ask for.
;; In: AL = $FF, DI = the printer's number
.proc PrintGraphicsRow
    mov cl, 2
    call PrintSame
    mov al, $81
    mov cl, 16
    call PrintSame
    mov al, $FF
    mov cl, 2
    call PrintSame
    mov al, 0
    mov cl, 10
    call PrintSame
    ret
.endproc

;; Prints a byte some times.
;; In: AL = the byte, CX = the times, DI = the printer's number
.proc PrintSame
    ; The two return addresses leave the stack meanwhile, as <PrintSome> takes off only its own and one word more after
    ; an error.
    pop bp
    pop es
    Next:
    call PrintOne
    dec ax
    loop Next
    push es
    push bp
    ret
.endproc

;; A printer in the menu, for <ShowText>.
PrinterPicture:
    .byte 48
    .byte 10, 10, 11, 3, 218, "-----", 191, 11, 248, 218, 193, 196, 196, 196
    .byte 196, 196, 193, 191, 11, 246, 198, 181, "       ", 198, 181, 11, 246, 192
    .byte 196, 196, 196, 196, 196, 196, 196, 217, 10
    .byte 255

;; What follows it without a printer.
NoPrinterText:
    .byte 2
    .byte 'A'
    .byte 116, 1, 253, 31, 129, 252

;; What follows it with one printer.
OnePrinterText:
    .byte 3
    .byte 135, 'A'
    .byte 116, 162, 253, 31, 129, 252

;; What follows it with two.
TwoPrintersText:
    .byte 7
    .byte 135, 'A', 7, ',', 135, 'B'
    .byte 115, 162, 162, 162, 253, 31, 128, 252

;; What follows it without a printer, for the service.
NoPrinterServiceText:
    .byte 7
    .byte 11, 250, "A,C", 12
    .byte 255
    .byte 0, 253, 31, 128, 252

;; What follows it with one printer, for the service.
OnePrinterServiceText:
    .byte 7
    .byte 135, 'A', 7, ',', 135, 'C'
    .byte 115, 162, 162, 162, 253, 31, 128, 252

;; What follows it with two, for the service.
TwoPrintersServiceText:
    .byte 15
    .byte 135, 'A', 7, ',', 135, 'B', 7, ',', 135, 'C', 7, ',', 135, 'D'
    .byte 113, 162, 162, 162, 162, 162, 162, 162, 253, 31, 126, 252

;; What <TestPrinter> prints. The codes are those of IBM's graphics printer.
PrinterTestCodes:
    .byte $06, $1B, $46, $1B, $48, $92, $94, $01, $20, $01, $0E, $01
    .byte $30, $02, $0F, $0E, $02, $40, $50, $03, $1B, $47, $92, $01
    .byte $60, $01, $0E, $01, $70, $02, $0F, $0E, $02, $20, $30, $03
    .byte $92, $1B, $45, $01, $40, $01, $0E, $01, $50, $02, $1B, $48
    .byte $01, $60, $01, $0E, $01, $70, $06, $9B, $46, $9B, $48, $12
    .byte $14, $02, $20, $A0, $FF, $E4, $1B, $53, $00, $E4, $E1, $E2
    .byte $E5, $1B, $54, $E4, $E1, $E2, $E5, $1B, $53, $01, $E4, $E1
    .byte $E2, $E5, $1B, $54, $1B, $2D, $01, $ED, $EA, $1B, $2D, $00
    .byte $0D, $0A, $1B, $4B, $1D, $00, $FF, $1B, $59, $1D, $00, $FF
    .byte $1B, $4C, $1D, $00, $FF, $1B, $5A, $1D, $00, $FF, $0D, $0A
    .byte $FE
