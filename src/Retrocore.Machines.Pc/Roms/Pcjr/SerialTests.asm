; retrocore: style=strict

;; The tests of the serial printer and of the serial port: H and I in the menu.

;; A printer in the menu, for <ShowText>.
SerialPrinterPicture:
    .byte 40
    .byte 10, 10, 11, 3, 218, "---", 191, 11, 250, 218, 193, 196, 196, 196
    .byte 193, 191, 11, 248, 198, 181, "     ", 198, 181, 11, 248, 192, 196, 196
    .byte 196, 196, 196, 217, 10
    .byte 255

;; Its test's letter.
SerialPrinterLetter:
    .byte 5
    .byte 11, 252, 'H', 12
    .byte 255
    .byte 0, 253, 31, 128, 252

;; Interrupt $8E: tests a printer at the serial port by rows of characters, each of which begins with another one.
;; In: AH = 0 or 1 to show the picture, or 'H' for the test
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
.proc TestSerialPrinter
    call SetTestSegment
    call SetBiosData
    cmp ah, 0
    je ShowPicture
    cmp ah, 1
    je ShowPicture
    cmp ah, 'H'
    je Test
    jmps Return
    ShowPicture:
    test word [Equipment], $2000
    je Return
    mov al, 7
    int $81
    mov bp, SerialPrinterPicture-ROM_BASE
    int $82
    mov bp, SerialPrinterLetter-ROM_BASE
    or dh, $80
    mov bl, $87
    int $82
    Return:
    clc
    retf 2
    Test:
    test word [Equipment], $2000
    jne HaveCable
    mov bx, 1
    jmp HaveError
    HaveCable:
    xor di, di
    NextPort:
    mov ax, [di+SerialPorts]
    cmp ax, SERIAL_PORT
    je FoundPort
    inc di
    inc di
    cmp di, 4
    jne NextPort
    mov bx, 3
    jmp HaveError
    FoundPort:
    mov dx, SERIAL_PORT+4
    in al, dx
    jmps Settle1
    Settle1:
    push ax
    and al, $EF
    out dx, al
    jmps Settle2
    Settle2:
    mov dx, SERIAL_PORT+6
    in al, dx
    jmps Settle3
    Settle3:
    mov bl, al
    pop ax
    mov dx, SERIAL_PORT+4
    out dx, al
    and bl, $10
    jne LoopOff
    mov bx, 4
    jmp HaveError
    LoopOff:
    xor di, di
    cmp word [di+SerialPorts], SERIAL_PORT
    je HavePort
    inc di
    HavePort:
    mov byte [di+SerialTimeouts], 32
    mov dx, di
    xor ah, ah
    mov al, $87
    int $14
    shl ah, 1
    jae PrinterReady
    jmps PrintError
    nop
    PrinterReady:
    es
    mov word [PrintedLines], 0
    mov ax, 3
    NextPattern:
    mov si, ax
    xor di, di
    xor bh, bh
    mov bl, $21
    mov al, 12
    call SendToPrinter
    jb PrintError
    es
    mov byte [PrintedCharacter], 42
    call DrawPrinterBar
    call PrintLineEnd
    jb PrintError
    NextHalf:
    mov cx, 9
    NextLine:
    call StopAsked
    jae PrintLine
    call PrintLineEnd
    jmps Finish
    PrintLine:
    push cx
    es
    inc word [PrintedLines]
    call ShowLineNumber
    cmp bh, 0
    je ForwardStep
    dec bl
    jmps HaveCharacter
    ForwardStep:
    inc bx
    HaveCharacter:
    mov al, bl
    mov cx, 80
    NextCharacter:
    push ax
    call SendToPrinter
    pop ax
    jb PrintErrorInLine
    inc ax
    loop NextCharacter
    pop cx
    loop NextLine
    inc di
    cmp di, si
    je PatternDone
    not bh
    jmps NextHalf
    PatternDone:
    cmp si, 2
    je Done
    mov ax, 2
    jmps NextPattern
    Done:
    call PrintLineEnd
    es
    mov byte [PrintedCharacter], 32
    call DrawPrinterBar
    jmps NoError
    nop
    PrintErrorInLine:
    pop cx
    PrintError:
    mov bx, 2
    HaveError:
    mov dh, bl
    add dh, 'A'-1
    mov dl, 32
    jmps Finish
    NoError:
    xor dx, dx
    xor bx, bx
    Finish:
    stc
    retf 2
.endproc

;; Sends a character to the printer.
;; In: AL = the character, DX = the number of the serial port
;; Out: carry = set after an error
.proc SendToPrinter
    mov ah, 1
    int $14
    shl ah, 1
    ret
.endproc

;; Shows how many lines are printed.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc ShowLineNumber
    push ax
    push bx
    push cx
    push dx
    push di
    mov dx, $0B11
    call PutCursor
    es
    mov ax, [PrintedLines]
    mov bx, 10
    mov cx, 3
    NextDigit:
    xor dx, dx
    div bx
    or dl, $30
    push dx
    loop NextDigit
    xor di, di
    NextWrite:
    pop ax
    mov ah, 14
    xor bh, bh
    mov cx, 1
    int $10
    inc di
    cmp di, 3
    jne NextWrite
    mov cx, 10
    call Delay
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret
.endproc

;; Ends a line on the printer.
;; In: DX = the number of the serial port
;; Out: carry = set after an error
.proc PrintLineEnd
    mov al, 13
    call SendToPrinter
    jb Return
    mov al, 10
    call SendToPrinter
    Return:
    ret
.endproc

;; Points ES at the tests' variables.
;; Out: ES = <TEST_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, SS, SP, flags
.proc SetTestSegment
    push ax
    mov ax, TEST_DATA
    mov es, ax
    pop ax
    ret
.endproc

;; Moves the cursor on page 0.
;; In: DH = the row, DL = the column
.proc PutCursor
    mov ah, 2
    xor bh, bh
    int $10
    ret
.endproc

;; Writes 13 of <PrintedCharacter> in the middle of the screen, where <ShowLineNumber> then puts its digits.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc DrawPrinterBar
    push ax
    push bx
    push cx
    push dx
    mov dx, $0B0C
    call PutCursor
    mov cx, 13
    Next:
    push cx
    mov ah, 14
    xor bh, bh
    es
    mov al, [PrintedCharacter]
    int $10
    mov cx, 15
    call Delay
    pop cx
    loop Next
    pop dx
    pop cx
    pop bx
    pop ax
    ret
.endproc

;; A serial port in the menu, for <ShowText>.
SerialPortPicture:
    .byte 11
    .byte 10, 10, 10, 10, "RS232", 12
    .byte 255
    .byte 0, 253, 43, 118, 252

;; Its test's letter.
SerialPortLetter:
    .byte 3
    .byte 135, 'I'
    .byte 162, 125, 253, 31, 252

;; The heading of the serial port's test, with the speeds.
SerialSpeedsText:
    .byte 32
    .byte "R S 2 3 2", 10, 10, 11, 249, "300", 10, 11, 252, "2400", 10, 11, 252, "4800"
    .byte 12
    .byte 255
    .byte 0, 122, 253, 33, 252

;; The mark at the speed that is being tested.
SerialMarkText:
    .byte 6
    .byte ' ', 10, 11, 255, '*'
    .byte 255

;; Where that is for each speed: the column, and the row with the bit that lets <ShowText> take its color from BL.
SerialMarkPlaces:
    .word $8915, $8B15, $8D15

;; The 8250's divisors for 300, 2400 and 4800 bits a second.
SerialSpeeds:
    .word $0175, 47, 23

;; Interrupt $8F: tests the serial port, with a plug that leads its lines back into it.
;; In: AH = 1 to show the picture, 'I' or $FF for the test
;; Out: DX = the error in the high byte, and 0 for none, BX = its code, carry = set, for a test
.proc TestSerialWithPlug
    call SetBiosData
    cmp ah, 1
    jne CheckLetter
    mov al, 5
    int $81
    mov bp, SerialPortPicture-ROM_BASE
    int $82
    mov bp, SerialPortLetter-ROM_BASE
    int $82
    jmps Return
    CheckLetter:
    cmp ah, 'I'
    je Test
    cmp ah, $FF
    je Test
    Return:
    clc
    retf 2
    Test:
    mov bp, SerialSpeedsText-ROM_BASE
    mov dx, $080F
    int $82
    mov dx, SERIAL_PORT+3
    call TestSerialSpeeds
    jae HaveSpeed
    mov bl, 6
    jmps Error
    HaveSpeed:
    xor si, si
    mov al, 3
    mov bp, SerialMarkText-ROM_BASE
    NextSpeed:
    mov di, SerialMarkPlaces-ROM_BASE
    add di, si
    cs
    mov dx, [di]
    mov bl, $87
    int $82
    mov di, SerialSpeeds-ROM_BASE
    add di, si
    cs
    mov cx, [di]
    push si
    push ax
    mov dx, SERIAL_PORT+3
    call SetDivisor
    call TestSerialFormats
    pop ax
    pop si
    jb Error
    cmp dh, 63
    je Finish
    inc si
    inc si
    dec al
    jne NextSpeed
    mov dh, 0
    jmps Finish
    Error:
    mov dh, 1
    mov bh, 0
    Finish:
    stc
    retf 2
.endproc

;; The 8250's formats that <TestSerialFormats> goes through, without the length: the stop bits, the parity, and a parity
;; that doesn't change.
SerialFormats:
    .byte $00, $18, $08, $38, $28, $04, $1C, $0C, $3C, $2C

;; Tests a serial port with all of the formats, for each of the four lengths of a character.
;; In: DX = the port's format register
;; Out: carry = set after an error, with its number in BL
.proc TestSerialFormats
    mov cl, 0
    NextLength:
    xor si, si
    NextFormat:
    mov di, SerialFormats-ROM_BASE
    add di, si
    cs
    mov al, [di]
    add al, cl
    out dx, al
    push dx
    push cx
    push si
    dec dx
    dec dx
    inc al
    int $84                             ; <TestSerialFormat>
    pop si
    pop cx
    pop dx
    jb Return
    call StopAsked
    jb Good
    inc si
    cmp si, 10
    jne NextFormat
    inc cl
    cmp cl, 4
    jne NextLength
    Good:
    clc
    Return:
    ret
.endproc

;; The 8250's divisors for 600, 1200, 2400 and 4800 bits a second, about, from its clock of 1.7897725 MHz.
SpeedDivisors:
    .word 186, 93, 47, 23

;; The formats for <TestSerialSpeeds>, in every second byte from the second on.
SpeedFormats:
    .byte $00, $1B, $00, $1E, $00, $0A, $00, $07

;; The longest time that a character may take at each speed, by the timer's count.
SlowestTimes:
    .word $B374, $59BA, $28D0, $1680

;; The shortest.
FastestTimes:
    .word $9B5A, $4DA8, $22F2, $136A

;; Measures how long a character takes at four speeds.
;; In: DX = the port's format register
;; Out: carry = set after an error
.proc TestSerialSpeeds
    mov al, 0                           ; no interrupts from the keyboard
    out NmiMask, al
    mov di, SpeedDivisors-ROM_BASE
    mov cx, 4
    Next:
    push cx
    cs
    mov cx, [di]
    call SetDivisor
    pop cx
    cs
    mov al, [di+9]
    out dx, al
    cs
    mov ax, [di+16]
    cs
    mov bx, [di+24]
    call MeasureCharacter
    jb Return
    inc di
    inc di
    loop Next
    clc
    Return:
    mov al, $80
    out NmiMask, al
    ret
.endproc

;; Sends a character, and measures how long it takes.
;; In: AX = the longest time, BX = the shortest, DX = the port's format register
;; Out: carry = set when it takes longer or shorter, or never ends
;; Keeps: CX, DX, SI, DI, BP, DS, ES
.proc MeasureCharacter
    push cx
    push dx
    cli
    push bx
    push ax
    mov al, 85
    sub dx, 3
    out dx, al
    jmps Settle
    Settle:
    mov cx, 0
    add dx, 5
    WaitForShifter:
    in al, dx
    test al, $40
    je WaitForHolder
    loop WaitForShifter
    jmps Never
    WaitForHolder:
    in al, dx
    test al, $20
    jne Started
    loop WaitForHolder
    jmps Never
    Started:
    call ReadTimerNow
    mov bx, ax
    mov cx, 0
    WaitForEnd:
    in al, dx
    test al, $40
    jne Ended
    loop WaitForEnd
    Never:
    sti
    pop ax
    jmps TooSlow
    Ended:
    call ReadTimerNow
    sti
    sub bx, ax
    pop ax
    cmp bx, ax
    jg TooSlow
    pop ax
    cmp ax, bx
    jg Error
    clc
    jmps Return
    TooSlow:
    pop bx
    Error:
    stc
    Return:
    pop dx
    pop cx
    ret
.endproc

;; Reads the timer's count.
;; Out: AX = the count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc ReadTimerNow
    mov al, 0
    out TimerControl, al
    nop
    jmps Settle1
    Settle1:
    in al, Timer0
    jmps Settle2
    Settle2:
    mov ah, al
    in al, Timer0
    xchg ah, al
    ret
.endproc

;; Waits until a serial port has something to tell in its interrupt register, or gives up.
;; In: DX = the interrupt register's port
;; Out: AL = what the register has
;; Keeps: AH, BX, DX, SI, DI, BP, DS, ES
.proc WaitForSerial
    sub cx, cx
    Next:
    in al, dx
    test al, 1
    je Return
    loop Next
    Return:
    ret
.endproc

;; Sets a serial port's speed.
;; In: CX = the 8250's divisor, DX = the port's format register
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
.proc SetDivisor
    push dx
    in al, dx
    jmps Settle1
    Settle1:
    or al, $80
    out dx, al
    jmps Settle2
    Settle2:
    sub dx, 3
    mov al, cl
    out dx, al
    jmps Settle3
    Settle3:
    inc dx
    mov al, ch
    out dx, al
    jmps Settle4
    Settle4:
    inc dx
    inc dx
    in al, dx
    jmps Settle5
    Settle5:
    and al, $7F
    out dx, al
    jmps Settle6
    Settle6:
    sub dx, 3
    in al, dx
    pop dx
    ret
.endproc

;; Has a serial port make all of its interrupts, and reads what is in its registers, so that none is left from before.
;; In: DX = the port's interrupt mask
;; Out: DX = the port
.proc EnableSerial
    mov al, $0F
    out dx, al
    jmps Settle
    Settle:
    add dx, 4
    ; Falls into <EmptySerial>.
.endproc

;; Reads what is in a serial port's registers.
;; In: DX = the port's line status
;; Out: DX = the port, CX = 0
.proc EmptySerial
    in al, dx
    jmps Settle1
    Settle1:
    sub dx, 5
    in al, dx
    jmps Settle2
    Settle2:
    inc dx
    inc dx
    in al, dx
    jmps Settle3
    Settle3:
    add dx, 4
    in al, dx
    jmps Settle4
    Settle4:
    sub dx, 6
    in al, dx
    sub cx, cx
    Wait:
    loop Wait
    ret
.endproc

;; Finds whether Fn and Break have been pressed.
;; Out: carry = set if they have, with the error for it: DX = $3F20, a question mark, and BX = $FFFF
;; Keeps: AX, CX, SI, DI, BP, DS, ES
.proc StopAsked
    push ds
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    mov al, [BreakPressed]
    shl al, 1
    jae Return
    mov dx, $3F20
    mov bx, $FFFF
    Return:
    pop ax
    pop ds
    ret
.endproc

;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES, SS, SP, flags
.proc SetBiosData
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    ret
.endproc

;; The largest characters of 5, 6, 7 and 8 bits.
LengthMasks:
    .byte $1F, $3F, $7F, $FF

;; Interrupt $84: tests a serial port with the format that it has. All of the characters go through its loop back, or
;; through a plug.
;; In: DX = the port's interrupt mask, AL = 0 when the program has turned the port's own loop back on, else another
;; value for a plug
;; Out: carry = set after an error, with how far it came in BL
.proc TestSerialFormat
    sti
    push ds
    call SetTestData
    mov [SerialTestMode], al
    call EnableSerial
    add dx, 3
    in al, dx
    and al, 3
    mov si, LengthMasks-ROM_BASE
    mov ah, 0
    add si, ax
    cs
    mov bh, [si]
    inc dx
    inc dx
    in al, dx
    jmps Settle
    Settle:
    and al, $FE
    out dx, al
    jmps NextCharacter
    NextCharacter:
    mov bl, 1
    xor cx, cx
    WaitToSend:
    in al, dx
    test al, $20
    jne Send
    loop WaitToSend
    jmps Error
    nop
    Send:
    inc bl
    sub dx, 5
    mov al, bh
    out dx, al
    inc dx
    inc dx
    mov cx, 3
    NextWait:
    push cx
    call WaitForSerial
    pop cx
    cmp al, 4
    je Arrived
    cmp al, 6
    je LineError
    cmp al, 0
    jne WaitMore
    LineError:
    mov ah, [SerialTestMode]
    or ah, ah
    jne Error
    add dx, 3
    in al, dx
    jmps Settle2
    Settle2:
    inc dx
    in al, dx
    push cx
    xor cx, cx
    Wait:
    loop Wait
    pop cx
    sub dx, 4
    WaitMore:
    loop NextWait
    jmps Error
    Arrived:
    inc bl
    dec dx
    dec dx
    mov cx, $1000
    Compare:
    in al, dx
    cmp bh, al
    je CharacterGood
    loop Compare
    jmps Error
    CharacterGood:
    add dx, 5
    dec bh
    jne NextCharacter
    mov ah, [SerialTestMode]
    or ah, ah
    jne HaveMode
    mov bh, 16
    HaveMode:
    dec dx
    inc bl
    push bx
    call TestModemLines
    pop bx
    jb Return
    dec dx
    inc bl
    xor cx, cx
    WaitForEnd:
    in al, dx
    test al, $40
    jne Good
    loop WaitForEnd
    Error:
    stc
    jmps Return
    Good:
    clc
    Return:
    pop ds
    retf 2
.endproc

;; Tests the lines of a serial port: each that it sets must come back in another, and the change must show for once.
;; In: BH = 0 for the plug, or $10 for the port's loop back, DX = the port's lines out
;; Out: DX = the port's lines in, 2 more, carry = set after an error
.proc TestModemLines
    mov al, bh
    call SetLinesAsIs
    mov al, 1
    call SetLines
    xor al, $22
    jne CheckChange
    call ReadLines
    xor al, $20
    jne CheckChange
    mov al, 0
    call SetLines
    xor al, 2
    jne Error
    call ReadLines
    xor al, 0
    CheckChange:
    jne Error
    mov al, 2
    call SetLines
    mov bl, $11
    or bh, bh
    jne HaveRequest
    or bl, $88
    HaveRequest:
    xor al, bl
    jne Error
    call ReadLines
    mov bl, $10
    or bh, bh
    jne HaveRequestAgain
    or bl, $80
    HaveRequestAgain:
    xor al, bl
    jne Error
    mov al, 0
    call SetLines
    mov bl, 1
    or bh, bh
    jne HaveChange
    or bl, 8
    HaveChange:
    xor al, bl
    jne Error
    call ReadLines
    xor al, 0
    jne Error
    or bh, bh
    je Good
    mov al, 4
    call SetLines
    xor al, $40
    jne Error
    mov al, 0
    call SetLines
    xor al, 4
    jne Error
    in al, dx
    xor al, 0
    jne Error
    mov al, 8
    call SetLines
    xor al, $88
    jne Error
    in al, dx
    xor al, $80
    jne Error
    mov al, 0
    call SetLines
    xor al, 8
    jne Error
    in al, dx
    xor al, 0
    jne Error
    Good:
    clc
    ret
    Error:
    stc
    ret
.endproc

;; Sets a port's lines.
;; In: AL = the lines, BH = the bit for the loop back, DX = the port's lines in
;; Out: AL = the lines in
.proc SetLines
    dec dx
    dec dx
    or al, bh
    ; Falls into <SetLinesAsIs>.
.endproc

;; The part of <SetLines> without the loop back's bit.
.proc SetLinesAsIs
    out dx, al
    jmps Settle
    Settle:
    inc dx
    inc dx
    ; Falls into <ReadLines>.
.endproc

;; Reads a port's lines.
;; In: BH = 0 for the plug, DX = the port's lines in
;; Out: AL = the lines, without the ring line for the plug
.proc ReadLines
    in al, dx
    or bh, bh
    jne Return
    and al, $BB
    Return:
    ret
.endproc

;; Waits.
;; In: CX = the time, in units of about 47 milliseconds
;; Out: CX = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
.proc Delay
    push cx
    mov cx, $3340
    Wait:
    loop Wait
    pop cx
    loop Delay
    ret
.endproc

;; Beeps.
;; In: AH = 0 for a short beep, 1 for a long one, and others for none
;; Keeps: BX, DX, SI, DI, BP, DS, ES
.proc TestBeep
    push ax
    push cx
    or ah, ah
    mov cx, 1
    je Sound
    dec ah
    mov cx, 10
    je Sound
    pop cx
    pop ax
    ret
    Sound:
    mov al, $B6
    out TimerControl, al
    mov ax, $0215
    out Timer2, al
    mov al, ah
    out Timer2, al
    in al, BoardControl
    or al, 3
    out BoardControl, al
    call Delay
    in al, BoardControl
    and al, $FC
    out BoardControl, al
    mov cx, 1
    call Delay
    pop cx
    pop ax
    ret
.endproc
