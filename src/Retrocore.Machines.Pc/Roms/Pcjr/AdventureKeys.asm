; retrocore: style=strict

;; The Keyboard Adventure's second picture: the keyboard. Each key that is pressed for the first time sends the man to
;; it.

;; Shows the keyboard, and does what the keys say until <Ending> is 2.
.proc ShowKeyboard
    mov ax, cs
    mov ds, ax
    mov ax, ADVENTURE_DATA
    mov es, ax
    call BuildMen
    push ds
    sub ax, ax
    mov ds, ax
    mov dx, BreakHandler-ROM_BASE
    mov ax, cs
    mov bx, [BreakVector]
    mov cx, [BreakVector+2]
    mov [BreakVector], dx
    mov [BreakVector+2], ax
    pop ds
    es
    mov [OldBreakVector], bx
    es
    mov [OldBreakSegment], cx
    mov al, 0
    mov cx, $04DB                       ; the variables, up to <OldFontOffset>
    mov di, 0
    rep
    stosb
    es
    mov byte [OnKeyboard], 1
    es
    mov byte [TextColor], 3
    push es
    mov ax, MUSIC_DATA
    mov es, ax
    es
    mov byte [MusicState], 0
    pop es
    call ClearPictures
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    mov bx, KeyBuffer
    mov [KeyBufferHead], bx
    mov [KeyBufferTail], bx             ; no keys typed ahead
    pop ds
    mov ah, 0
    mov al, 4
    int $10
    mov ah, 11
    mov bh, 0
    mov bl, 0
    int $10
    mov ah, 11
    mov bh, 1
    mov bl, 0
    int $10
    es
    cmp byte [PcKeyboard], 0
    je Keys62
    mov si, KeyPlaces83-ROM_BASE
    jmps HaveKeys
    Keys62:
    mov si, KeyPlaces62-ROM_BASE
    HaveKeys:
    mov di, KeyPlaces
    mov cx, 86
    rep
    movsw
    push ds
    mov dx, $006F                       ; where the picture is blank
    call SaveBackground
    call SwapPictures
    call SaveBackground
    mov dx, $0011
    mov cx, 14
    call WalkDown
    es
    mov [ManPlace], dx
    pop ds
    call DrawFrame

    ; With the secret begun, eight marks stand for its letters.
    es
    cmp byte [SecretBegun], $B3
    jne StartLine
    mov cx, 8
    mov dx, $0C0D
    NextMark:
    push cx
    mov ah, 2
    mov bh, 0
    int $10
    call MoveMark
    inc dx
    inc dx
    pop cx
    loop NextMark
    StartLine:
    mov dx, 3
    mov ah, 2
    mov bh, 0
    int $10
    call MoveMark

    ; A shift key makes no key by itself. The first time that one is down it is handled as if it did.
    NextKey:
    mov ah, 2
    int $16
    es
    cmp byte [AltSeen], 0
    jne CheckCtrl
    test al, ALT_DOWN
    je CheckCtrl
    jmp FirstAlt
    CheckCtrl:
    es
    cmp byte [CtrlSeen], 0
    jne CheckLeftShift
    test al, CTRL_DOWN
    je CheckLeftShift
    jmp FirstCtrl
    CheckLeftShift:
    es
    cmp byte [LeftShiftSeen], 0
    jne CheckRightShift
    test al, LEFT_SHIFT_DOWN
    je CheckRightShift
    jmp FirstLeftShift
    CheckRightShift:
    es
    cmp byte [RightShiftSeen], 0
    jne CheckCapsLock
    test al, RIGHT_SHIFT_DOWN
    je CheckCapsLock
    jmp FirstRightShift
    CheckCapsLock:
    es
    cmp byte [CapsLockSeen], 0
    jne CheckPcKeys
    test al, CAPS_LOCK_ON
    je CheckPcKeys
    jmp FirstCapsLock
    CheckPcKeys:
    es
    cmp byte [PcKeyboard], 0
    je CheckFn
    es
    cmp byte [NumLockSeen], 0
    jne CheckScrollLock
    test al, NUM_LOCK_ON
    je CheckScrollLock
    jmp FirstNumLock
    CheckScrollLock:
    es
    cmp byte [ScrollLockSeen], 0
    jne CheckFn
    test al, SCROLL_LOCK_ON
    je CheckFn
    jmp FirstScrollLock

    ; Fn is the same. The bit goes, so that it isn't seen again.
    CheckFn:
    es
    cmp byte [FnSeen], 0
    jne CheckBreak
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    mov al, [FnState]
    push ax
    and al, $7F
    mov [FnState], al
    pop ax
    pop ds
    and al, $80
    test al, $80
    je CheckBreak
    jmp FirstFn
    CheckBreak:
    es
    test byte [BreakHit], $80
    je CheckKey
    jmp TakeBreak
    CheckKey:
    mov ah, 1
    int $16
    jne TakeKey
    jmp NextKey

    ; Ctrl with J, M, H and G would move the cursor or beep.
    TakeKey:
    mov ah, 0
    int $16
    cmp ax, $240A                       ; Ctrl and J
    jne NotCtrlJ
    jmp NextKey
    NotCtrlJ:
    cmp ax, $320D                       ; Ctrl and M
    jne NotCtrlM
    jmp NextKey
    NotCtrlM:
    cmp ax, $2308                       ; Ctrl and H
    jne NotCtrlH
    jmp NextKey
    NotCtrlH:
    cmp ax, $2207                       ; Ctrl and G
    jne NotCtrlG
    jmp NextKey
    NotCtrlG:
    cmp ah, 93                          ; Shift and F10
    je Restart
    Handle:
    call HandleKey
    es
    cmp byte [Ending], 2
    jne CheckRestart
    jmps End
    nop
    CheckRestart:
    es
    cmp byte [Ending], 0
    jne Restart
    jmp NextKey
    FirstAlt:
    mov ax, $3800
    es
    mov byte [AltSeen], 1
    jmps Handle
    FirstCtrl:
    mov ax, $1D00
    es
    mov byte [CtrlSeen], 1
    jmps Handle
    FirstLeftShift:
    mov ax, $2A00
    es
    mov byte [LeftShiftSeen], 1
    jmps Handle
    FirstRightShift:
    mov ax, $3600
    es
    mov byte [RightShiftSeen], 1
    jmps Handle
    FirstCapsLock:
    mov ax, $3A00
    es
    mov byte [CapsLockSeen], 1
    jmps Handle
    FirstFn:
    mov ax, $5400
    es
    mov byte [FnSeen], 1
    jmps Handle
    FirstNumLock:
    mov ax, $4500
    es
    mov byte [NumLockSeen], 1
    jmps Handle
    FirstScrollLock:
    mov ax, $4600
    es
    mov byte [ScrollLockSeen], 1
    jmps Handle
    Restart:
    jmp ShowKeyboard
    TakeBreak:
    es
    mov byte [BreakHit], 0
    es
    cmp byte [TestMode], 0              ; <TestMode>: in the tests Fn and Break end it
    jne End
    call StopTune
    jmp NextKey
    End:
    call StopTune
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    mov byte [ShiftState], 0            ; no shift key is down any more
    mov byte [ShiftKeysDown], 0
    pop ds
    es
    mov cx, [OldBreakSegment]
    es
    mov bx, [OldBreakVector]
    push ds
    sub ax, ax
    mov ds, ax
    mov [BreakVector], bx
    mov [BreakVector+2], cx
    pop ds
    mov cx, $4000
    Wait:
    loop Wait
    ret
.endproc

;; Does what a key says, and moves the man to it if it is the first time. The function keys play tunes and change the
;; colors. F7 does all of the keys at once. When all are done, F8 lets the arrow keys move the man.
;; In: AX = the key as <KeyboardServices> gives it
.proc HandleKey
    push ax
    mov cx, ax
    cmp ch, 59                          ; F1
    jne CheckF2
    jmp F1
    CheckF2:
    cmp ch, 60                          ; F2
    jne CheckF3
    jmp F2
    CheckF3:
    cmp ch, 61                          ; F3
    jne CheckF4
    jmp F3
    CheckF4:
    cmp ch, 62                          ; F4
    jne CheckF5
    jmp F4
    CheckF5:
    cmp ch, 63                          ; F5
    jne CheckF6
    jmp F5
    CheckF6:
    cmp ch, 64                          ; F6
    jne CheckF7
    jmp F6
    CheckF7:
    cmp ch, 65                          ; F7
    jne CheckF8
    jmp F7
    CheckF8:
    cmp ch, 66                          ; F8
    jne CheckF10
    jmp F8
    CheckF10:
    cmp ch, 68                          ; F10
    jne CheckInsert
    jmp F10
    CheckInsert:
    cmp ch, 82                          ; Ins
    jne CheckDelete
    jmp CheckEnter
    CheckDelete:
    cmp ch, 83                          ; Del
    jne CheckUp
    jmp CheckEnter
    CheckUp:
    cmp ch, 72                          ; up
    jne CheckDown
    jmp Up
    CheckDown:
    cmp ch, 80                          ; down
    jne CheckShiftF2
    jmp Down
    CheckShiftF2:
    cmp ch, 85                          ; Shift and F2
    jne CheckShiftF3
    jmp ShiftF2
    CheckShiftF3:
    cmp ch, 86                          ; Shift and F3
    jne CheckShiftF4
    jmp ShiftF3
    CheckShiftF4:
    cmp ch, 87                          ; Shift and F4
    jne CheckCtrlF1
    jmp ShiftF4
    CheckCtrlF1:
    cmp ch, 94                          ; Ctrl and F1
    je CtrlF1
    cmp ch, 104                         ; Alt and F1
    je AltF1
    cmp ch, 112                         ; Alt and F9
    jne CheckShiftF9
    jmp AltF9
    CheckShiftF9:
    cmp ch, 92                          ; Shift and F9
    jne OtherKey
    jmp ShiftF9
    OtherKey:
    jmp CheckEnter
    F1:
    mov bx, FirstTune-ROM_BASE
    Play:
    call PlayTune
    jmp KeyDone
    F2:
    mov bx, SecondTune-ROM_BASE
    jmps Play
    CtrlF1:
    mov bx, SecondTune-ROM_BASE
    jmps Play
    AltF1:
    mov bl, 1
    mov ah, 11
    mov bh, 0
    int $10
    es
    cmp byte [Letter6], 0
    jne LastSecret
    ToKeyDone:
    jmp KeyDone

    ; The last step of the secret: Alt and F1 with a line that begins with "jr". The man falls through nine
    ; backgrounds.
    LastSecret:
    mov bx, TypedLine
    es
    mov ax, [bx]
    cmp ax, 'r'*256 + 'j'
    jne ToKeyDone
    push dx
    mov bh, 0
    mov ah, 3
    int $10
    push dx
    mov dx, $0C19
    mov ah, 2
    mov bh, 0
    int $10
    mov al, 'j'
    es
    mov byte [AllDone], 0
    call PrintOnBoth
    mov dx, $0C1B
    mov ah, 2
    mov bh, 0
    int $10
    mov al, 'r'
    call PrintOnBoth
    es
    mov byte [AllDone], 1
    pop dx
    mov ah, 2
    mov bh, 0
    int $10
    pop dx
    mov bx, FirstTune-ROM_BASE
    call PlayTune
    mov cx, 9
    mov dx, 0
    NextFall:
    push cx
    push dx
    mov cx, 40
    call WalkDown
    pop dx
    add dx, 4
    pop cx
    push dx
    mov ah, 11
    mov bx, cx
    int $10
    pop dx
    loop NextFall
    mov ah, 1
    int $16
    je EndSecret

    ; If the key that came meanwhile is a capital T, it waits for another one before the end.
    mov ah, 0
    int $16
    cmp al, 'T'
    jne EndSecret
    mov ah, 0
    int $16
    EndSecret:
    jmps Leave
    nop
    AltF9:
    es
    cmp byte [ManWalks], 1
    je CheckP
    jmp KeyDone

    ; The fifth step of the secret: Alt and F9 with a line that begins with P.
    CheckP:
    es
    cmp byte [Letter4], 0
    je PlayF2Tune
    mov bx, TypedLine
    es
    mov al, [bx]
    cmp al, 'P'
    jne PlayF2Tune
    push dx
    mov bh, 0
    mov ah, 3
    int $10
    push dx
    mov dx, $0C15
    mov ah, 2
    mov bh, 0
    int $10
    mov al, 'P'
    es
    mov byte [AllDone], 0
    call PrintOnBoth
    es
    mov byte [AllDone], 1
    pop dx
    mov ah, 2
    mov bh, 0
    int $10
    pop dx
    es
    mov byte [Letter5], 1
    PlayF2Tune:
    mov bx, SecondTune-ROM_BASE
    jmp Play
    ShiftF9:
    es
    cmp byte [TestMode], 0
    jne Silence
    Leave:
    es
    mov byte [Ending], 2
    jmp KeyDone
    Silence:
    call StopTune
    jmp KeyDone
    F3:
    mov bl, 0                           ; the palette of green, red and brown
    jmps SetPalette
    nop
    F4:
    mov bl, 1                           ; the palette of cyan, magenta and white
    SetPalette:
    mov ah, 11
    mov bh, 1
    int $10
    jmp KeyDone
    F6:
    mov bl, 14                          ; yellow
    jmps SetBackground
    nop
    F5:
    mov bl, 0                           ; black
    jmps SetBackground
    nop
    ShiftF2:
    mov bl, 3                           ; cyan
    jmps SetBackground
    nop
    ShiftF3:
    es
    cmp byte [ManWalks], 1
    jne Nothing

    ; The sixth step of the secret: Shift and F3 with a line that begins with C, while a tune plays and the arrow keys
    ; move the man.
    push es
    mov ax, MUSIC_DATA
    mov es, ax
    es
    mov al, [MusicState]
    pop es
    cmp al, 0
    je Nothing
    es
    cmp byte [Letter5], 0
    je RedBackground
    mov bx, TypedLine
    es
    mov al, [bx]
    cmp al, 'C'
    jne RedBackground
    es
    mov byte [Letter6], 1
    mov ah, 2
    mov dx, $0C17
    mov bh, 0
    int $10
    mov al, 'C'
    call PrintOnBoth
    jmp StartLine
    RedBackground:
    mov bl, 4                           ; red
    jmps SetBackground
    nop
    ShiftF4:
    mov bl, 7                           ; light gray
    jmps SetBackground
    nop
    SetBackground:
    mov ah, 11
    mov bh, 0
    int $10
    jmp KeyDone
    F7:
    es
    cmp byte [PcKeyboard], 0
    jne Nothing                         ; not with 83 keys
    call DoAllKeys
    es
    mov byte [AllDone], 1               ; all are done
    es
    mov byte [ManAway], 0
    pop ax
    ret
    Nothing:
    jmp KeyDone
    F8:
    es
    cmp byte [AllDone], 0
    jne SwitchWalk
    jmp KeyDone
    SwitchWalk:
    es
    cmp byte [ManWalks], 0
    je StartWalk
    es
    mov byte [ManWalks], 0

    ; From where the man is, back to the top and down to his place.
    push dx
    es
    mov dx, [ManPlace]
    call RestoreBackground
    mov dx, $0411
    mov cx, 12
    call WalkDown
    es
    mov [ManPlace], dx
    pop dx
    jmp KeyDone
    StartWalk:
    es
    mov byte [ManWalks], 1
    jmp KeyDone
    F10:
    es
    cmp byte [ManWalks], 0
    je RepeatLine
    jmp KeyDone

    ; The line that Enter has read shows again, and the mark goes to its start.
    RepeatLine:
    mov ah, 3
    mov bh, 0
    int $10
    inc dh
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    mov ah, 2
    mov bh, 0
    mov dx, 3
    int $10
    mov cx, 35
    mov bx, TypedLine
    NextCharacter:
    es
    mov al, [bx]
    call PrintOnBoth
    inc bx
    inc dl
    loop NextCharacter

    ; The third step of the secret: F10 with a line that begins with M, while a tune plays.
    es
    cmp byte [Letter2], 0
    je ToStartOfLine
    push es
    mov ax, MUSIC_DATA
    mov es, ax
    es
    mov al, [MusicState]
    pop es
    cmp al, 0
    je ToStartOfLine
    mov bx, TypedLine
    es
    mov al, [bx]
    cmp al, 'M'
    jne ToStartOfLine
    es
    mov byte [Letter3], 1
    mov ah, 2
    mov dx, $0C11
    mov bh, 0
    int $10
    mov al, 'M'
    call PrintOnBoth
    ToStartOfLine:
    jmp StartLine
    Up:
    es
    cmp byte [ManWalks], 0
    je CheckEnter
    push dx
    es
    mov dx, [ManPlace]
    call MoveMan
    es
    mov [ManPlace], dx
    pop dx
    jmp KeyDone
    Down:
    es
    cmp byte [ManWalks], 0
    je CheckEnter
    push dx
    es
    mov dx, [ManPlace]
    call MoveMan
    es
    mov [ManPlace], dx
    pop dx
    jmp KeyDone
    CheckEnter:
    cmp ch, 28                          ; Enter
    jne CheckBackspace
    es
    cmp byte [ManWalks], 0
    je Enter
    jmp KeyDone

    ; Reads the line from the picture into <TypedLine>. A blank is read as 0, the first character that looks like it.
    Enter:
    mov ah, 3
    mov bh, 0
    int $10
    inc dh
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    mov cx, 35
    mov ah, 2
    mov bh, 0
    mov dx, 3
    int $10
    mov bx, TypedLine
    NextRead:
    mov ah, 8
    int $10
    es
    mov [bx], al
    mov al, ' '
    call PrintOnBoth
    inc bx
    inc dl
    loop NextRead

    ; The first step of the secret: a line that begins with I.
    es
    cmp byte [SecretBegun], $B3
    jne StartLine
    mov bx, TypedLine
    es
    mov al, [bx]
    cmp al, 'I'
    jne StartLine
    es
    mov byte [Letter1], 1
    mov ah, 2
    mov dx, $0C0D
    mov bh, 0
    int $10
    mov al, 'I'
    call PrintOnBoth
    StartLine:
    mov ah, 2
    mov dx, 3
    mov bh, 0
    int $10
    call MoveMark
    jmp KeyDone
    CheckBackspace:
    cmp ch, 14                          ; Backspace
    jne CheckLeft
    es
    cmp byte [ManWalks], 0
    jne ToKeyDoneToo
    mov ah, 3
    mov bh, 0
    int $10
    cmp dl, 3
    jg Backspace
    ToKeyDoneToo:
    jmp KeyDone
    Backspace:
    inc dh
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    dec dh
    cmp dl, 3
    je Erase
    dec dl
    Erase:
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    mov ah, 2
    mov bh, 0
    int $10
    call MoveMark
    jmp KeyDone
    CheckLeft:
    cmp ch, 75                          ; left
    jne CheckRight
    es
    cmp byte [ManWalks], 0
    je CursorLeft
    push dx
    es
    mov dx, [ManPlace]
    call MoveMan
    es
    mov [ManPlace], dx
    pop dx
    jmp KeyDone
    CursorLeft:
    mov ah, 3
    mov bh, 0
    int $10
    inc dh
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    cmp dl, 3
    je DrawMark
    dec dl
    DrawMark:
    mov ah, 2
    mov bh, 0
    int $10
    mov al, 22                          ; a thick line, the mark
    call PrintOnBoth
    dec dh
    mov ah, 2
    mov bh, 0
    int $10
    jmps KeyDone
    nop
    CheckRight:
    cmp ch, 77                          ; right
    jne Type
    es
    cmp byte [ManWalks], 0
    je CursorRight
    push dx
    es
    mov dx, [ManPlace]
    call MoveMan
    es
    mov [ManPlace], dx
    pop dx
    jmps KeyDone
    nop
    CursorRight:
    mov ah, 3
    mov bh, 0
    int $10
    cmp dl, 35
    je AtEnd
    inc dh
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    inc dl
    mov al, 22                          ; a thick line, the mark
    call PrintOnBoth
    dec dh
    mov ah, 2
    mov bh, 0
    int $10
    AtEnd:
    jmps KeyDone
    Type:
    es
    cmp byte [ManWalks], 0
    jne KeyDone
    cmp cl, 0
    je KeyDone
    cmp dl, 35
    je KeyDone
    cmp cx, 13
    je KeyDone
    cmp cx, 10
    je KeyDone
    cmp cx, 8
    je KeyDone
    mov al, cl                          ; the typed character
    call PrintOnBoth
    call MoveMark

    ; The key's place is in <KeyPlaces>, until its first time.
    KeyDone:
    mov bx, KeyPlaces
    pop ax
    test ah, $80
    je IsKey
    jmp LookForKey
    IsKey:
    cmp ah, 84
    jle FindKey
    jmp LookForKey
    FindKey:
    mov al, ah
    mov ah, 0
    shl ax, 1
    add ax, bx
    mov bx, ax
    es
    mov ax, [bx]
    cmp ax, 0
    jne NewKey
    jmp LookForKey
    NewKey:
    es
    mov word [bx], 0
    push dx
    push ax

    ; The man goes from his place up to the top.
    es
    mov dx, [ManPlace]
    es
    cmp byte [ManAway], 0
    jne CheckEsc
    call RestoreBackground
    call ClimbUp

    ; Three keys change the background: Fn, Esc and Alt.
    CheckEsc:
    pop ax
    push ax
    cmp ax, $1B02                       ; Esc
    jne CheckFn
    jmps EscKey
    nop
    CheckFn:
    cmp ax, $1B20                       ; Fn
    je FnKey
    cmp ax, $2709                       ; Alt
    je AltKey
    jmps GoToKey
    nop
    FnKey:
    mov ah, 11
    mov bh, 0
    mov bl, 2                           ; green
    int $10
    mov ah, 11
    mov bh, 1
    mov bl, 1
    int $10
    jmps GoToKey
    nop
    EscKey:
    mov ah, 11
    mov bh, 0
    mov bl, 4                           ; red
    int $10
    mov ah, 11
    mov bh, 1
    mov bl, 1
    int $10
    jmps GoToKey
    nop
    AltKey:
    mov ah, 11
    mov bh, 0
    mov bl, 1                           ; blue
    int $10
    mov ah, 11
    mov bh, 1
    mov bl, 0
    int $10
    GoToKey:
    pop ax
    call JumpToKey
    mov cx, $4000
    Wait:
    loop Wait
    mov al, 9
    out BoardControl, al                ; the speaker off
    mov ah, 11
    mov bh, 0
    mov bl, 0
    int $10
    mov ah, 11
    mov bh, 1
    mov bl, 0
    int $10
    es
    mov byte [ManAway], 1
    pop dx
    call CheckAllDone
    es
    cmp byte [AllDone], 1
    je GoHome

    ; A key that came meanwhile is next, and the man stays up there.
    LookForKey:
    mov ah, 1
    int $16
    je GoHome
    mov ah, 0
    int $16
    cmp ah, 65
    je LookForKey
    cmp ax, $240A                       ; Ctrl and J
    jne NotCtrlJ
    jmps LookForKey
    NotCtrlJ:
    cmp ax, $320D                       ; Ctrl and M
    jne NotCtrlM
    jmps LookForKey
    NotCtrlM:
    cmp ax, $2308                       ; Ctrl and H
    jne NotCtrlH
    jmps LookForKey
    NotCtrlH:
    cmp ax, $2207                       ; Ctrl and G
    jne NotCtrlG
    jmps LookForKey
    NotCtrlG:
    cmp ah, 93                          ; Shift and F10
    jne Next
    es
    mov byte [Ending], 1
    Next:
    jmp HandleKey
    GoHome:
    es
    cmp byte [ManAway], 0
    je Done
    push dx
    mov dx, $0411
    mov cx, 12
    call WalkDown
    es
    mov [ManPlace], dx
    pop dx
    es
    mov byte [ManAway], 0
    Done:
    ret
.endproc

;; Finds whether all of the keys have been pressed.
;; Out: AllDone = 1 if they have, CX = the first scan code that hasn't, or 84
;; Keeps: DX
.proc CheckAllDone
    push dx
    mov cx, 1
    NextKey:
    mov al, cl
    mov ah, 0
    mov bx, KeyPlaces
    shl ax, 1
    add ax, bx
    mov bx, ax
    es
    mov dx, [bx]
    cmp dh, 0
    jne Done
    cmp cx, 84
    je All
    inc cx
    jmps NextKey
    All:
    es
    mov byte [AllDone], 1
    Done:
    pop dx
    ret
.endproc

;; Moves the mark below the typed line to the cursor, and to the line's start after its end.
;; Keeps: SI, DI, BP, DS, ES
.proc MoveMark
    mov ah, 3
    mov bh, 0
    int $10
    inc dh
    dec dl
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    cmp dl, 37
    jne DrawMark
    mov dl, 2
    DrawMark:
    inc dl
    mov ah, 2
    mov bh, 0
    int $10
    mov al, 22                          ; a thick line, the mark
    call PrintOnBoth
    dec dh
    mov ah, 2
    mov bh, 0
    int $10
    ret
.endproc

;; The interrupt of Fn and Break in the Adventure.
;; Out: BreakHit = $FF
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc BreakHandler
    push es
    mov ax, ADVENTURE_DATA
    mov es, ax
    es
    mov byte [BreakHit], $FF
    pop es
    iret
.endproc

;; Has the tune stop at the next tick.
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc StopTune
    push es
    mov ax, MUSIC_DATA
    mov es, ax
    es
    cmp byte [MusicState], 0
    je Done
    es
    mov byte [MusicState], 2
    Done:
    pop es
    ret
.endproc

;; Where each of the PCjr's keys is in the picture, by the PC's scan code: the row in the high byte, and the column. It
;; is 0 for a scan code that no key has.
KeyPlaces62:
    .word 0, $1B02, $1B04, $1B06, $1B08, $1B0A, $1B0C, $1B0E
    .word $1B10, $1B12, $1B14, $1B16, $1B18, $1B1A, $1B1C, $1E02
    .word $1E05, $1E07, $1E09, $1E0B, $1E0D, $1E0F, $1E11, $1E13
    .word $1E15, $1E17, $1E19, $1E1B, $1E1D, $2102, $2106, $2108
    .word $210A, $210C, $210E, $2110, $2112, $2114, $2116, $2118
    .word $211A, 0, $2404, 0, $2407, $2409, $240B, $240D
    .word $240F, $2411, $2413, $2415, $2417, $2419, $241B, 0
    .word $2709, $2711, $2718, 0, 0, 0, 0, 0
    .word 0, 0, 0, 0, 0, 0, 0, 0
    .word $2120, 0, 0, $241F, 0, $2421, 0, 0
    .word $2720, 0, $271A, $271C, $1B20, 0

;; The same for the PC's keyboard.
KeyPlaces83:
    .word 0, $1B0A, $1B0B, $1B0C, $1B0D, $1B0E, $1B0F, $1B10
    .word $1B11, $1B12, $1B13, $1B14, $1B15, $1B16, $1B18, $1D0A
    .word $1D0B, $1D0C, $1D0D, $1D0E, $1D0F, $1D10, $1D11, $1D12
    .word $1D13, $1D14, $1D15, $1D16, $1D18, $1F0A, $1F0C, $1F0D
    .word $1F0E, $1F0F, $1F10, $1F11, $1F12, $1F13, $1F14, $1F15
    .word $1F16, $1F17, $210A, $210B, $210C, $210D, $210E, $210F
    .word $2110, $2111, $2112, $2113, $2114, $2115, $2117, $2118
    .word $230B, $2311, $2317, $1B07, $1B08, $1D07, $1D08, $1F07
    .word $1F08, $2107, $2108, $2307, $2308, $1B1A, $1B1C, $1D19
    .word $1D1A, $1D1B, $1D1C, $1F19, $1F1A, $1F1B, $1F1C, $2119
    .word $211A, $211B, $2319, $231B, 0, 0
    .res 12

;; Takes the man from the top down to a key, with the falling tune, and back up with the rising one. The key's block is
;; filled then.
;; In: AX = the key's place
.proc JumpToKey
    cmp ax, $2311                       ; the space bar of 83 keys
    je SpaceBar
    cmp ax, $2711                       ; the space bar of 62 keys
    jne Other
    SpaceBar:
    call RollSpaceBar
    jmps Silence
    nop
    Other:
    mov bx, DropTune-ROM_BASE
    call PlayTune
    push ax
    mov dh, 4
    mov dl, al
    call BuildManWithKey
    NextRow:
    add dh, 1
    call SaveBackground
    mov bp, ManWithKey
    push ds
    push es
    push es
    pop ds
    call DrawMan
    pop es
    pop ds
    pop ax
    cmp ah, dh
    je Arrived
    push ax
    call RestoreBackground
    jmps NextRow
    Arrived:
    push ax
    call RestoreBackground
    call StopTune
    call SaveBackground
    pop ax

    ; The key's block goes into what is behind the man in both pictures.
    mov bx, Behind1
    call FillBlock
    mov bx, Behind2
    call FillBlock
    es
    cmp byte [PcKeyboard], 0
    jne GoBack

    ; Backspace, Tab, Ctrl and both Shifts are wider, and Enter is higher.
    cmp ax, $1B1C                       ; Backspace
    je WideKey
    cmp ax, $1E02                       ; Tab
    je WideKey
    cmp ax, $2102                       ; Ctrl
    je WideKey
    cmp ax, $2404                       ; the left Shift
    je WideKey
    cmp ax, $241B                       ; the right Shift
    jne CheckTall
    WideKey:
    call FillWide
    jmps GoBack
    nop
    CheckTall:
    cmp ax, $1E1D                       ; Enter
    jne GoBack
    call FillEnter
    GoBack:
    call RestoreBackground
    mov bx, RiseTune-ROM_BASE
    call PlayTune
    call ClimbUp
    Silence:
    call StopTune
    ret
.endproc

;; Has the man walk along the space bar, which fills behind him.
.proc RollSpaceBar
    es
    cmp byte [PcKeyboard], 0
    je Keys62
    mov dx, $2300
    jmps NextStep
    nop
    Keys62:
    mov dx, $2700
    NextStep:
    add dl, 1
    call SaveBackground
    es
    cmp byte [StepRight], 0
    je SecondStep
    es
    mov byte [StepRight], 0
    mov bp, ManRight1
    call DrawMan
    mov bx, 5
    mov cx, 128
    call MakeSound
    jmps HaveStep
    SecondStep:
    es
    mov byte [StepRight], 1
    mov bp, ManRight2
    call DrawMan
    mov bx, 2
    mov cx, 128
    call MakeSound
    HaveStep:
    mov cx, $1800
    Wait:
    loop Wait
    call RestoreBackground
    call FillBehind
    cmp dl, 35
    jne NextStep
    ret
.endproc

;; Makes the picture of the man with a key's block in front of him.
.proc BuildManWithKey
    push ds
    push es
    pop ds
    mov di, ManWithKey
    mov si, Man
    mov cx, 320
    rep
    movsb
    pop ds
    mov bx, ManWithKey
    call FillBlock
    ret
.endproc

;; Takes the man up to the top.
;; In: DX = his place
;; Out: DX = his place
.proc ClimbUp
    sub dh, 1
    call SaveBackground
    mov bp, Man
    call DrawMan
    call RestoreBackground
    cmp dh, 4
    jne ClimbUp
    ret
.endproc

;; Fills a key's block in what is kept from behind the man, or in the man's picture.
;; In: ES:BX = the picture, of 40 by 32 dots, AX = the key's place, for the widths of the PC's keys
;; Keeps: AX, DX, SI, DI, BP, DS, ES
.proc FillBlock
    push dx
    add bx, 184                         ; 18 lines down, and 16 dots to the right
    mov cx, 5                           ; five lines of eight dots
    mov dx, $FFFF
    es
    cmp byte [PcKeyboard], 0
    je NextLine
    mov cx, 3
    mov dx, $00FF
    cmp ah, 29
    je RightHalf
    cmp ah, 33
    jne CheckLeft
    RightHalf:
    mov dx, $FF00
    CheckLeft:
    cmp al, 9
    jge CheckRight
    cmp ah, 29
    je LeftHalf
    cmp ah, 33
    jne CheckRight
    LeftHalf:
    mov dx, $00FF
    CheckRight:
    cmp ax, $1D18                       ; Enter
    je RightHalfToo
    cmp ah, 31
    jne CheckTall
    cmp al, 24
    jl CheckTall
    RightHalfToo:
    mov dx, $FF00
    CheckTall:
    cmp ax, $1D18                       ; Enter
    je Tall
    cmp ax, $1F1C                       ; the plus key
    jne CheckKeypad
    Tall:
    mov cx, 8
    CheckKeypad:
    cmp al, 23
    jl CheckTab
    cmp ah, 27
    je Whole
    cmp ah, 35
    je Whole
    cmp ax, $2117                       ; the right Shift
    je Whole
    CheckTab:
    cmp ax, $230B                       ; Alt
    je Whole
    cmp al, 10
    jne NextLine
    cmp ah, 29
    jl NextLine
    Whole:
    mov dx, $FFFF
    NextLine:
    push cx
    mov cx, 1
    push bx
    NextWord:
    es
    mov [bx], dx
    inc bx
    inc bx
    loop NextWord
    pop bx
    add bx, 10
    pop cx
    loop NextLine
    pop dx
    ret
.endproc

;; Fills the space bar where the man has just been, and once that has its length clears its other end, so that it comes
;; along behind him.
;; In: DL = his column, DH = his row
.proc FillBehind
    push dx
    cmp dl, 2
    jge CheckStart
    jmp Return
    CheckStart:
    es
    cmp byte [PcKeyboard], 0
    je Start62
    cmp dl, 9
    jg CheckEnd
    jmps FillBoth
    nop
    Start62:
    cmp dl, 12
    jg CheckEnd
    FillBoth:
    dec dl
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    jmp Return
    CheckEnd:
    es
    cmp byte [PcKeyboard], 0
    je End62
    cmp dl, 23
    jle InBar
    jmps PastEnd
    nop
    End62:
    cmp dl, 24
    jle InBar
    PastEnd:
    es
    cmp byte [PcKeyboard], 0
    je Past62
    cmp dl, 24
    je LastBlock
    jmp Return
    Past62:
    cmp dl, 25
    je LastBlock
    jmp Return
    LastBlock:
    dec dl
    jmps FillBoth
    InBar:
    push dx
    es
    cmp byte [PcKeyboard], 0
    je Keys62
    sub dl, 10
    jmps Clear
    nop
    Keys62:
    sub dl, 13
    Clear:
    es
    mov byte [ClearBlock], 1
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    es
    mov byte [ClearBlock], 0
    es
    cmp byte [PcKeyboard], 0
    je CheckLogo62
    cmp dl, 8
    jne CheckKeys
    jmps MendFrame
    nop
    CheckLogo62:
    cmp dl, 3
    jne CheckKeys
    MendFrame:
    call DrawFrame
    CheckKeys:
    es
    cmp byte [PcKeyboard], 0
    je CheckLast62
    cmp dl, 9
    jne CheckNext
    es
    cmp word [KeyPlaces+2*67], 0        ; F9
    jne Finish
    es
    mov byte [HalfBlock], 1
    jmps PutBack
    nop
    CheckNext:
    cmp dl, 10
    jne CheckLast
    es
    cmp word [KeyPlaces+2*68], 0        ; F10
    jne Finish
    es
    mov byte [HalfBlock], 1
    jmps PutBack
    nop
    CheckLast:
    cmp dl, 13
    jne Finish
    jmps CheckAlt
    nop
    CheckLast62:
    cmp dl, 11
    jne Finish
    CheckAlt:
    es
    cmp word [KeyPlaces+2*56], 0        ; Alt
    jne Finish
    PutBack:
    es
    mov byte [NarrowBlock], 1
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    es
    mov byte [NarrowBlock], 0
    es
    mov byte [HalfBlock], 0
    Finish:
    pop dx
    jmp FillBoth
    Return:
    pop dx
    ret
.endproc

;; Fills or clears a key's block in one of the pictures.
;; In: BX = the picture's segment, DH = the row, DL = the column
;; Keeps: DX, SI, DI, BP, DS, ES
.proc FillAt
    push ds
    push dx
    push bx
    mov ax, 0
    mov al, dh
    push dx
    mul word [BytesInRow-ROM_BASE]
    pop dx
    shl dl, 1
    mov dh, 0
    add ax, dx
    mov bx, ax
    add bx, $02D0                       ; 18 lines down
    pop ds
    es
    cmp byte [PcKeyboard], 0
    je Five
    mov cx, 3
    jmps NextLine
    nop
    Five:
    mov cx, 5
    NextLine:
    push cx
    test cx, 1
    jne HaveLine
    mov ax, ds
    add ax, $0200
    mov ds, ax
    HaveLine:
    es
    cmp byte [NarrowBlock], 0
    je TwoWords
    mov cx, 1
    jmps HaveWidth
    TwoWords:
    mov cx, 2
    HaveWidth:
    es
    cmp byte [ClearBlock], 0
    je Fill
    push bx
    NextClear:
    mov word [bx], 0
    inc bx
    inc bx
    loop NextClear
    pop bx
    jmps AfterLine
    Fill:
    push bx
    NextFill:
    es
    cmp byte [HalfBlock], 0
    je WholeWord
    mov word [bx], $00FF
    jmps AfterWord
    WholeWord:
    mov word [bx], $FFFF
    AfterWord:
    inc bx
    inc bx
    loop NextFill
    pop bx
    AfterLine:
    pop cx
    push cx
    test cx, 1
    jne LineDone
    mov ax, ds
    sub ax, $0200
    mov ds, ax
    add bx, 80
    LineDone:
    pop cx
    loop NextLine
    pop dx
    pop ds
    ret
.endproc

;; Draws the frame around the keyboard in both pictures.
.proc DrawFrame
    push ds
    mov ax, SECOND_PICTURE
    mov ds, ax
    es
    cmp byte [PcKeyboard], 0
    je Left62
    mov bx, $12CF
    jmps DrawLeft
    Left62:
    mov bx, $1185
    DrawLeft:
    call DrawDownwards
    es
    cmp byte [PcKeyboard], 0
    je Right62
    mov bx, $12FF
    jmps DrawRight
    Right62:
    mov bx, $11CB
    DrawRight:
    call DrawDownwards
    mov ax, FIRST_PICTURE
    mov ds, ax
    es
    cmp byte [PcKeyboard], 0
    je SecondLeft62
    mov bx, $12CF
    jmps SecondLeft
    SecondLeft62:
    mov bx, $1185
    SecondLeft:
    call DrawDownwards
    es
    cmp byte [PcKeyboard], 0
    je SecondRight62
    mov bx, $12FF
    jmps SecondRight
    SecondRight62:
    mov bx, $11CB
    SecondRight:
    call DrawDownwards
    mov ax, SECOND_PICTURE
    mov ds, ax
    es
    cmp byte [PcKeyboard], 0
    je Top62
    mov bx, $12D0
    jmps DrawTop
    Top62:
    mov bx, $1186
    DrawTop:
    call DrawAcross
    es
    cmp byte [PcKeyboard], 0
    je Bottom62
    mov bx, $19B0
    jmps DrawBottom
    Bottom62:
    mov bx, $1E06
    DrawBottom:
    call DrawAcross
    mov ax, FIRST_PICTURE
    mov ds, ax
    es
    cmp byte [PcKeyboard], 0
    je SecondTop62
    mov bx, $12D0
    jmps SecondTop
    SecondTop62:
    mov bx, $1186
    SecondTop:
    call DrawAcross
    es
    cmp byte [PcKeyboard], 0
    je SecondBottom62
    mov bx, $19B0
    jmps SecondBottom
    SecondBottom62:
    mov bx, $1E06
    SecondBottom:
    call DrawAcross
    pop ds
    ret
.endproc

;; Draws one of the frame's lines across.
;; In: DS:BX = where it starts
.proc DrawAcross
    es
    cmp byte [PcKeyboard], 0
    je Wide
    mov cx, 24
    jmps NextWord
    Wide:
    mov cx, 35
    NextWord:
    mov word [bx], $AAAA
    inc bx
    inc bx
    loop NextWord
    ret
.endproc

;; Draws one of the frame's lines down.
;; In: DS:BX = where it starts, on an even line
.proc DrawDownwards
    es
    cmp byte [PcKeyboard], 0
    je High
    mov cx, 45
    jmps NextLine
    High:
    mov cx, 81
    NextLine:
    push cx
    test cx, 1
    jne HaveLine
    mov ax, ds
    add ax, $0200
    mov ds, ax
    HaveLine:
    pop cx
    mov word [bx], $000A
    test cx, 1
    jne NextOne
    mov ax, ds
    sub ax, $0200
    mov ds, ax
    add bx, 80
    NextOne:
    loop NextLine
    ret
.endproc

;; Fills all of the keys that haven't been pressed, for F7.
;; Keeps: DX
.proc DoAllKeys
    push dx
    mov cx, 1
    NextKey:
    mov al, cl
    mov ah, 0
    mov bx, KeyPlaces
    shl ax, 1
    add ax, bx
    mov bx, ax
    es
    mov dx, [bx]
    es
    mov word [bx], 0
    cmp dh, 0
    jne FillKey
    jmp AfterKey
    FillKey:
    push cx
    cmp cx, 57                          ; the space bar
    jne CheckWide
    es
    mov dx, [ManPlace]
    call RestoreBackground
    call ClimbUp
    call RollSpaceBar
    mov dx, $0011
    mov cx, 14
    call WalkDown
    es
    mov [ManPlace], dx
    jmps CheckEnter
    nop
    CheckWide:
    es
    cmp byte [PcKeyboard], 0
    jne Narrow
    cmp dx, $1B1C                       ; Backspace
    je Wide
    cmp dx, $1E02                       ; Tab
    je Wide
    cmp dx, $2102                       ; Ctrl
    je Wide
    cmp dx, $2404                       ; the left Shift
    je Wide
    cmp dx, $241B                       ; the right Shift
    jne Narrow
    Wide:
    es
    mov byte [NarrowBlock], 0
    jmps Fill
    nop
    Narrow:
    es
    mov byte [NarrowBlock], 1
    Fill:
    add dx, 2
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    es
    mov byte [NarrowBlock], 0
    CheckEnter:
    pop cx
    cmp cx, 28                          ; Enter, which is higher
    jne AfterKey
    es
    cmp byte [PcKeyboard], 0
    jne AfterKey
    push cx
    es
    mov byte [NarrowBlock], 1
    mov dx, $1F1D
    add dx, 2
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    mov dx, $201D
    add dx, 2
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    mov dx, $211C
    es
    mov byte [NarrowBlock], 0
    add dx, 2
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    pop dx
    AfterKey:
    cmp cx, 84
    je Done
    inc cx
    jmp NextKey
    Done:
    pop dx
    ret
.endproc

;; Fills the rest of Enter in what is behind the man, and in the picture.
;; In: AX = its place
;; Keeps: DX
.proc FillEnter
    mov bx, Behind1
    add bx, 50
    call FillBlock
    mov bx, Behind2
    add bx, 50
    call FillBlock
    mov bx, Behind1
    add bx, 100
    call FillBlock
    mov bx, Behind2
    add bx, 100
    call FillBlock
    push dx
    mov dx, $211C
    es
    mov byte [NarrowBlock], 0
    add dx, 2
    mov bx, FIRST_PICTURE
    call FillAt
    mov bx, SECOND_PICTURE
    call FillAt
    pop dx
    ret
.endproc

;; Fills the second half of a wide key in what is behind the man.
;; In: AX = its place
.proc FillWide
    mov bx, Behind1
    inc bx
    inc bx
    call FillBlock
    mov bx, Behind2
    inc bx
    inc bx
    call FillBlock
    ret
    .res 2
.endproc
