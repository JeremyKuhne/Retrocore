; retrocore: style=strict

;; The test of the internal modem: G in the menu.

;; What shows while the modem's test runs.
TestingModemText:
    .byte 14
    .byte "TESTING MODEM"
    .byte 255

;; Interrupt $8C: tests the internal modem. Its commands are in the technical reference.
;; In: AH = 0 or 1 to show the picture, 'G' or $FF for the test
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
.proc TestInternalModem
    call SetTestData
    or ah, ah
    je ShowPicture
    cmp ah, 1
    je ShowPicture
    cmp ah, 'G'
    je Test
    cmp ah, $FF
    je Test
    jmps Return
    ModemPicture:
    .byte 34
    .byte 10, 218, 196, 191, 11, 253, 179, 218, 217, "-->", 11, 250, 179, 179
    .byte 11, 254, 179, 192, 191, 11, 253, 192, 196, 217, "<--", 10, 10, 11
    .byte 253
    .byte 255
    ModemLetter:
    .byte 2
    .byte 'G'
    .byte 1, 125, 253, 31, 252
    ShowPicture:
    mov al, 6
    int $81
    mov bp, ModemPicture-ROM_BASE
    int $82
    in al, BoardStatus
    and al, 2
    jne ShowLetter
    or dh, $80
    mov bl, $87
    ShowLetter:
    mov bp, ModemLetter-ROM_BASE
    int $82
    Return:
    clc
    retf 2
    ModemCommands:
    .byte $0E, 'I', $0D, $0E, "L 1", $0D, $0E, 'Q', $0D, $0E, "T 0", $0D, $0E
    .byte "Z 1", $0D, $0E, "D 555", $0D
    QueryReply:
    .byte $0D, "H0S0 T04"
    Test:
    in al, BoardStatus
    and al, 2                           ; the modem is absent when bit 1 is 1
    je HaveModem
    mov bx, $0110
    jmp HaveError
    HaveModem:
    mov bp, TestingModemText-ROM_BASE
    mov bl, $87                         ; from the color bright
    mov dx, $8A0D
    int $82
    mov dx, MODEM_PORT+1
    call EnableSerial
    add dx, 3
    call TestSerialSpeeds
    jae SpeedGood
    mov bx, $0415
    jmp HaveError

    ; 300 bits a second, with seven bits, even parity and one stop bit.
    SpeedGood:
    mov cx, 373
    call SetDivisor
    mov al, $1A
    out dx, al
    jmps Settle1
    Settle1:
    inc dx
    mov al, 1
    out dx, al
    jmps Settle2
    Settle2:
    inc dx
    mov al, $20
    out dx, al
    jmps Settle3
    Settle3:
    sub dx, 3
    in al, dx
    jmps Settle4
    Settle4:
    call WaitForSerial
    dec dx
    dec dx
    cmp al, 1
    je Initialize
    add dx, 5
    call EmptySerial

    ; The modem starts afresh, and answers no longer in words.
    Initialize:
    call StopAsked
    jb ToReturn
    mov si, ModemCommands-ROM_BASE
    call SendModemCommand
    jae LongResponse
    add bl, $20
    jmp ModemError
    LongResponse:
    call WaitForModem
    call StopAsked
    jb ToReturn
    call SendModemCommand
    jae ReadResponse
    add bl, $30
    jmp ModemError
    ReadResponse:
    mov cx, 1
    call ReadReply
    jae CheckResponse
    add bl, $38
    jmp ModemError
    CheckResponse:
    cmp byte [di], '4'
    je Query
    mov bl, $3F
    jmp ModemError

    ; It must say that its line is on-hook, that it counts no rings and that its own test is passed.
    Query:
    call StopAsked
    jb ToReturn
    call SendModemCommand
    jae ReadQuery
    add bl, $40
    jmp ModemError
    ReadQuery:
    mov cx, 9
    call ReadReply
    jae CompareQuery
    add bl, $48
    jmp ModemError
    CompareQuery:
    mov cx, 9
    mov bp, QueryReply-ROM_BASE
    NextCompare:
    cs
    mov al, [bp+0]
    cmp [di], al
    jne Different
    inc di
    inc bp
    loop NextCompare
    jmps NotReady
    Different:
    mov bl, $4F
    jmp ModemError
    NotReady:
    call StopAsked
    jae LinesOff
    ToReturn:
    jmp Finish

    ; With the port's lines off it must not answer.
    LinesOff:
    add dx, 4
    xor al, al
    out dx, al
    sub dx, 4
    sub si, 3
    call SendModemCommand
    jae NoReply
    add bl, $50
    jmp ModemError
    NoReply:
    mov cx, 1
    call ReadReply
    jb CheckSilent
    mov bl, $5F
    jmp ModemError
    CheckSilent:
    cmp bl, 1
    je LinesOn
    add bl, $58
    jmp ModemError

    ; With them on again it must.
    LinesOn:
    add dx, 4
    mov al, 1
    out dx, al
    sub dx, 4
    call StopAsked
    jb ToReturn
    call SendModemCommand
    jae ReadLinesOn
    add bl, $60
    jmp ModemError
    ReadLinesOn:
    mov cx, 1
    call ReadReply
    jae CheckLinesOn
    add bl, $68
    jmp ModemError
    CheckLinesOn:
    cmp byte [di], '4'
    je Transparent
    mov bl, $6F
    jmp ModemError

    ; In the transparent mode it takes no commands.
    Transparent:
    sub si, 8
    call SendModemCommand
    jae NoTransparent
    add bl, $70
    jmp ModemError
    NoTransparent:
    mov cx, 1
    call ReadReply
    jb CheckTransparent
    mov bl, $7F
    jmp ModemError
    CheckTransparent:
    cmp bl, 1
    je ResetModem
    add bl, $78
    jmp ModemError

    ; Out 1 resets it.
    ResetModem:
    add dx, 4
    mov al, 5
    out dx, al
    sub dx, 4
    mov cx, 12
    NextWait:
    push cx
    xor cx, cx
    WaitForReset:
    loop WaitForReset
    pop cx
    loop NextWait
    sub si, 3
    call SendModemCommand
    jae AfterReset
    add bl, $80
    jmp ModemError
    AfterReset:
    mov cx, 9
    call ReadReply
    jae Loop
    add bl, $88
    jmp ModemError

    ; The loop back test: each character but the command character and the carriage return comes back.
    Loop:
    add dx, 4
    mov al, 1
    out dx, al
    sub dx, 4
    call StopAsked
    jb Dial
    add si, 5
    call SendModemCommand
    jb LoopSendError
    mov cx, 1
    call ReadReply
    jb LoopReadError
    cmp byte [di], '4'
    jne LoopDifferent
    sub cx, cx
    WaitForLoop:
    loop WaitForLoop
    mov ah, 0
    NextCharacter:
    call StopAsked
    jb Dial
    call SendCharacter
    jb LoopSendError
    mov cx, 1
    call ReadReply
    jb LoopReadError
    cmp [di], ah
    jne LoopDifferent
    Following:
    inc ah
    cmp ah, $80
    je LoopDone
    cmp ah, 14
    je Following
    cmp ah, 13
    je Following
    jmps NextCharacter
    LoopSendError:
    add bl, $90
    jmps ModemError
    LoopReadError:
    add bl, $98
    jmps ModemError
    LoopDifferent:
    mov bl, $9F
    jmps ModemError

    ; With no telephone line dialing must end with the answer that there is no dial tone.
    LoopDone:
    call StopAsked
    Dial:
    jb Finish
    call SendModemCommand
    jae ReadDial
    add bl, $A0
    jmps DialError
    ReadDial:
    mov cx, 2
    call ReadReply
    jae CheckDial
    add bl, $A8
    jmps DialError
    CheckDial:
    cmp byte [di], '3'
    jne DialDifferent
    inc di
    cmp byte [di], '4'
    je StartOver
    DialDifferent:
    mov bl, $AF
    DialError:
    mov bh, 3
    jmps HaveError

    ; The modem starts afresh once more.
    StartOver:
    sub si, 28
    call SendModemCommand
    call WaitForModem
    xor dx, dx
    xor bx, bx
    jmps Finish
    ModemError:
    mov bh, 2
    HaveError:
    mov dh, bh
    add dh, 'A'-1
    mov dl, 32
    Finish:
    push dx
    mov dx, MODEM_PORT+4
    xor ax, ax
    out dx, al
    pop dx
    stc
    retf 2
.endproc

;; Sends a command to the modem, up to its carriage return.
;; In: SI = the command, DX = the port
;; Out: SI = the next command, carry = set after an error, with its number in BL
;; Keeps: CX, DX, DI, BP, DS, ES
.proc SendModemCommand
    push dx
    Next:
    cs
    mov ah, [si]
    call SendCharacter
    jb Error
    inc si
    cmp ah, 13
    jne Next
    clc
    jmps Return
    Error:
    stc
    Return:
    pop dx
    ret
.endproc

;; Sends a character to a serial port.
;; In: AH = the character, DX = the port
;; Out: carry = set after an error, with its number in BL
.proc SendCharacter
    push dx
    add dx, 6
    mov bl, 7
    in al, dx
    and al, $30
    cmp al, $30                         ; the other side is ready to send and to take
    jne Error
    sub dx, 4
    in al, dx
    jmps Settle
    Settle:
    dec dx
    dec dx
    mov al, ah
    out dx, al
    inc dx
    inc dx
    call WaitForSerial
    cmp al, 2
    je Good
    mov bl, al
    jmps Error
    Good:
    clc
    jmps Return
    Error:
    stc
    Return:
    pop dx
    ret
.endproc

;; Reads what the modem answers, into <ModemReply>.
;; In: CX = the characters to keep, DX = the port
;; Out: DI = <ModemReply>, carry = set after an error, with its number in BL: 1 for no answer
.proc ReadReply
    push dx
    push si
    mov di, ModemReply
    push di
    mov si, cx
    inc dx
    inc dx
    mov bl, 1
    mov cx, 20
    NextWait:
    push cx
    xor cx, cx
    Look:
    in al, dx
    cmp al, 4
    je Arrived
    cmp al, 6
    je LineError
    loop Look
    pop cx
    loop NextWait
    jmps Error
    LineError:
    pop cx
    inc bl
    jmps Error
    Arrived:
    pop cx
    mov bx, 100
    NextRead:
    dec dx
    dec dx
    in al, dx
    or si, si
    je Kept
    dec si
    mov [di], al
    inc di
    Kept:
    or bl, bl
    jne WaitForNext
    mov bl, 3
    jmps Error
    WaitForNext:
    dec bx
    inc dx
    inc dx
    xor cx, cx
    LookAgain:
    call WaitForSerial
    cmp al, 4
    je NextRead
    cmp al, 6
    jne CheckEnd
    mov bl, 4
    jmps Error
    CheckEnd:
    cmp al, 1
    je CheckCarrier
    add dx, 4
    in al, dx
    sub dx, 4
    loop LookAgain
    mov bl, 5
    jmps Error
    CheckCarrier:
    add dx, 3
    in al, dx
    test al, 1
    clc
    je Return
    mov bl, 6
    Error:
    stc
    Return:
    pop di
    pop si
    pop dx
    ret
.endproc

;; Waits for about three seconds.
.proc WaitForModem
    mov al, 11
    Next:
    sub cx, cx
    Loop:
    push ax
    pop ax
    loop Loop
    dec al
    jne Next
    ret
.endproc
