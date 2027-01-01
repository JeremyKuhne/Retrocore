; retrocore: style=strict

;; The keyboard's services and its interrupt, and the ROMs' checksum, in whose place the XT has two messages.

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key, AL =
;;     <ShiftState> for function 2
;; Keeps: BX, DS
;; Also: KEYBOARD_IO (PCTR83)
.proc KeyboardServices
    sti
    push ds
    push bx
.if VERSION >= 3
    call SetDataSegment
.else
    mov bx, BIOS_DATA
    mov ds, bx
.endif
    or ah, ah
    jz TakeKey
    dec ah
    jz LookAtKey
    dec ah
    jz ReadShiftState
.if VERSION >= 3
    jmps Return
.else
    pop bx
    pop ds
    iret
.endif
    TakeKey:
    sti                                 ; let a key's interrupt in
    nop
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    jz TakeKey
    mov ax, [bx]
    call AdvanceKeyPointer
    mov [KeyBufferHead], bx
.if VERSION >= 3
    jmps Return
.else
    pop bx
    pop ds
    iret
.endif
    LookAtKey:
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    mov ax, [bx]
    sti
    pop bx
    pop ds
    ; It drops the flags that the interrupt saved, so that the caller sees the zero flag.
    retf 2
    ReadShiftState:
    mov al, [ShiftState]
.if VERSION >= 3
    ;; Also: INT10_END (PCTR83)
    Return:
.endif
    pop bx
    pop ds
    iret
.endproc

;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCTR83)
.proc AdvanceKeyPointer
.if VERSION >= 3
    inc bx
    inc bx
    cmp bx, [KeyBufferEnd]
    jne Done
    mov bx, [KeyBufferStart]
.else
    add bx, 2
    cmp bx, KeyBufferLimit
    jne Done
    mov bx, KeyBuffer
.endif
    Done:
    ret
.endproc

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCTR83)
ShiftKeys:
    .byte INSERT_KEY
    .byte CAPS_LOCK_KEY, NUM_LOCK_KEY, SCROLL_LOCK_KEY, ALT_KEY, CTRL_KEY
    .byte LEFT_SHIFT_KEY, RIGHT_SHIFT_KEY

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCTR83)
ShiftBits:
    .byte INSERT_DOWN
    .byte CAPS_LOCK_DOWN, NUM_LOCK_DOWN, SCROLL_LOCK_DOWN, ALT_DOWN, CTRL_DOWN
    .byte LEFT_SHIFT_DOWN, RIGHT_SHIFT_DOWN

;; What the keys with scan codes 1 to 58 are with Ctrl, or $FF for nothing.
;; Also: K8 (PCTR83)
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
;; Also: K9 (PCTR83)
CtrlScanCodes:
    .byte 94, 95, 96, 97, 98, 99, 100, 101
    .byte 102, 103, $FF, $FF, 119, $FF, 132, $FF
    .byte 115, $FF, 116, $FF, 117, $FF, 118, $FF
    .byte $FF

;; What the keys with scan codes 1 to 58 are without Shift.
;; Also: K10 (PCTR83)
LowerCharacters:
    .byte $1B, "1234567890-=", $08, $09
    .byte "qwertyuiop[]", $0D, $FF, "asdfghjkl;", $27
    .byte $60, $FF, $5C, "zxcvbnm,./", $FF, '*', $FF, ' '
    .byte $FF

;; What the keys with scan codes 1 to 58 are with Shift.
;; Also: K11 (PCTR83)
UpperCharacters:
    .byte 27, "!@#$", 37, $5E, "&*()_+", $08, 0
    .byte "QWERTYUIOP{}", $0D, $FF, "ASDFGHJKL:", '"'
    .byte $7E, $FF, "|ZXCVBNM<>?", $FF, 0, $FF, ' ', $FF

;; What F1 to F10 give with Shift.
;; Also: K12 (PCTR83)
ShiftScanCodes:
    .byte 84, 85, 86, 87, 88, 89, 90
    .byte 91, 92, 93

;; What F1 to F10 give with Alt.
;; Also: K13 (PCTR83)
AltScanCodes:
    .byte 104, 105, 106, 107, 108
    .byte 109, 110, 111, 112, 113

;; What the keypad's keys are with Num Lock, from scan code 71 on.
;; Also: K14 (PCTR83)
KeypadCharacters:
    .byte "789-456+1230."

;; What the keypad's keys give without Num Lock.
;; Also: K15 (PCTR83)
KeypadScanCodes:
    .byte 71, 72, 73, $FF, 75, $FF, 77
    .byte $FF, 79, 80, 81, 82, 83
.if VERSION >= 3
    .res $FE987-*, $FF
.endif

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Del start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KB_INT (PCTR83)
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
.if VERSION >= 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    in al, KeyboardData
    push ax
    in al, BoardControl

    ; Bit 7 clears the keyboard's scan code, and then lets the next one come.
    mov ah, al
    or al, $80
    out BoardControl, al
    xchg ah, al
    out BoardControl, al
    pop ax
    mov ah, al
    cmp al, $FF                         ; the keyboard's own buffer was full
    jnz FindShiftKey
    jmp OtherKeys::BufferFull
    FindShiftKey:
    and al, $7F
    push cs
    pop es
    mov di, ShiftKeys-ROM_BASE
.if VERSION >= 2
    mov cx, ShiftBits-ShiftKeys
.else
    mov cx, 8
.endif
    repne
    scasb
    mov al, ah
    je IsShiftKey
    jmp OtherKey
    IsShiftKey:
    sub di, ShiftKeys-ROM_BASE+1        ; SCASB went one past it
    cs
    mov ah, [di+ShiftBits-ROM_BASE]
    test al, $80
    jnz ShiftKeyUp
    cmp ah, SCROLL_LOCK_DOWN
    jae LockKey
    ; Shift, Ctrl or Alt: it is on while the key is down.
    or [ShiftState], ah
    jmp Return
    LockKey:
    test byte [ShiftState], CTRL_DOWN   ; with Ctrl they do something else
    jnz OtherKey
    cmp al, INSERT_KEY
    jnz ToggleLock
    test byte [ShiftState], ALT_DOWN
.if VERSION >= 3
    jnz OtherKey
.else
    jz InsertKey
    jmps OtherKey
    nop
.endif

    ; Ins types a 0 when either Num Lock or Shift is on, but not both.
    InsertKey:
    test byte [ShiftState], NUM_LOCK_ON
    jnz InsertWithNumLock
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz ToggleLock
    KeypadZero:
    mov ax, $5230                       ; Ins's scan code, and a 0
    jmp OtherKeys::StoreKey
    InsertWithNumLock:
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz KeypadZero
    ToggleLock:
.if VERSION >= 2
    test [ShiftKeysDown], ah            ; it is only repeating
.else
    test [$0018], ah
.endif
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

    ; The character code typed on the keypad while Alt was down goes to the buffer, with no scan code.
    mov al, [KeypadCode]
    mov ah, 0
    mov [KeypadCode], ah
    cmp al, 0
    je Return
    jmp OtherKeys::StoreCharacter
    LockKeyUp:
    not ah
    and [ShiftKeysDown], ah
    jmps Return
    OtherKey:
    cmp al, $80
    jae Return

    ; A key that comes here ends a pause, and does nothing else. Num Lock with Ctrl down, which began it, doesn't.
    test byte [ShiftKeysDown], PAUSED
    jz NotPaused
    cmp al, NUM_LOCK_KEY
    je Return
    and byte [ShiftKeysDown], <(~PAUSED)
    Return:
    cli
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    ReturnAfterEnd:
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
    test byte [ShiftState], CTRL_DOWN   ; with Ctrl as well?
    jz AltKey
    cmp al, DELETE_KEY
    jne AltKey
    ; <TestProcessor> and what follows tell a restart by this.
    mov word [RestartFlag], WARM_START
.if VERSION >= 3
    jmpf BIOS_SEGMENT:TestProcessor-ROM_BASE
.else
    jmp TestProcessor
.endif
.endproc

;; The scan codes of the keypad's digits, from 0 to 9.
;; Also: K30 (PCTR83)
KeypadDigits:
    .byte 82, 79, 80, 81, 75, 76, 77
    .byte 71, 72, 73

;; The scan codes of the letters, from Q to P, from A to L and from Z to M.
Letters:
    .byte 16, 17, 18, 19, 20, 21, 22, 23
    .byte 24, 25, 30, 31, 32, 33, 34, 35
    .byte 36, 37, 38, 44, 45, 46, 47, 48
    .byte 49, 50

;; A key while Alt is down, in <KeyboardInterrupt>.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment
;; Also: K31 (PCTR83)
.proc AltKey
    cmp al, 57
    jne TryDigit
    mov al, ' '
    jmp OtherKeys::StoreKey
    TryDigit:
    mov di, KeypadDigits-ROM_BASE
    mov cx, 10
    repne
    scasb
    jne TryLetter
    sub di, KeypadDigits-ROM_BASE+1     ; the digit
    mov al, [KeypadCode]
    mov ah, 10
    mul ah
    add ax, di
    mov [KeypadCode], al                ; ten times what there was, and the digit
    jmps KeyboardInterrupt::Return

    ; A letter gives its scan code, and no character.
    TryLetter:
    mov byte [KeypadCode], 0
    mov cx, 26
    repne
    scasb
    jne TryTopRow
    mov al, 0
    jmp OtherKeys::StoreKey
    TryTopRow:
    cmp al, 2
    jb TryFunctionKey
    cmp al, 14
    jae TryFunctionKey
    add ah, 118                         ; 2 to 13 become 120 to 131
    mov al, 0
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
    jmp OtherKeys::TranslateScan
.endproc

;; A key that is no shift key, without Alt, in <KeyboardInterrupt>. Turns it into a character and a scan code, and puts
;; them into the keyboard's buffer.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment
;; Also: K38 (PCTR83)
.proc OtherKeys
    test byte [ShiftState], CTRL_DOWN
    jz WithoutCtrl

    ; Ctrl and Break empty the buffer, and call interrupt $1B.
    cmp al, SCROLL_LOCK_KEY
    jne TryPause
.if VERSION >= 3
    mov bx, [KeyBufferStart]
.else
    mov bx, KeyBuffer
.endif
    mov [KeyBufferHead], bx
    mov [KeyBufferTail], bx
    mov byte [BreakPressed], $80
    int $1B
.if VERSION >= 3
    sub ax, ax                          ; then a key that is nothing goes in
.else
    mov ax, 0
.endif
    jmp StoreKey

    ; Ctrl and Num Lock stop the machine here, until another key's interrupt ends the pause.
    TryPause:
    cmp al, NUM_LOCK_KEY
    jne TryPrintToggle
    or byte [ShiftKeysDown], PAUSED
    mov al, END_OF_INTERRUPT
    out InterruptControl, al

    ; The display may be off, as <ScrollUp> turns it off for a while.
    cmp byte [DisplayMode], 7
    je Pause
    mov dx, ColorMode
    mov al, [ModeRegister]
    out dx, al                          ; on again
    Pause:
    test byte [ShiftKeysDown], PAUSED
    jnz Pause
    jmp KeyboardInterrupt::ReturnAfterEnd
    TryPrintToggle:
    cmp al, 55                          ; Ctrl and PrtSc
    jne TranslateCtrl
    mov ax, 114*256
    jmp StoreKey
    TranslateCtrl:
    mov bx, CtrlCharacters-ROM_BASE
    cmp al, 59
.if VERSION >= 3
    jb Translate
.else
    jae CtrlScan
    jmps Translate
    nop
.endif
    CtrlScan:
    mov bx, CtrlScanCodes-ROM_BASE
    jmp TranslateScan
    WithoutCtrl:
    cmp al, 71
    jae Keypad
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz Plain
    cmp al, 15                          ; Shift and Tab
    jne TryPrintScreen
    mov ax, 15*256
    jmps StoreKey
.if VERSION <= 2
    nop
.endif

    ; Shift and PrtSc print the screen.
    TryPrintScreen:
    cmp al, 55
    jne TryShiftFunction
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    int 5
    jmp KeyboardInterrupt::ReturnAfterEnd
    TryShiftFunction:
    cmp al, 59
    jb Upper
    mov bx, ShiftScanCodes-ROM_BASE
    jmp TranslateScan
    Upper:
    mov bx, UpperCharacters-ROM_BASE
    jmps Translate
    Keypad:
    test byte [ShiftState], NUM_LOCK_ON
    jnz WithNumLock
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz KeypadDigit

    ; Without Num Lock and Shift, or with both.
    KeypadKey:
    cmp al, 74
    je Minus
    cmp al, 78
    je Plus
    sub al, 71
    mov bx, KeypadScanCodes-ROM_BASE
    jmps TakeScan
    Minus:
    mov ax, 74*256+'-'
    jmps StoreKey
    Plus:
    mov ax, 78*256+'+'
    jmps StoreKey
    WithNumLock:
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN ; Shift takes Num Lock back
    jnz KeypadKey
    KeypadDigit:
    sub al, 70
    mov bx, KeypadCharacters-ROM_BASE
    jmps Translate
    Plain:
    cmp al, 59                          ; the function keys have no character
    jb Lower
    mov al, 0
    jmps StoreKey
    Lower:
    mov bx, LowerCharacters-ROM_BASE
    Translate:
    dec al
    ; It takes the character from BX and AL.
    cs
    xlat

    ; $FF is no key at all.
    StoreKey:
    cmp al, $FF
    je Ignore
    cmp ah, $FF
    je Ignore

    ; Caps Lock turns the letters' case round.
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
    cmp bx, [KeyBufferHead]             ; there was only one place left
    je BufferFull
    mov [si], ax
    mov [KeyBufferTail], bx
    jmp KeyboardInterrupt::Return
.if VERSION <= 2
    BufferFull:
    call BeepFull
    jmp KeyboardInterrupt::Return
.endif
    TranslateScan:
    sub al, 59                          ; F1 is 0
    TakeScan:
    cs
    xlat
    mov ah, al
    mov al, 0
    jmps StoreKey
.if VERSION >= 3
    ; The speaker sounds for 128 cycles, which the processor makes by itself.
    BufferFull:
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov bx, $0080
    in al, BoardControl
    push ax
    NextCycle:
    and al, $FC
    out BoardControl, al
    mov cx, $0048                       ; half a cycle low
    WaitLow:
    loop WaitLow
    or al, 2
    out BoardControl, al
    mov cx, $0048                       ; and half a cycle high
    WaitHigh:
    loop WaitHigh
    dec bx
    jnz NextCycle
    pop ax
    out BoardControl, al
    jmp KeyboardInterrupt::ReturnAfterEnd
.endif
.endproc

.if VERSION = 3

;; Adds up the bytes of a ROM of 8K.
;; In: DS = its segment, BX = its offset
;; Out: zero = set when the sum is 0, AL = the sum, BX = the byte after it, CX = 0
;; Also: ROS_CHECKSUM (PCTR83)
.proc ChecksumRom
    mov cx, 8192
    ; Falls into <ChecksumBytes>.
.endproc

;; Adds up bytes, as <ChecksumRom> does.
;; In: CX = the number of bytes, DS = their segment, BX = their offset
;; Out: zero = set when the sum is 0, AL = the sum, BX = the byte after them, CX = 0
;; Also: ROS_CHECKSUM_CNT (PCTR83)
.proc ChecksumBytes
    xor al, al
    NextByte:
    add al, [bx]
    inc bx
    loop NextByte
    or al, al
    ret
.endproc
.endif

.if VERSION >= 4

;; The keyboard is bad.
;; Also: F1 (XTTR83)
KeyboardMessage:
    .byte " 301", CARRIAGE_RETURN, LINE_FEED

;; The diskette controller or drive 0 is bad.
;; Also: F3 (XTTR83)
DisketteMessage:
    .byte "601", CARRIAGE_RETURN, LINE_FEED
    .res $FEC59-*, $FF
.endif

.if VERSION <= 2

;; Sounds the speaker for 192 cycles, which the processor makes by itself, when the keyboard's buffer is full.
;; Keeps: AX, BX, CX
;; Also: ERROR_BEEP (PCTR81)
.proc BeepFull
    push ax
    push bx
    push cx
    mov bx, $00C0
    in al, BoardControl
    push ax
    NextCycle:
    and al, $FC
    out BoardControl, al
    mov cx, $0048                       ; half a cycle low
    WaitLow:
    loop WaitLow
    or al, 2
    out BoardControl, al
    mov cx, $0048                       ; and half a cycle high
    WaitHigh:
    loop WaitHigh
    dec bx
    jnz NextCycle
    pop ax
    out BoardControl, al
    pop cx
    pop bx
    pop ax
    ret
.endproc
.endif
