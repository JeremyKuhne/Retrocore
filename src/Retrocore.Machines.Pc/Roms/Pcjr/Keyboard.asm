; retrocore: style=strict

;; The keyboard: its bits, its 62 keys made into the 83 of the PC's, and its services.

;; Interrupt 2, which can't be masked: the keyboard has begun to send a key. It takes the key's bits from the keyboard's
;; input by the time, and gives the scan code to interrupt $48. Each bit is a pair of halves: a 1 is high and then low.
;; There are 8 bits, the lowest first, and one that makes the number of ones odd. A key that comes wrong is dropped,
;; with a beep.
;; Out: AL = the scan code for interrupt $48
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KBDNMI (PCJR83)
.proc KeyboardBits
    cli
    push si
    push di
    push ax
    push bx
    push cx
    push dx
    push ds
    push es
    mov si, 8
    xor bl, bl

    ; The start bit is high in at least 3 of 5 reads.
    xor ah, ah
    mov cx, 5
    NextSample:
    in al, BoardStatus
    test al, $40
    jz WasLow
    inc ah
    WasLow:
    loop NextSample
    cmp ah, 3
    jnb WaitForEnd
    jmps Return
    nop
    WaitForEnd:
    mov cx, 50
    NextLook:
    in al, BoardStatus
    test al, $40
    jz HaveStart
    loop NextLook
    jmps Return
    nop
    HaveStart:
    mov al, $40
    out TimerControl, al                ; holds counter 1, which goes down by 2, 1,193,182 times a second
    nop
    nop
    in al, Timer1
    mov ah, al
    in al, Timer1
    xchg ah, al
    mov di, ax
    mov cx, 4                           ; it stays low
    NextCheck:
    in al, BoardStatus
    test al, $40
    jnz Return
    loop NextCheck

    ; From the start bit's end to the first quarter of the first bit is 228 microseconds, and to each half after it
    ; 220.
    mov dx, 544
    NextBit:
    call ReadHalfBit
    mov dx, 526
    push ax
    call ReadHalfBit
    mov cl, al
    pop ax
    cmp cl, al                          ; the halves differ, or it is no bit
    je Error
    shr bh, 1                           ; the lowest first
    or bh, al
    dec si
    jnz NextBit
    call ReadHalfBit
    push ax
    call ReadHalfBit
    mov cl, al
    pop ax
    cmp cl, al
    je Error
    ; BL is always 9 here, as both halves of a bit were counted: a wrong ninth bit isn't found.
    and bl, 1
    jz Error
    sti
    mov al, bh
    int $48
    Return:
    pop es
    pop ds
    pop dx
    pop cx
    pop bx
    in al, NmiMask                      ; lets the next one interrupt
    pop ax
    pop di
    pop si
    iret
    Error:
    call SetDataSegment

    ; No beep for a fault in the first bit, which may be no key at all, or when the program wants none.
    cmp si, 8
    je Return
    test byte [ShiftKeysDown], 1
    jnz CountError
    mov bx, $0080
    mov cx, $0048
    call MakeNoise

    ; As the lost code may be a key that went up, none counts as down any more.
    and byte [ShiftState], $F0
    and byte [ShiftKeysDown], $0F
    and byte [FnState], $1F
    CountError:
    inc byte [KeyboardErrors]
    jmps Return
.endproc

;; Waits for the time of the next half of a bit, and takes 5 reads of it.
;; In: DX = the time from the last one, in the timer's counts, DI = the last one's time
;; Out: AL = $80 if it is high, else 0, BL = one more if it is, DI = this one's time
;; Keeps: BH, DX, SI
.proc ReadHalfBit
    WaitForTime:
    mov al, $40
    out TimerControl, al
    nop
    nop
    in al, Timer1
    mov ah, al
    in al, Timer1
    xchg ah, al
    mov cx, di
    sub cx, ax
    cmp cx, dx
    jc WaitForTime

    ; What the wait was too long by comes off the next one.
    sub cx, dx
    mov di, ax
    add di, cx
    mov cx, 5
    xor ah, ah
    NextSample:
    in al, BoardStatus
    test al, $40
    jz WasLow
    inc ah
    WasLow:
    loop NextSample
    cmp ah, 3
    jb Low
    mov al, $80
    inc bl
    ret
    Low:
    xor al, al
    ret
.endproc

;; The keys that mean another with Fn: B, Q, E, P, S, N, the arrows, minus and equals.
;; Also: KB0 (PCJR83)
FnKeys:
    .byte B_KEY, Q_KEY, E_KEY, P_KEY, S_KEY, N_KEY
    .byte UP_ARROW, DOWN_ARROW, LEFT_ARROW, RIGHT_ARROW, MINUS_KEY
    .byte EQUALS_KEY

;; What <FnKeys> mean: Break, Pause, the echo to the printer, Print Screen, Scroll Lock, Num Lock, Home, End, Page Up,
;; Page Down, and the keypad's minus and plus. The first two and the echo are <FN_BREAK_KEY>, <FN_PAUSE> and <FN_ECHO>.
;; Also: KB1 (PCJR83)
FnScanCodes:
    .byte FN_BREAK_KEY, FN_PAUSE, FN_ECHO, FN_PRINT_SCREEN, SCROLL_LOCK_KEY, NUM_LOCK_KEY
    .byte HOME_KEY, END_KEY, PAGE_UP_KEY, PAGE_DOWN_KEY, KEYPAD_MINUS_KEY, KEYPAD_PLUS_KEY

;; The keypad's scan codes for the keys 1 to 9 and 0, with Num Lock.
;; Also: NUM_CODES (PCJR83)
NumLockScanCodes:
    .byte 79, 80, 81, 75, 76, 77, 71, 72, 73, 82

;; Four scan codes for each of two things that the PC does with more than one key: Ctrl and Print Screen, and Ctrl and
;; Scroll Lock, down and up.
;; Also: SCAN (PCJR83)
KeySequences:
    .byte 29, 55, 183, 157
    .byte 29, 70, 198, 157

;; The keys that mean another with Alt: slash, apostrophe, the period, and the brackets.
;; Also: ALT_TABLE (PCJR83)
AltKeys:
    .byte 53, 40, 52, 26, 27

;; What <AltKeys> mean: backslash, the grave accent, the asterisk of Print Screen, and then backslash and the grave
;; accent with Shift.
;; Also: NEW_ALT (PCJR83)
AltScanCodes62:
    .byte 43, 41, 55, 43, 41

;; The keys of another device than the keyboard, which come with scan codes from 86 on: the length, and then the PC's
;; scan code for each, a word. Interrupt $49's vector tells where the table is.
;; Also: EXTAB (PCJR83)
OtherDeviceKeys:
    .byte 20
    .word 72, 73, 77, 81, 80, 79, 75, 71, 57, 28
    .word 17, 18, 31, 45, 44, 43, 30, 16, 15, 1

;; Interrupt $48: makes a scan code of the 62 keys into those of the PC's 83, and gives each to interrupt 9. Fn makes
;; the digits into F1 to F10, and others into the keys that this keyboard hasn't got. <FnState> has how far a Fn key has
;; come: down, up before its other key, or locked by Fn with Shift and Esc.
;; In: AL = the scan code, with bit 7 set for a key that went up
;; Also: KEY62_INT (PCJR83)
.proc TranslateKey
    sti
    cld
    call SetDataSegment
    mov ah, al
    call CheckRepeat
    jnc Wanted
    iret
    ;; Also: KBX0 (PCJR83)
    Wanted:
    cmp al, $FF                         ; too many keys
    je CheckNumLock
    and al, $7F
    cmp al, OTHER_DEVICE_KEYS
    jl HaveCode

    ; A scan code from <OTHER_DEVICE_KEYS> on: another device's.
    push ds
    xor si, si
    mov ds, si
    les di, [OtherKeysVector]
    es
    mov cl, [di]
    pop ds
    sub al, OTHER_DEVICE_KEYS
    dec cl
    cmp al, cl
    jg NotInTable
    inc di
    mov bx, ax
    xor bh, bh
    shl bx, 1
    add di, bx
    es
    mov al, [di]
    cmp al, OTHER_DEVICE_KEYS
    jl HaveCode

    ; The table hasn't got it, or gives another such code. It goes to the buffer with no character, and 64 more than it
    ; was.
    ;; Also: KBX1 (PCJR83)
    NotInTable:
    test ah, KEY_UP
    jz StoreCode
    iret
    ;; Also: KBX2 (PCJR83)
    StoreCode:
    add ah, 64
    xor al, al
    mov bx, [KeyBufferTail]
    mov si, bx
    call AdvanceKeyPointer
    cmp bx, [KeyBufferHead]
    jne HaveRoom
    mov bx, $0080
    mov cx, $0048
    call MakeNoise
    and byte [ShiftState], $F0
    and byte [ShiftKeysDown], $0F
    and byte [FnState], $1F
    iret
    ;; Also: KBX3 (PCJR83)
    HaveRoom:
    mov [si], ax
    mov [KeyBufferTail], bx
    iret
    ;; Also: KBX4 (PCJR83)
    HaveCode:
    and ah, KEY_UP
    or al, ah
    mov ah, al

    ; Ctrl and Num Lock pause.
    ;; Also: KBO_1 (PCJR83)
    CheckNumLock:
    cmp al, NUM_LOCK_KEY
    jne CheckPrintScreen
    test byte [ShiftState], CTRL_DOWN
    jz ToInterrupt9
    test byte [ShiftState], ALT_DOWN
    jnz ToInterrupt9
    jmp Pause
    ;; Also: KBO_2 (PCJR83)
    ToInterrupt9:
    jmp Send

    ; Shift and Print Screen print the screen.
    ;; Also: KBO_3 (PCJR83)
    CheckPrintScreen:
    cmp al, 55
    jnz CheckAlt
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz ToInterrupt9
    test byte [ShiftState], CTRL_DOWN
    jnz ToInterrupt9
    jmp PrintTheScreen

    ; With Alt, five keys mean others.
    CheckAlt:
    mov ah, al
    and al, $7F
    test byte [ShiftState], ALT_DOWN
    jz CheckFn
    push cs
    pop es
    mov di, AltKeys-ROM_BASE
    mov cx, 5
    repne
    scasb
    jne CheckFn
    mov cx, AltKeys-ROM_BASE+1
    sub di, cx
    cs
    mov al, [di+AltScanCodes62-ROM_BASE]
    mov bl, [ShiftState]
    xor byte [ShiftState], ALT_DOWN     ; Alt isn't seen with it
    test ah, KEY_UP
    jz CheckShifted
    or al, KEY_UP

    ; The last two are with Shift.
    CheckShifted:
    cmp di, 3
    jl SendAltKey
    or byte [ShiftState], LEFT_SHIFT_DOWN
    SendAltKey:
    out KeyboardData, al
    int 9
    mov [ShiftState], bl
    iret
    CheckFn:
    cmp al, FN_KEY
    jnz CheckPhantom
    test ah, KEY_UP
    jnz FnUp

    ; Fn is down, with no other key yet.
    and byte [FnState], $1F
    or byte [FnState], FN_FLAG+FN_PENDING
    iret

    ; Fn is up. If no key with it has gone up yet, it still counts: for the key that is down, or for the next one.
    FnUp:
    test byte [FnState], FN_PENDING
    jnz FnUpFirst
    and byte [FnState], $1F
    iret
    FnUpFirst:
    or byte [FnState], FN_BREAK
    Return:
    iret
    CheckPhantom:
    cmp al, PHANTOM_KEY                 ; comes when three keys are down, and is none of them
    jz Return
    test byte [FnState], FN_FLAG+FN_LOCK
    jnz WithFn

    ; With Num Lock on, the row of digits is the keypad.
    test byte [ShiftState], NUM_LOCK_ON
    jz SendAsItIs
    cmp al, ZERO_KEY
    ja SendAsItIs
    dec al
    jz SendAsItIs
    dec al
    mov bx, NumLockScanCodes-ROM_BASE
    cs
    xlat
    and ah, KEY_UP
    or al, ah
    jmps Send
    SendAsItIs:
    mov al, ah
    jmps Send
    WithFn:
    cmp al, ZERO_KEY
    ja FindFnKey
    dec al
    jnz Digit

    ; Fn, Shift and Esc turn the lock of Fn on or off. Fn may not have gone up.
    test ah, KEY_UP
    jnz NoFnKey
    test byte [FnState], FN_FLAG
    jz NoFnKey
    test byte [FnState], FN_BREAK
    jnz NoFnKey
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz NoFnKey
    xor byte [FnState], FN_LOCK
    and byte [FnState], $1F
    iret
    Digit:
    add al, 58                          ; 1 to 0 are F1 to F10
    jmps CheckUp
    FindFnKey:
    push cs
    pop es
    mov di, FnKeys-ROM_BASE
    mov cx, $000C
    repne
    scasb
    je HaveFnKey

    ; The key means nothing with Fn. If it goes up, or Fn is still down, <FnState> stays.
    NoFnKey:
    test byte [FnState], FN_BREAK
    jz SendOriginal
    test ah, KEY_UP
    jnz SendOriginal
    EndFn:
    and byte [FnState], $1F
    mov byte [FnFunction], 0
    SendOriginal:
    mov al, ah
    ;; Also: CONT_INT (PCJR83)
    Send:
    out KeyboardData, al
    int 9
    ;; Also: RET_INT (PCJR83)
    ReturnNow:
    iret
    HaveFnKey:
    cmp al, N_KEY                       ; Num Lock needs Alt too
    jne TranslateFnKey
    test byte [ShiftState], ALT_DOWN
    jz NoFnKey
    TranslateFnKey:
    mov cx, FnKeys-ROM_BASE+1
    sub di, cx
    cs
    mov al, [di+FnScanCodes-ROM_BASE]
    CheckUp:
    test ah, KEY_UP
    jz KeyDown

    ; Of the keys with Fn only Num Lock and Scroll Lock send that they go up, as <KeyboardInterrupt> takes them as down
    ; until then.
    cmp al, NUM_LOCK_KEY
    jz SendLockKeyUp
    cmp al, SCROLL_LOCK_KEY
    jnz KeyUp
    SendLockKeyUp:
    or al, $80
    out KeyboardData, al
    int 9
    and al, $7F
    KeyUp:
    test byte [FnState], FN_BREAK
    jz FirstKeyUp
    cmp al, [FnFunction]
    jne ReturnNow
    and byte [FnState], $1F
    EndKey:
    mov byte [FnFunction], 0
    iret
    FirstKeyUp:
    cmp al, [FnFunction]
    jne ReturnNow
    and byte [FnState], $DF
    jmps EndKey

    ; A second key after Fn went up is no longer with Fn.
    KeyDown:
    test byte [FnState], FN_BREAK
    jz NewKey
    cmp byte [FnFunction], 0
    jz NewKey
    cmp [FnFunction], al
    jnz EndFn
    NewKey:
    mov [FnFunction], al
    cmp al, FN_PRINT_SCREEN
    jg Send
    jz PrintTheScreen
    cmp al, FN_PAUSE
    jz Pause

    ; Break, and the echo to the printer, are four scan codes each.
    dec al
    shl al, 1
    shl al, 1
    cbw
    cs
    lea si, [KeySequences-ROM_BASE]
    add si, ax
    mov cx, 4
    ;; Also: GENERATE (PCJR83)
    NextInSequence:
    cs
    lodsb
    out KeyboardData, al
    int 9
    loop NextInSequence
    iret
    Pause:
    test byte [ShiftKeysDown], PAUSED
    jnz EndPause
    or byte [ShiftKeysDown], PAUSED
    in al, NmiMask                      ; lets a key interrupt
    ;; Also: HOLD (PCJR83)
    WaitForKey:
    test byte [ShiftKeysDown], PAUSED
    jnz WaitForKey
    EndPause:
    iret
    ;; Also: PRTSC (PCJR83)
    PrintTheScreen:
    test byte [ShiftKeysDown], PAUSED
    jz DoPrint
    and byte [ShiftKeysDown], $FF-PAUSED
    iret

    ; This doesn't return to <KeyboardBits>: it takes interrupt $48's return off, and does the end of <KeyboardBits>
    ; itself.
    DoPrint:
    add sp, 6
    pop es
    pop ds
    pop dx
    pop cx
    pop bx
    in al, NmiMask
    int 5
    pop ax
    pop di
    pop si
    iret
.endproc

;; Decides whether a scan code goes on, as the keyboard sends a held key over and over: the PC's waits half a second
;; first, and the program may ask for a longer wait, half the speed or no repeats.
;; In: AL = the scan code, AH = the same
;; Out: carry = set to drop it
;; Keeps: BX, CX, DX, SI, DI, DS, ES
;; Also: TPM (PCJR83)
.proc CheckRepeat
    push bx
    cmp [RepeatingKey], al
    jz SameKey
    test al, KEY_UP
    jz NewKey
    and al, $7F
    cmp [RepeatingKey], al
    mov al, ah
    jnz ReturnPassed
    mov byte [RepeatingKey], 0
    ;; Also: TP (PCJR83)
    ReturnPassed:
    clc
    pop bx
    ret
    NewKey:
    mov [RepeatingKey], al
    and byte [RepeatDelay], $F0
    and byte [FnState], $FE
    test byte [FnState], LONG_DELAY     ; clear, the first wait is the normal one
    jz ReturnPassed
    or byte [RepeatDelay], REPEAT_DELAY
    jmps ReturnPassed
    SameKey:
    test byte [FnState], REPEAT_OFF
    jnz Drop
    mov bl, [RepeatDelay]
    and bl, $0F
    or bl, bl
    jz AfterDelay
    dec bl
    and byte [RepeatDelay], $F0
    or [RepeatDelay], bl
    jmps Drop
    AfterDelay:
    test byte [FnState], HALF_RATE
    jz ReturnPassed
    xor byte [FnState], REPEAT_NOW
    test byte [FnState], REPEAT_NOW
    jnz ReturnPassed
    Drop:
    stc
    pop bx
    ret
.endproc

;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES
;; Also: DDS (PCJR83)
.proc SetDataSegment
    push ax
    mov ax, $0040
    mov ds, ax
    pop ax
    ret
.endproc

;; Interrupt $1A: the time, and the sound's source.
;; In: AH = 0 to read the time, 1 to set it, $80 to choose what the speaker sounds, CX = the ticks' high word, DX =
;; their low one, AL = the source: 0, counter 2; 1, the cassette; 2, the cartridges' own; 3, the sound chip
;; Out: AL = 1 if 24 hours have gone by since the time was last read, else 0, CX = the high word, DX = the low one, by
;; function 0
;; Also: TIME_OF_DAY (PCJR83)
.proc TimeServices
    sti
    push ds
    call SetDataSegment
    cmp ah, $80
    je SetSoundSource
    or ah, ah
    jz ReadTime
    dec ah
    jz SetTime
    Return:
    sti
    pop ds
    iret
    ReadTime:
    cli
    mov al, [MidnightPassed]
    mov byte [MidnightPassed], 0
    mov cx, [TicksHigh]
    mov dx, [Ticks]
    jmps Return
    SetTime:
    cli
    mov [Ticks], dx
    mov [TicksHigh], cx
    mov byte [MidnightPassed], 0
    jmps Return
    SetSoundSource:
    push cx
    mov cl, 5
    shl al, cl                          ; to bits 5 and 6 of <BoardControl>
    xchg al, ah
    in al, BoardControl
    and al, %10011111
    or al, ah
    out BoardControl, al
    pop cx
    jmps Return
.endproc

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>, 3 to set the repeats, 4
;; to set the clicks, AL = for function 3, 0 for normal repeats, 1 for a longer wait, 2 for half the speed, 3 for both,
;; 4 for none, and for function 4, 1 for clicks and 0 for none
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key, AL =
;; <ShiftState> for function 2
;; Keeps: BX, DS
;; Also: KEYBOARD_IO (PCJR83)
.proc KeyboardServices
    sti
    push ds
    push bx
    call SetDataSegment
    or ah, ah
    jz TakeKey
    dec ah
    jz LookAtKey
    dec ah
    jz ReadShiftState
    jmps CheckSetting
    TakeKey:
    sti
    nop
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    jz TakeKey
    mov ax, [bx]
    call AdvanceKeyPointer
    mov [KeyBufferHead], bx
    jmps Return
    LookAtKey:
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    mov ax, [bx]
    sti
    pop bx
    pop ds
    retf 2
    ReadShiftState:
    mov al, [ShiftState]
    jmps Return
    CheckSetting:
    dec ah
    jz SetRepeats
    dec ah
    jnz Return
    or al, al
    jnz ClicksOn
    and byte [ShiftKeysDown], $FB
    jmps Return
    ClicksOn:
    cmp al, 1
    jne Return
    or byte [ShiftKeysDown], CLICK_ON
    jmps Return
    SetRepeats:
    cmp al, 4
    jg Return
    and byte [FnState], $F1
    shl al, 1
    or [FnState], al
    ;; Also: RET_INT16 (PCJR83)
    Return:
    pop bx
    pop ds
    iret
.endproc

;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCJR83)
.proc AdvanceKeyPointer
    inc bx
    inc bx
    cmp bx, [KeyBufferEnd]
    jne Done
    mov bx, [KeyBufferStart]
    Done:
    ret
.endproc

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCJR83)
ShiftKeys:
    .byte INSERT_KEY
    .byte CAPS_LOCK_KEY, NUM_LOCK_KEY, SCROLL_LOCK_KEY, ALT_KEY, CTRL_KEY
    .byte LEFT_SHIFT_KEY, RIGHT_SHIFT_KEY

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCJR83)
ShiftBits:
    .byte INSERT_DOWN
    .byte CAPS_LOCK_DOWN, NUM_LOCK_DOWN, SCROLL_LOCK_DOWN, ALT_DOWN, CTRL_DOWN
    .byte LEFT_SHIFT_DOWN, RIGHT_SHIFT_DOWN

;; What the keys with scan codes 1 to 58 are with Ctrl, or $FF for nothing.
;; Also: K8 (PCJR83)
CtrlCharacters:
    .byte 27, $FF, 0, $FF, $FF, $FF, 30, $FF
    .byte $FF, $FF, $FF, 31, $FF, 127, $FF, 17
    .byte 23, 5, 18, 20, 25, 21, 9, 15
    .byte 16, 27, 29, 10, $FF, 1, 19
    .byte 4, 6, 7, 8, 10, 11, 12, $FF, $FF
    .byte $FF, $FF, 28, 26, 24, 3, 22, 2
    .byte 14, 13, $FF, $FF, $FF, $FF, $FF, $FF
    .byte ' ', $FF

;; What the keys from scan code 59 on give with Ctrl in place of a character: F1 to F10, Num Lock, Scroll Lock, and then
;; the keypad.
;; Also: K9 (PCJR83)
CtrlScanCodes:
    .byte 94, 95, 96, 97, 98, 99, 100, 101
    .byte 102, 103, $FF, $FF, 119, $FF, 132, $FF
    .byte 115, $FF, 116, $FF, 117, $FF, 118, $FF
    .byte $FF

;; What the keys with scan codes 1 to 58 are without Shift.
;; Also: K10 (PCJR83)
LowerCharacters:
    .byte $1B, "1234567890-=", $08, $09
    .byte "qwertyuiop[]", $0D, $FF, "asdfghjkl;", $27
    .byte $60, $FF, $5C, "zxcvbnm,./", $FF, '*', $FF, ' '
    .byte $FF

;; What the keys with scan codes 1 to 58 are with Shift.
;; Also: K11 (PCJR83)
UpperCharacters:
    .byte 27, "!@#$%", $5E, "&*()_+", $08, 0
    .byte "QWERTYUIOP{}", $0D, $FF, "ASDFGHJKL:", '"'
    .byte $7E, $FF, "|ZXCVBNM<>?", $FF, 0, $FF, ' ', $FF

;; What F1 to F10 give with Shift.
;; Also: K12 (PCJR83)
ShiftScanCodes:
    .byte 84, 85, 86, 87, 88, 89, 90
    .byte 91, 92, 93

;; What F1 to F10 give with Alt.
;; Also: K13 (PCJR83)
AltScanCodes:
    .byte 104, 105, 106, 107, 108
    .byte 109, 110, 111, 112, 113

;; What the keypad's keys are with Num Lock, from scan code 71 on.
;; Also: K14 (PCJR83)
KeypadCharacters:
    .byte "789-456+1230."

;; What the keypad's keys give without Num Lock.
;; Also: K15 (PCJR83)
KeypadScanCodes:
    .byte 71, 72, 73, $FF, 75, $FF, 77
    .byte $FF, 79, 80, 81, 82, 83

;; Interrupt 9: takes a scan code of the PC's 83 keys, with bit 7 set for a key that went up, and puts what it means
;; into the keyboard's buffer, or changes the shift state. <TranslateKey> calls it, and so may another device's program.
;; Ctrl, Alt and Del start the machine again, and with Ins they start the tests. Ctrl, Alt and the left or the right
;; arrow move the picture, and with Caps Lock they turn the clicks on or off.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KB_INT (PCJR83)
.proc KeyboardInterrupt
    sti
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push ds
    push es
    cld
    call SetDataSegment
    mov ah, al

    ; $FF: too many keys were down. None counts as down any more.
    cmp al, $FF
    jnz FindShiftKey
    mov bx, $0080
    mov cx, $0048
    call MakeNoise
    and byte [ShiftState], $F0
    and byte [ShiftKeysDown], $0F
    and byte [FnState], $1F
    jmp Return
    FindShiftKey:
    and al, $7F
    push cs
    pop es
    mov di, ShiftKeys-ROM_BASE
    mov cx, 8
    repne
    scasb
    mov al, ah
    je IsShiftKey
    jmp OtherKey
    IsShiftKey:
    sub di, ShiftKeys-ROM_BASE+1
    cs
    mov ah, [di+ShiftBits-ROM_BASE]
    test al, $80
    jnz ShiftKeyUp
    cmp ah, SCROLL_LOCK_DOWN
    jae LockKey
    or [ShiftState], ah
    jmp Return
    LockKey:
    test byte [ShiftState], CTRL_DOWN
    jnz OtherKey
    cmp al, INSERT_KEY
    jnz ToggleLock
    test byte [ShiftState], ALT_DOWN
    jnz OtherKey
    test byte [ShiftState], NUM_LOCK_ON
    jnz InsertWithNumLock
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz ToggleLock
    KeypadZero:
    mov ax, $5230
    jmp OtherKeys::StoreKey
    InsertWithNumLock:
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz KeypadZero
    ToggleLock:
    test [$0018], ah
    jnz Return
    or [ShiftKeysDown], ah
    xor [ShiftState], ah
    cmp al, INSERT_KEY
    jne Return
    mov ax, INSERT_KEY*256
    jmp OtherKeys::StoreKey
    ShiftKeyUp:
    cmp ah, SCROLL_LOCK_DOWN
    jae LockKeyUp
    not ah
    and [ShiftState], ah
    cmp al, ALT_KEY+$80
    jne Return
    mov al, [KeypadCode]
    xor ah, ah
    mov [KeypadCode], ah
    or al, al
    je Return
    jmp OtherKeys::StoreCharacter
    LockKeyUp:
    cmp al, CAPS_LOCK_KEY+KEY_UP
    jne IsUp
    test byte [ShiftKeysDown], CLICK_KEYS_DOWN
    jz IsUp
    and byte [ShiftKeysDown], $FD
    jmps Return
    nop
    IsUp:
    not ah
    and [ShiftKeysDown], ah
    jmps Return
    OtherKey:
    cmp al, $80
    jae Return
    test byte [ShiftKeysDown], PAUSED
    jz NotPaused
    and byte [ShiftKeysDown], <(~PAUSED)
    Return:
    pop es
    pop ds
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    iret
    NotPaused:
    test byte [ShiftState], ALT_DOWN
    jnz WithAlt
    jmp OtherKeys
    WithAlt:
    test byte [ShiftState], CTRL_DOWN
    jz AltKey
    cmp al, DELETE_KEY
    jne CheckTests
    mov word [RestartFlag], $1234
    jmp Reset
    CheckTests:
    cmp al, INSERT_KEY
    jne CheckClick
    mov word [RestartFlag], $4321       ; to the tests in the ROM
    jmp Reset
    CheckClick:
    cmp al, CAPS_LOCK_KEY
    jne CheckMoveRight
    test byte [ShiftKeysDown], CLICK_KEYS_DOWN ; only once while it is down
    jnz Return
    xor byte [ShiftKeysDown], CLICK_ON
    or byte [ShiftKeysDown], CLICK_KEYS_DOWN
    jmps Return
    CheckMoveRight:
    cmp al, RIGHT_ARROW
    jne CheckMoveLeft

    ; Up to five places to each side: from the fourth a move goes on.
    call ReadPicturePlace
    cmp al, <(0-PICTURE_RANGE)
    jl Return
    dec byte [PictureColumn]
    dec al
    call WritePicturePlace
    jmps MovePicture
    CheckMoveLeft:
    cmp al, LEFT_ARROW
    jne AltKey
    call ReadPicturePlace
    cmp al, PICTURE_RANGE
    jg Return
    inc byte [PictureColumn]
    inc al
    call WritePicturePlace
    ; The 6845's register 2, where the picture is in the line.
    MovePicture:
    mov al, 2
    mov dx, COLOR_CRTC
    out dx, al
    mov al, [PictureColumn]
    inc dx
    out dx, al
    jmp Return
    AltKey:
    cmp al, 57
    jne AltCharacter
    mov al, ' '
    jmp OtherKeys::StoreKey
.endproc

;; The keypad's scan codes for the digits 0 to 9, for a character's code with Alt. The letters follow.
;; Also: K30 (PCJR83)
KeypadDigits:
    .byte 82, 79, 80, 81, 75, 76, 77
    .byte 71, 72, 73

;; The scan codes of the letters, in the keyboard's order.
LetterKeys:
    .byte 16, 17, 18, 19, 20, 21, 22, 23
    .byte 24, 25, 30, 31, 32, 33, 34, 35
    .byte 36, 37, 38, 44, 45, 46, 47, 48
    .byte 49, 50

;; The rest of <KeyboardInterrupt> for a key other than the space bar while Alt is down.
;; In: AL = the scan code, AH = the same, ES = the ROM's segment
.proc AltCharacter
    mov di, KeypadDigits-ROM_BASE
    mov cx, 10
    repne
    scasb
    jne NoDigit
    sub di, KeypadDigits-ROM_BASE+1
    mov al, [KeypadCode]
    mov ah, 10
    mul ah
    add ax, di
    mov [KeypadCode], al
    jmp KeyboardInterrupt::Return
    NoDigit:
    mov byte [KeypadCode], 0
    mov cx, 26
    repne
    scasb
    jne TryTopRow
    xor al, al
    jmp OtherKeys::StoreKey
    TryTopRow:
    cmp al, 2
    jb TryFunctionKey
    cmp al, 14
    jae TryFunctionKey
    add ah, 118
    xor al, al
    jmp OtherKeys::StoreKey
    TryFunctionKey:
    cmp al, 59
    jae InTable
    Ignore:
    jmp KeyboardInterrupt::Return
    InTable:
    cmp al, 71
    jae Ignore
    mov bx, AltScanCodes-ROM_BASE
    jmp OtherKeys::CtrlFunction
.endproc

;; The part of <KeyboardInterrupt> for a key without Alt.
;; Also: K38 (PCJR83)
.proc OtherKeys
    test byte [ShiftState], CTRL_DOWN
    jz WithoutCtrl
    cmp al, SCROLL_LOCK_KEY
    jne TryPrintScreen
    mov bx, [KeyBufferHead]
    mov byte [BreakPressed], $80
    int $1B
    sub ax, ax
    mov [bx], ax
    call AdvanceKeyPointer
    mov [KeyBufferTail], bx
    jmp KeyboardInterrupt::Return
    TryPrintScreen:
    cmp al, 55
    jne CtrlCharacter
    mov ax, $7200
    jmps StoreKey
    nop
    CtrlCharacter:
    mov bx, CtrlCharacters-ROM_BASE
    cmp al, 59
    jb Translate
    mov bx, CtrlScanCodes-ROM_BASE
    jmp CtrlFunction
    WithoutCtrl:
    cmp al, 71
    jae Keypad
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz TryFunctionKey
    cmp al, 15
    jne TryShiftFunction
    mov ax, 15*256
    jmps StoreKey
    TryShiftFunction:
    cmp al, 59
    jb Upper
    mov bx, ShiftScanCodes-ROM_BASE
    jmp CtrlFunction
    Upper:
    mov bx, UpperCharacters-ROM_BASE
    jmps Translate
    Keypad:
    test byte [ShiftState], NUM_LOCK_ON
    jnz WithNumLock
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz KeypadCharacter
    KeypadKey:
    cmp al, 74
    je KeypadMinus
    cmp al, 78
    je KeypadPlus
    sub al, 71
    mov bx, KeypadScanCodes-ROM_BASE
    jmp TranslateToScanCode
    KeypadMinus:
    mov ax, 74*256+'-'
    jmps StoreKey
    KeypadPlus:
    mov ax, 78*256+'+'
    jmps StoreKey
    WithNumLock:
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz KeypadKey
    KeypadCharacter:
    sub al, 70
    mov bx, KeypadCharacters-ROM_BASE
    jmps Translate
    TryFunctionKey:
    cmp al, 59
    jb Lower
    xor al, al
    jmps StoreKey
    Lower:
    mov bx, LowerCharacters-ROM_BASE
    Translate:
    dec al
    cs
    xlat
    StoreKey:
    cmp al, $FF
    je Ignore
    cmp ah, $FF
    je Ignore
    StoreCharacter:
    test byte [ShiftState], CAPS_LOCK_ON
    jz Store
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz MakeUpper
    cmp al, 'A'
    jb Store
    cmp al, 'Z'
    ja Store
    add al, 'a'-'A'
    jmps Store
    Ignore:
    jmp KeyboardInterrupt::Return
    MakeUpper:
    cmp al, 'a'
    jb Store
    cmp al, 'z'
    ja Store
    sub al, 'a'-'A'
    Store:
    mov bx, [KeyBufferTail]
    mov si, bx
    call AdvanceKeyPointer
    cmp bx, [KeyBufferHead]
    jne Click

    ; The buffer is full. As keys may be lost, none counts as down any more.
    push bx
    mov bx, $0080
    mov cx, $0048
    call MakeNoise
    and byte [ShiftState], $F0
    and byte [ShiftKeysDown], $0F
    and byte [FnState], $1F
    pop bx
    jmp KeyboardInterrupt::Return
    Click:
    test byte [ShiftKeysDown], CLICK_ON
    jz HaveRoom
    push bx
    mov bx, 1
    mov cx, $0010
    call MakeNoise
    pop bx
    HaveRoom:
    mov [si], ax
    mov [KeyBufferTail], bx
    jmp KeyboardInterrupt::Return
    CtrlFunction:
    sub al, 59
    TranslateToScanCode:
    cs
    xlat
    mov ah, al
    xor al, al
    jmp StoreKey
.endproc

;; Reads how far the picture was moved: the upper half of <RepeatDelay>.
;; Out: AL = the places to the left, or less than 0 to the right
;; Also: GET_POS (PCJR83)
.proc ReadPicturePlace
    push cx
    mov al, [RepeatDelay]
    and al, $F0
    mov cl, 4
    sar al, cl
    pop cx
    ret
.endproc

;; Keeps how far the picture was moved.
;; In: AL = the places
;; Also: PUT_POS (PCJR83)
.proc WritePicturePlace
    push cx
    mov cl, 4
    shl al, cl
    mov cl, [RepeatDelay]
    and cl, $0F
    or al, cl
    mov [RepeatDelay], al
    pop cx
    ret
.endproc

;; The timer's interrupt in the factory's tests: a sign of life. It writes 0 to <FactoryTickPort>, and moves the sound's
;; output.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MFG_TICK (PCJR83)
.proc FactoryTick
    push ax
    sub ax, ax
    out FactoryTickPort, al
    in al, BoardControl
    mov ah, al
    and ah, %10011101                   ; the source is counter 2
    not al
    and al, %00000010
    or al, ah
    or al, %00010000
    out BoardControl, al
    mov al, $20
    out InterruptControl, al
    pop ax
    iret
.endproc

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Also: XPC_BYTE (PCJR83)
.proc PrintByte
    push ax
    mov cl, 4
    shr al, cl
    call PrintDigit
    pop ax
    and al, $0F
    ; Falls into <PrintDigit>.
.endproc

;; Shows a hexadecimal digit.
;; In: AL = 0 to 15
;; Also: XLAT_PR (PCJR83)
.proc PrintDigit
    add al, $90
    daa
    adc al, $40
    daa
    ; Falls into <PrintCharacter>.
.endproc

;; Shows a character on the page that shows.
;; In: AL = the character
;; Keeps: BX, CX, DX, SI, DI, DS, ES
;; Also: PRT_HEX (PCJR83)
.proc PrintCharacter
    push bx
    mov ah, 14
    mov bh, 0
    int $10
    pop bx
    ret
.endproc
