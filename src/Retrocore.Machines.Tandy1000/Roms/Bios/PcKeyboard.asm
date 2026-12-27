; retrocore: style=strict

;; The 1000 SX's interrupt 9 for a keyboard that sends the codes of an IBM PC's 83 keys. <KeyboardInterrupt> goes here
;; when <PC_KEYBOARD> is set, which a program must do.

.if VERSION = 2

;; Out: zero = set when the keyboard's buffer has no room, SI = where <KeyBufferTail> would go next
;; Keeps: AX, BX, CX, DX, DI
.proc CheckRoom
    mov si, [KeyBufferTail]
    call AdvanceKeyPointer
    cmp si, [KeyBufferHead]
    ret
.endproc

;; Moves a pointer into the keyboard's buffer on by a key.
;; In: SI = the pointer
;; Out: SI = the next one
;; Keeps: AX, BX, CX, DX, DI
.proc AdvanceKeyPointer
    inc si
    inc si
    cmp si, [KeyBufferEnd]
    jb Return
    mov si, [KeyBufferStart]
    Return:
    ret
.endproc

;; In: SI = one of the tables below, AL = the key's place in it, from 1
;; Out: AL = the table's byte
;; Keeps: BX, CX, DX, SI, DI, DS
.proc FindInTable
    push ds
    push bx
    mov bx, cs
    mov ds, bx
    mov bx, si
    dec al
    xlat
    pop bx
    pop ds
    ret
.endproc

;; Interrupt 9 for a PC's keyboard: a key went down, or up, which bit 7 of its scan code says. Puts what it means into
;; the keyboard's buffer, or changes the shift state. Ctrl, Alt and Del start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
.proc PcKeyboardInterrupt
    call SaveRegisters
    push ax
    cs
    mov ds, [DataSegment-ROM_BASE]

    ; BL is <ShiftState> until the end, and BH <ShiftKeysDown>.
    mov bx, [ShiftState]
    mov dx, KeyboardData
    in al, dx
    cmp al, $FF
    jne FindShiftKey
    jmp Full

    ; Is it one of the seven keys of <PcShiftKeys>? DI: twice its place there.
    FindShiftKey:
    mov ah, al
    and al, $7F
    mov di, cs
    mov es, di
    mov di, PcShiftKeys-ROM_BASE
    mov cx, 7
    cld
    repne
    scasb
    jne NotShiftKey
    sub di, PcShiftKeys+1-ROM_BASE
    shl di, 1

    ; CL and CH: its two bytes of <PcShiftBits>.
    cs
    mov cx, [di+PcShiftBits-ROM_BASE]
    cmp di, $0008
    jae LockKey
    or ah, ah
    js ShiftKeyUp
    or bl, cl
    and bl, ch

    ; A shift key down. Alt begins a new character from the keypad.
    cmp ah, 56
    jne FarDone
    mov byte [KeypadCode], 0
    FarDone:
    jmp Done

    ; When Alt goes up, the character that was typed on the keypad with it is done.
    ShiftKeyUp:
    not cl
    and bl, cl
    cmp al, 56
    jne FarDone
    cmp byte [KeypadCode], 0
    je FarDone
    xor ah, ah
    mov al, [KeypadCode]
    jmp Store

    ; Caps Lock turns over when it goes down, and not again until it came up. The others do at each code, so they also
    ; turn when they repeat.
    LockKey:
    or ah, ah
    js LockKeyUp
    cmp ah, 58
    jne NotCapsLock
    test ch, bh
    jne FarDone
    TurnLock:
    or bh, cl
    xor bl, cl
    jmps FarDone
    NotCapsLock:
    test ch, bl
    je TurnLock

    ; With Ctrl, Num Lock stops the machine until another key, and Scroll Lock is Break.
    cmp ah, 69
    jne Break
    or bh, PAUSED

    ; The picture shows meanwhile.
    mov dx, ColorMode
    mov al, [ModeRegister]
    out dx, al
    call EndKeyboardInterrupt
    mov [ShiftState], bx
    Paused:
    test byte [ShiftKeysDown], PAUSED
    cli
    je Continue
    sti
    jmps Paused
    Continue:
    jmp Return
    LockKeyUp:
    not cl
    and bh, cl
    jmps FarDone

    ; Ins goes up: its bit in <ShiftKeysDown> goes, unless it was the digit 0.
    NotShiftKey:
    cmp al, 82
    jne CheckPause
    or ah, ah
    jns KeyDown
    test bl, NUM_LOCK_ON
    je InsertUpWithoutNumLock
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne InsertUp
    jmps FarDone2
    InsertUpWithoutNumLock:
    test bl, ALT_DOWN+CTRL_DOWN+LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne FarDone2
    InsertUp:
    and bh, <(~INSERT_DOWN)
    FarDone2:
    jmp Done

    ; Break: the buffer is empty but for a 0, after interrupt $1B.
    Break:
    mov ax, [KeyBufferStart]
    mov [KeyBufferHead], ax
    mov [KeyBufferTail], ax
    mov byte [BreakPressed], $80
    int $1B
    xor ax, ax
    jmp Store

    ; While the machine is stopped, the next key down only lets it go on.
    CheckPause:
    test bh, PAUSED
    jne KeyInPause
    or ah, ah
    js FarDone2
    KeyDown:
    cmp ah, 71
    jb MainKey
    jmp PadKey
    KeyInPause:
    cmp ah, $9D
    je CtrlUpInPause
    or ah, ah
    js EndPause
    and bh, <(~PAUSED)
    EndPause:
    call EndKeyboardInterrupt
    jmp Leave
    CtrlUpInPause:
    and bl, <(~CTRL_DOWN)
    jmps EndPause

    ; A key of the main block ends a character that is typed with Alt.
    MainKey:
    mov byte [KeypadCode], 0

    ; Shift and the star key print the screen.
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    je ChooseTable
    cmp al, 55
    jne ChooseTable
    call EndKeyboardInterrupt
    call CheckRoom
    mov [ShiftState], bx
    je PrintScreenDone
    int 5
    PrintScreenDone:
    jmp Return

    ; The table: a later one wins, so Alt goes before Ctrl, and Ctrl before Shift.
    ChooseTable:
    mov si, PcPlainKeys-ROM_BASE
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    je NotShift
    mov si, PcShiftedKeys-ROM_BASE
    NotShift:
    test bl, CTRL_DOWN
    je NotCtrl
    mov si, PcCtrlKeys-ROM_BASE
    NotCtrl:
    test bl, ALT_DOWN
    je Translate
    mov si, PcAltKeys-ROM_BASE

    ; $FF: the key means nothing.
    Translate:
    call FindInTable
    cmp al, $FF
    je Done

    ; Caps Lock changes the letters' case.
    test bl, CAPS_LOCK_ON
    je HaveCharacter
    cmp al, 'A'
    jb HaveCharacter
    cmp al, 'Z'
    ja MaybeLower
    add al, 32
    jmps HaveCharacter
    MaybeLower:
    cmp al, 'a'
    jb HaveCharacter
    cmp al, 'z'
    ja HaveCharacter
    sub al, 32

    ; The function keys have no character, so AH has what the table says and AL is 0. So have the star key with Ctrl,
    ; Tab with Shift, and all keys with Alt but the space bar.
    HaveCharacter:
    cmp ah, 58
    ja ScanCodeOnly
    test bl, CTRL_DOWN
    je NotWithCtrl
    cmp ah, 55
    je ScanCodeOnly
    NotWithCtrl:
    test bl, ALT_DOWN
    je NotWithAlt
    cmp ah, 57
    je Store
    NotWithAlt:
    cmp ah, 15
    jne MaybeAlt
    cmp al, 15
    je ScanCodeOnly
    MaybeAlt:
    test bl, ALT_DOWN
    je Store
    ScanCodeOnly:
    mov ah, al
    xor al, al

    ; It goes into the buffer, or beeps when that is full.
    Store:
    cli
    call CheckRoom
    je Full
    mov si, [KeyBufferTail]
    mov [si], ax
    call AdvanceKeyPointer
    mov [KeyBufferTail], si
    jmps Done
    Full:
    sti
    call Beep
    Done:
    call EndKeyboardInterrupt
    Leave:
    mov [ShiftState], bx
    Return:
    pop ax
    jmp RestoreRegisters

    ; The keypad's keys, from $47 on.
    PadKey:
    test bl, CTRL_DOWN
    je PadWithoutCtrl
    mov si, PcKeypadCtrl-ROM_BASE
    test bl, ALT_DOWN
    je PadTranslate

    ; Ctrl, Alt and Del start the machine again.
    cmp ah, 83
    jne PadTranslate
    mov word [RestartFlag], WARM_START
    jmp Restart
    PadWithoutCtrl:
    test bl, ALT_DOWN
    je PadAlone

    ; With Alt, digits make a character's code, except the keys for minus and plus, and Del.
    cmp al, 74
    je FarDone3
    cmp al, 78
    je FarDone3
    cmp al, 83
    je FarDone3
    mov bp, ax
    xor ax, ax

    ; The code so far, times 10, and the new digit.
    mov al, [KeypadCode]
    shl ax, 1
    mov si, ax
    shl ax, 1
    shl ax, 1
    add ax, si
    xchg ax, bp
    mov si, PcKeypadDigits-ROM_BASE
    sub al, 70
    call FindInTable
    sub al, '0'
    xor ah, ah
    add ax, bp
    mov [KeypadCode], al
    FarDone3:
    jmps Done

    ; Num Lock and Shift take each other back.
    PadAlone:
    test bl, NUM_LOCK_ON
    jne PadNumLock
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne PadDigits
    PadCursor:
    mov si, PcKeypadCursor-ROM_BASE
    cmp al, 82
    jne PadTranslate

    ; Ins turns its bit over.
    or bh, INSERT_DOWN
    xor bl, INSERT_ON
    jmps PadTranslate
    PadNumLock:
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne PadCursor
    PadDigits:
    mov si, PcKeypadDigits-ROM_BASE

    ; All of <PcKeypadDigits> are characters, and so are minus and plus in the other tables. The rest are scan codes.
    PadTranslate:
    sub al, 70
    call FindInTable
    cmp al, $FF
    je FarDone3
    cmp si, PcKeypadDigits-ROM_BASE
    je PadCharacter
    cmp al, '-'
    je PadCharacter
    cmp al, '+'
    je PadCharacter
    jmp ScanCodeOnly
    PadCharacter:
    jmp Store
.endproc

;; The scan codes of Ctrl, the left Shift, the right Shift, Alt, Caps Lock, Num Lock and Scroll Lock.
PcShiftKeys:
    .byte $1D, $2A, $36, $38, $3A, $45, $46

;; For each of <PcShiftKeys> a bit of <ShiftState>, and what else counts: for the first four, which bits stay when the
;; key goes down; for Caps Lock, the bit of <ShiftKeysDown> that it has while it is down; and for the other two, the key
;; that makes them mean something else.
PcShiftBits:
    .byte CTRL_DOWN, <(~(LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN))
    .byte LEFT_SHIFT_DOWN, $FF
    .byte RIGHT_SHIFT_DOWN, $FF
    .byte ALT_DOWN, <(~(LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN))
    .byte CAPS_LOCK_ON, CAPS_LOCK_DOWN
    .byte NUM_LOCK_ON, CTRL_DOWN
    .byte SCROLL_LOCK_ON, CTRL_DOWN

;; The characters of the keys 1 to 70, and for the function keys the scan codes. $FE is a key that is dealt with
;; elsewhere, and $FF one that means nothing.
PcPlainKeys:
    .byte $1B, "1234567890-=", $08, $09, "qwertyuiop[]", $0D, $FE, "asdfghjkl;", $27
    .byte '`', $FE, "\zxcvbnm,./", $FE, '*', $FE, ' ', $FE, ";<=>?@ABCD", $FE, $FE

;; The same with Shift.
PcShiftedKeys:
    .byte $1B, "!@#$%^&*()_+", $08, $0F, "QWERTYUIOP{}", $0D, $FF, "ASDFGHJKL:", '"', '~'
    .byte $FF, "|ZXCVBNM<>?", $FF, $FE, $FF, ' ', $FF, "TUVWXYZ[\]", $FF, $FF

;; The same with Ctrl.
PcCtrlKeys:
    .byte $1B, $FF, $00, $FF, $FF, $FF, $1E, $FF, $FF, $FF, $FF, $1F, $FF, $7F
    .byte $FF, $11, $17, $05, $12, $14, $19, $15, $09, $0F, $10, $1B, $1D, $0A
    .byte $FF, $01, $13, $04, $06, $07, $08, $0A, $0B, $0C, $FF, $FF, $FF, $FF
    .byte $1C, $1A, $18, $03, $16, $02, $0E, $0D, $FF, $FF, $FF, $FF, $72, $FF
    .byte $20, $FF, $5E, $5F, $60, $61, $62, $63, $64, $65, $66, $67, $FE, $FE

;; The scan codes of the keys 1 to 70 with Alt.
PcAltKeys:
    .byte $FF, $78, $79, $7A, $7B, $7C, $7D, $7E, $7F, $80, $81, $82, $83, $FF
    .byte $FF, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $FF, $FF, $FF
    .byte $FF, $1E, $1F, $20, $21, $22, $23, $24, $25, $26, $FF, $FF, $FF, $FF
    .byte $FF, $2C, $2D, $2E, $2F, $30, $31, $32, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $20, $FF, $68, $69, $6A, $6B, $6C, $6D, $6E, $6F, $70, $71, $FF, $FF

;; The characters of the keypad's keys, 71 to 83.
PcKeypadDigits:
    .byte "789-456+1230."

;; The scan codes of the keypad's keys as cursor keys.
PcKeypadCursor:
    .byte $47, $48, $49, $2D, $4B, $FF, $4D, $2B, $4F, $50, $51, $52, $53

;; The same with Ctrl.
PcKeypadCtrl:
    .byte $77, $FF, $84, $FF, $73, $FF, $74, $FF, $75, $FF, $76, $FF, $FE
    .byte $FE, $FE, $FE, $FF, $FE, $FE, $FE, $FF, $FE, $FF, $FE, $FE, $FE, $FF, $FF, $FF
    .res $FE000-*, $FF
.endif

;; The values of the 6845's registers 0 to 15 for each kind of mode, which <ModeTableVector> has at first. In text modes
;; 0 to 3 a character has nine lines, for Tandy's monitors, and on the monochrome display 14. F12 at the start chooses
;; <TelevisionModeTable>, and in version 2 also F2.
ModeTable:
.if VERSION = 2
    ; 40 columns.
    .byte $38, $28, $2D, $08, $1C, $01, $19, $1A, $02, $08, $06, $07, $00, $00, $00, $00

    ; 80 columns.
    .byte $71, $50, $59, $10, $1C, $01, $19, $1A, $02, $08, $06, $07, $00, $00, $00, $00

    ; Graphics with two banks.
    .byte $38, $28, $2D, $08, $7F, $06, $64, $70, $02, $01, $06, $07, $00, $00, $00, $00

    ; The monochrome display.
    .byte $61, $50, $52, $0F, $19, $06, $19, $19, $02, $0D, $0B, $0C, $00, $00, $00, $00

    ; Graphics with four banks.
    .byte $71, $50, $59, $10, $3F, $06, $32, $38, $02, $03, $06, $07, $00, $00, $00, $00
    .res $FE05B-*, $FF
.else
    .byte $38, $28, $2D, $0A, $1C, $01, $19, $1A, $02, $08, $06, $07, $00, $00, $00, $00
    .byte $71, $50, $5A, $0A, $1C, $01, $19, $1A, $02, $08, $06, $07, $00, $00, $00, $00
    .byte $38, $28, $2D, $0A, $7F, $06, $64, $70, $02, $01, $06, $07, $00, $00, $00, $00
    .byte $61, $50, $52, $0F, $19, $06, $19, $19, $02, $0D, $0B, $0C, $00, $00, $00, $00
    .byte $71, $50, $5A, $0A, $3F, $06, $32, $38, $02, $03, $06, $07, $00, $00, $00, $00
    .res $FE05B-*
.endif
