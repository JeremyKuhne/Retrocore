; retrocore: style=strict

;; What the tests in the ROM and on diskettes call: formatted text, a place for it, and the joysticks' test.

;; Interrupt $82: shows a text with instructions about its place and its colors. The text's first byte is its length and
;; one more. Then come its characters, and then the instructions, a byte each:
;;
;; - 0: goes past a character. 1 to 80: writes the next character that many times.
;; - 81 to 160, and 209 to 249: goes to the next row, and as many columns to the right as the number less 121.
;; - 161 to 208: takes a color from the characters, and writes the one after it as many times as the number less 161.
;; - -1: writes all of the characters once. -2: begins with the first character again.
;; - -3: goes down as many rows as the next byte less 40. -5: goes to the next row's start, and begins with the first
;;   character again.
;; - -4: ends the text. -6: another text follows.
;;
;; Between characters that are written once, 13 goes to the next row's start, 10 goes down a row, 11 does too and goes
;; right by the next byte, and 12 begins another text a byte later. The characters are taken from the start when they
;; run out.
;; In: BP = the text, in the caller's code segment, DH = the row, with bit 5 for a beep at the end, which bit 7 makes a
;; long one, bit 6 for characters without instructions, and bit 7 to begin with the color BL, DL = the column, with bit
;; 7 to wait for a key at the end, BL = the color
;; Out: DH = the row, DL = the column
;; Also: PRNT3 (PCJR83)
.proc ShowText
    push ax
    push es
    push bp
    mov bp, sp

    ; The caller's code segment has the text.
    mov ax, [bp+8]
    mov es, ax
    pop bp
    push bx
    push cx
    push bp
    push si
    push di
    push ds
    push dx
    call SetDataSegment
    mov bh, [DisplayPage]
    xor cx, cx
    NextText:
    mov di, 1
    es
    mov al, [bp+0]
    xor ah, ah
    mov si, ax
    test dh, $80
    jnz HaveColor
    mov bl, 7                           ; white on black
    HaveColor:
    test dh, $40
    jz WithInstructions
    inc si
    and dx, $1F7F

    ; SI counts up to 0 while DI goes through the characters.
    WriteAll:
    inc cl
    dec di
    not si
    add si, 2
    NextSingle:
    inc di
    inc si
    jz ToEnd
    es
    mov al, [bp+di]
    cmp al, $0D
    jnz CheckLineFeed
    add dh, 1
    mov dl, 0
    jmps NextSingle
    CheckLineFeed:
    cmp al, $0A
    jnz CheckDownRight
    inc dh
    jmps NextSingle
    CheckDownRight:
    cmp al, $0B
    jnz CheckNextText
    inc dh
    inc si
    inc di
    es
    mov al, [bp+di]
    add dl, al
    jmps NextSingle
    CheckNextText:
    cmp al, $0C
    jnz Write
    inc di
    inc di
    add bp, di
    jmps NextText
    WithInstructions:
    and dx, $1F7F
    NextInstruction:
    es
    mov cl, [bp+si]
    inc si
    cmp cl, 0
    jz NextCharacter
    jl Special
    cmp cl, $51
    jl Write
    jmps Moves

    ; -1 to -6, in turn. Others go on below as 128 and more.
    Special:
    inc cl
    jz WriteAll
    inc cl
    jz FirstCharacter
    inc cl
    jz Down
    inc cl
    jz ToEnd
    inc cl
    jz NextRowStart
    inc cl
    jz AnotherText
    sub cx, 6
    Moves:
    sub cl, $51
    cmp cl, $50
    jl NextRow
    sub cl, $50
    cmp cl, $51
    jl TakeColor
    ToEnd:
    jmps End
    Write:
    call SetCursorPlace
    push di
    push si
    mov ah, 9
    es
    mov al, [bp+di]
    add dl, cl
    int $10
    pop si
    pop di
    NextCharacter:
    cmp si, 0
    jge CheckLast
    jmp NextSingle
    CheckLast:
    es
    mov al, [bp+0]
    xor ah, ah
    inc di
    cmp ax, di
    jg NextInstruction
    jmps FirstCharacter
    NextRowStart:
    mov dl, 0
    inc dh
    FirstCharacter:
    mov di, 1
    jmps NextInstruction
    NextRow:
    sub cl, $28
    add dl, cl
    inc dh
    jmps NextInstruction
    TakeColor:
    es
    mov bl, [bp+di]
    inc di
    jz NextCharacter
    jmps Write
    Down:
    es
    mov ah, [bp+si]
    inc si
    sub ah, $28
    add dh, ah
    jmp NextInstruction
    AnotherText:
    add bp, si
    jmp NextText

    ; BX gets the row and the column that the caller gave, with their bits.
    End:
    call SetCursorPlace
    pop bx
    push bx
    test bh, $20
    jz CheckKey
    test bh, $80
    jz ShortBeep
    mov bl, 3
    call Beep
    jmps CheckKey
    ShortBeep:
    mov bl, 1
    call Beep
    CheckKey:
    pop bx
    test bl, $80
    jz Return
    mov ah, 0
    int $16

    ; Carry would be set for a Y, but IRET puts the caller's flags back.
    cmp al, $59
    clc
    jnz Return
    stc
    Return:
    pop ds
    pop di
    pop si
    pop bp
    pop cx
    pop bx
    pop es
    pop ax
    iret
.endproc

;; Interrupt $81: finds a place for a text after what is on the pages, from the last page down. When a page has no more
;; room for it, that page shows a star, and the page before it shows.
;; In: AL = the text's columns
;; Out: DH = the row, DL = the column
;; Also: LOCATEI (PCJR83)
.proc FindPlace
    push bx
    push bp
    push ax
    mov bh, 7
    NextPage:
    mov ah, 3
    int $10
    pop ax
    push ax
    cmp dh, $14
    jl HaveRow
    dec bh
    jmps NextPage
    HaveRow:
    mov ah, $26
    sub ah, dl
    cmp al, ah
    jl Return

    ; It doesn't fit to the right, so 12 rows down.
    mov dl, 2
    add dh, $0C
    cmp dh, $14
    jl Return
    mov dx, $1525
    mov bp, StarText-ROM_BASE
    int $82
    dec bh
    mov al, bh
    mov ah, 5
    int $10
    mov dx, $0102
    Return:
    pop ax
    pop bp
    pop bx
    iret
.endproc

;; The star of <FindPlace>, for <ShowText>.
StarText:
    .byte $02, $2A, $FF, $00, $FC

;; Interrupt $89: tests the joysticks.
;; In: AH = 0 to show their picture, 1 to show it with the letter that starts function $45, $45 or $FF to read them
;; once, $36 to show how they move and which buttons are down, or $37 to show it as <TestStickKeys> does
;; Out: DX = the error, two characters, when AH isn't 0, 1 or another number
;; Also: JOYSTICK (PCJR83)
.proc TestJoysticks
    xor bx, bx
    or ah, ah
    jz RunJoystickTest::Picture
    cmp ah, 1
    jz RunJoystickTest::PictureAndLetter
    cmp ah, $36
    jz RunJoystickTest::ShowScreen
    cmp ah, $45
    jz RunJoystickTest::ReadOnce
    cmp ah, $FF
    jz RunJoystickTest::ReadOnce
    mov bl, $5A
    cmp ah, $37
    jz RunJoystickTest::ShowScreen
    jmp RunJoystickTest::Return
.endproc

;; The longest and the shortest time that is no error in <TestJoysticks>, function $36.
AnyLimits:
    .word $036B, $0002

;; The same for functions $45 and $FF, a pair for each of the four axes. Each axis has to take longer than the one
;; before, as with a plug that has another resistance for each.
CenterLimits:
    .word $0028, $0012
    .word $0046, $0025
    .word $006D, $003C
    .word $008D, $004F

;; What <TestJoysticks> does for each function.
;; In: AH = the function, BX = 0, or $5A for function $37
.proc RunJoystickTest
    Picture:
    call ShowJoystick
    iret
    PictureAndLetter:
    call ShowJoystick
    mov bp, JoystickLetter-ROM_BASE
    int $82
    iret
    ReadOnce:
    push cs
    pop ds
    xor bx, bx
    mov ah, 1
    mov si, CenterLimits-ROM_BASE
    NextAxis:
    call ReadAxis
    call AddAxisError
    add si, 4
    rol ah, 1
    test ah, $10
    jz NextAxis
    mov dh, bh
    or dh, bl
    jmp ReturnError
    ShowScreen:
    mov ax, 1
    int $10
    push cs
    pop ds
    mov ah, 1
    mov ch, $20
    int $10
    mov dx, $0400
    mov bp, StickScreenText-ROM_BASE
    int $82
    mov cx, $000D
    mov dx, $0800
    mov bp, StickRowText-ROM_BASE
    NextRow:
    int $82
    loop NextRow
    cmp bl, $5A                         ; function $37?
    jnz NextRound
    jmp TestStickKeys
    NextRound:
    mov bp, StickPlaceText-ROM_BASE
    mov ah, 1
    NextStick:
    mov dl, al
    call ReadAxis
    mov si, AnyLimits-ROM_BASE
    call AddAxisError
    call FindThirteenth
    rol ah, 1
    test ah, $0A
    jnz NextStick

    ; The row is 8 more than the second axis's thirteenth, and the column the first one's.
    mov dh, al
    add dx, $8817
    test ah, $10
    pushf
    jz HavePlace
    sub dl, $13
    HavePlace:
    push bx
    cmp bh, $11
    mov bl, $0F
    jnz ShowPlace
    mov bl, 0
    ShowPlace:
    call ClearStickWindow
    int $82
    pop bx
    popf
    jz NextStick
    push bx
    mov dx, GamePort
    in al, dx
    mov dx, $821F
    mov bp, ButtonText-ROM_BASE
    NextButton:
    mov bl, 9
    test ah, al
    jnz ShowButton
    mov bl, 0
    ShowButton:
    int $82
    or dh, $80
    rol ah, 1
    jb CheckError
    test ah, $40
    jz NextButton
    dec dx
    jmps NextButton
    ; BH and BL have four bits for each axis.
    CheckError:
    pop bx
    mov dx, $2A2A
    or bx, bx
    jz CheckBreak
    test bx, $8888                      ; an axis shorter than it should be
    jz CheckNone
    mov dx, $4320
    jmps ReturnError
    CheckNone:
    cmp bx, $1111
    jnz CheckRight
    mov dx, $4141
    jmps ReturnError
    CheckRight:
    cmp bl, $11
    jnz CheckLeft
    mov dl, $41
    and bl, $CC
    CheckLeft:
    cmp bh, $11
    jnz HaveMissing
    mov dh, $41
    and bh, $CC
    HaveMissing:
    or bl, bl
    jz CheckBoth
    mov dl, $42
    CheckBoth:
    or bh, bh
    jz CheckEither
    mov dh, $42
    jmps ReturnError
    CheckEither:
    cmp dl, $42
    jz ReturnError
    CheckBreak:
    call LookForBreak
    jnz ReturnError
    jmp NextRound
    ReturnError:
    stc
    retf 2
    Return:
    iret
.endproc

;; Shows the picture of a joystick where there is room.
.proc ShowJoystick
    mov bp, JoystickText-ROM_BASE
    mov al, 3
    int $81
    int $82
    ret
.endproc

;; Has Ctrl and Break been pressed?
;; Out: zero = clear if so
.proc LookForBreak
    push ax
    push ds
    call SetDataSegment
    mov al, [BreakPressed]
    pop ds
    test al, $80
    pop ax
    ret
.endproc

;; Measures how long one of a joystick's axes takes.
;; In: AH = the axis's bit in <GamePort>
;; Out: CX = the time, 0 to $36B, AL = $FF if it never ends
.proc ReadAxis
    push dx
    mov dx, GamePort
    mov cx, $036B
    WaitForLast:
    in al, dx
    test ah, al
    loopne WaitForLast
    mov cx, $036B
    cli
    out dx, al
    WaitForEnd:
    in al, dx
    test ah, al
    loopne WaitForEnd
    sti
    jcxz NoEnd
    neg cx
    add cx, $036B
    jmps Done
    NoEnd:
    mov al, $FF
    Done:
    pop dx
    ret
.endproc

;; Makes an axis's time into one of 13 places.
;; In: CX = the time
;; Out: AL = the place, 0 to 12
;; Keeps: BX, CX, DX, SI, DI, BP
.proc FindThirteenth
    push bx
    mov bx, $000A
    mov al, 0
    NextPlace:
    cmp cx, bx
    jl Done
    cmp al, $0C
    jz Done
    add bx, 8
    inc ax
    jmps NextPlace
    Done:
    pop bx
    ret
.endproc

;; Clears the window of a joystick's place.
;; In: DL = 20 or more for the right window
;; Keeps: AX, BX, CX, DX, BP
.proc ClearStickWindow
    push bp
    push dx
    push cx
    push bx
    push ax
    mov ax, $0600
    mov bh, 7
    mov cx, $0804
    cmp dl, $14
    mov dx, $1410
    jl HaveWindow
    mov cl, $17
    mov dl, $23
    HaveWindow:
    int $10
    pop ax
    pop bx
    pop cx
    pop dx
    pop bp
    ret
.endproc

;; Notes whether an axis's time is right, in four bits that go into BX from the top: 1 for no end, 4 for too long, 2 for
;; more than the limit and 8 for less than the lower one.
;; In: AL = $FF for no end, CX = the time, SI = the limits, BX = the bits of the axes before it
;; Out: BX = the bits
.proc AddAxisError
    push cx
    cmp al, $FF
    jnz HasEnd
    or bl, 1
    jmps HaveBits
    HasEnd:
    cmp cx, $036B
    jle CheckLongest
    or bl, 4
    jmps HaveBits
    CheckLongest:
    cmp cx, [si]
    jle CheckShortest
    or bl, 2
    jmps HaveBits
    CheckShortest:
    cmp cx, [si+2]
    jge HaveBits
    or bl, 8
    HaveBits:
    mov cl, 4
    ror bx, cl
    pop cx
    ret
.endproc

;; A row of blocks for the four buttons, and the top and the bottom of the two windows, for <ShowText>.
StickScreenText:
    .byte $05, $07, $20, $09, $DB, $A4, $A7, $A4
    .byte $A7, $A5, $A7, $A4, $A7, $FB, $FB, $FB
    .byte $FA, $07, $20, $C9, $C8, $CD, $BB, $BC
    .byte $03, $01, $00, $0D, $01, $00, $04, $01
    .byte $00, $0D, $01, $00, $03, $FD, $35, $FB
    .byte $03, $00, $01, $0D, $00, $01, $04, $00
    .byte $01, $0D, $00, $01, $03, $FB, $85, $FC

;; A row of the two windows.
StickRowText:
    .byte $03, $20, $BA, $03, $01, $0D, $01, $04
    .byte $01, $0D, $01, $FB, $FC

;; The mark of a joystick's place.
StickPlaceText:
    .byte $02, $0F, $FF

;; A button.
ButtonText:
    .byte $02, $DB, $06, $73, $06, $6A, $FD, $26
    .byte $FC

;; The picture of a joystick.
JoystickText:
    .byte $15, $0A, $0A, $0A, $0B, $02, $FE, $0B
    .byte $FE, $DA, $C1, $BF, $0B, $FD, $C0, $C4
    .byte $D9, $0A, $0B, $FD, $0C, $FF

;; The end of <JoystickText>, after its 12.
JoystickTail:
    .byte $07, $07, $20, $87, $36, $07, $20, $A2
    .byte $A2, $A2, $FD, $1F, $7B, $FC

;; The E that comes with the picture for function 1: the letter that starts function $45.
JoystickLetter:
    .byte $05, $87, $20, $45, $20, $FD, $2F, $74
    .byte $A2, $01, $01, $FD, $1F, $7B, $FC

;; The scan codes that stand for a joystick and its buttons in <TestStickKeys>. $01 is Esc, the last but one; any other
;; key is taken as the byte after the last.
StickKeys:
    .byte $48, $4B, $47, $4D, $49, $50, $4F, $51
    .byte $1C, $39, $11, $1E, $10, $1F, $12, $2C
    .byte $2B, $2D, $01, $0F

;; What each of <StickKeys> does: 1 is up, 2 left, 4 right, 8 down, $10 and $20 the two buttons, and $40 the left
;; joystick.
StickKeyBits:
    .byte $01, $02, $03, $04, $05, $08, $0A, $0C
    .byte $10, $20, $41, $42, $43, $44, $45, $48
    .byte $4A, $4C, $50, $60, $00

;; The part of <TestJoysticks> for function $37. The keys move the marks: a device in a joystick's place may send scan
;; codes instead. A mark goes back to the middle when its key hasn't come again for a while. Break ends it.
.proc TestStickKeys
    call SetDataSegment
    push ds
    mov byte [$0012], 0
    mov ax, $0050
    mov ds, ax
    push ds
    pop es
    mov cx, 6
    mov al, 1
    mov di, $0029
    rep
    stosw
    jmps ToTimes
    NextKey:
    mov ah, 1
    int $16
    jnz HaveKey
    ToTimes:
    jmp CountTimes
    HaveKey:
    mov ah, 0
    int $16
    mov al, ah
    mov cx, $0015
    cld
    mov di, StickKeys-ROM_BASE
    push cs
    pop es
    repne
    scasb
    mov ax, di
    sub ax, StickKeys-ROM_BASE
    dec ax
    mov bx, StickKeyBits-ROM_BASE
    cs
    xlat
    mov bx, $0029
    test al, $40
    pushf
    jz HaveStick
    add bx, 6
    HaveStick:
    mov dx, $8C1B
    test al, 1
    jz CheckDown
    mov dh, $88
    CheckDown:
    test al, 8
    jz CheckRight
    mov dh, $90
    CheckRight:
    test al, 4
    jz CheckLeft
    mov dl, $1F
    CheckLeft:
    test al, 2
    jz CheckMoved
    mov dl, $17
    CheckMoved:
    cmp dx, $8C1B
    jz CheckButtons
    popf
    pushf
    jz HaveColumn
    sub dl, $13
    HaveColumn:
    cmp [bx+12], dx
    jz SetStickTime
    call ClearStickWindow
    mov bp, StickMoveText-ROM_BASE
    push dx
    push bx
    mov bl, $0E
    int $82
    pop bx
    pop dx
    mov [bx+12], dx
    SetStickTime:
    mov word [bx], $05FF
    CheckButtons:
    mov dx, $821F
    mov bp, ButtonText-ROM_BASE
    popf
    jz CheckFirstButton
    mov dl, $0C
    CheckFirstButton:
    test al, $10
    jz CheckSecondButton
    push bx
    mov bl, 0
    int $82
    pop bx
    mov word [bx+2], $05FF
    jmps CheckOther
    CheckSecondButton:
    sub dl, 9
    CheckOther:
    test al, $20
    jz CountTimes
    push bx
    mov bl, 0
    or dh, $80
    int $82
    pop bx
    mov word [bx+4], $05FF
    CountTimes:
    mov cx, 4
    mov bx, $002B
    mov dx, $821F
    mov bp, ButtonText-ROM_BASE
    NextButton:
    dec word [bx]
    jnz SkipButton
    push bx
    mov bl, 9
    int $82
    pop bx
    or dh, $80
    jmps ButtonDone
    SkipButton:
    sub dl, 9
    ButtonDone:
    cmp dl, $0D
    jnz AfterButton
    dec dx
    inc bx
    inc bx
    AfterButton:
    inc bx
    inc bx
    loop NextButton
    sub bx, 12
    mov cl, 2
    mov bp, StickMoveText-ROM_BASE
    mov dx, $0C1B
    NextStick:
    dec word [bx]
    jnz StickDone
    call ClearStickWindow
    push bx
    mov [bx+12], dx
    or dh, $80
    mov bl, $0E
    int $82
    pop bx
    StickDone:
    mov dx, $0C08
    add bx, 6
    loop NextStick
    call LookForBreak
    jnz End
    jmp NextKey

    ; $4220, "B ", when an error came meanwhile: byte $12 counts the keyboard's.
    End:
    pop ds
    sub dh, dh
    mov bl, dh
    mov bh, [$0012]
    or bh, bh
    jz ToReturn
    mov dx, $4220
    ToReturn:
    jmp RunJoystickTest::ReturnError
.endproc

;; The mark of a joystick's place: five rows of five blocks.
StickMoveText:
    .byte $02, $DB, $05, $74, $05, $74, $05, $74
    .byte $05, $74, $05, $FC

;; Fills the first 8K, and its last byte makes the sum of the ROM's first half right.
StartupFill:
    .res 151, 0
    .byte $AB
