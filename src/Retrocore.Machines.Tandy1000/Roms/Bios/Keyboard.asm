; retrocore: style=strict

;; The keyboard: interrupt $16 for programs, and interrupt 9 for Tandy's keyboard of 90 keys.

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key, AL =
;;     <ShiftState> for function 2
;; Keeps: BX, CX, SI, DI, DS
.proc KeyboardServices
    sti
    push bx
    push cx
    push si
    push di
    push ds
    pushf
    mov di, 6
    nop
    call CheckFunction
    jb BadKeyboardFunction
    cs
    jmp word [di+KeyboardFunctions-ROM_BASE]
.endproc

;; The three functions of <KeyboardServices>.
KeyboardFunctions:
    .word TakeKey-ROM_BASE, LookAtKey-ROM_BASE, ReadShiftState-ROM_BASE

;; Ends <KeyboardServices> for a function that it doesn't have.
.proc BadKeyboardFunction
    jmps EndWithFlags
    nop
.endproc

;; Function 0 of <KeyboardServices>.
.proc TakeKey
    cli
    mov si, [KeyBufferHead]
    cmp si, [KeyBufferTail]
    je NoKey
    mov ax, [si]
    inc si
    inc si
    cmp si, [KeyBufferEnd]
    jb HavePointer
    mov si, [KeyBufferStart]
    HavePointer:
    mov [KeyBufferHead], si
    sti
    jmps EndWithFlags

    ; The keyboard's interrupt gets its chance.
    NoKey:
    sti
    mov cx, 25
    Pause:
    loop Pause
    jmps TakeKey
.endproc

;; Function 1 of <KeyboardServices>. It ends with flags of its own, not the caller's.
.proc LookAtKey
    popf
    xor bx, bx
    cli
    mov si, [KeyBufferHead]
    cmp si, [KeyBufferTail]
    sti
    je NoKey
    mov ax, [si]

    ; Zero is clear.
    cmp bx, 1
    jmps Return
    nop

    ; Zero is set.
    NoKey:
    cmp bx, 0
    Return:
    jmps EndKeyboardServices
.endproc

;; Function 2 of <KeyboardServices>.
.proc ReadShiftState
    mov al, [ShiftState]
    ; Falls into <EndWithFlags>.
.endproc

;; Ends <KeyboardServices> with the caller's flags.
.proc EndWithFlags
    popf
    ; Falls into <EndKeyboardServices>.
.endproc

;; Ends <KeyboardServices> with the flags as they are.
.proc EndKeyboardServices
    pop ds
    pop di
    pop si
    pop cx
    pop bx
    retf 2
.if VERSION = 2
    .res $FE987-*, $FF
.else
    .res $FE987-*
.endif
.endproc

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Delete start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
.proc KeyboardInterrupt
.if VERSION = 2
    ; A program can choose a PC's keyboard.
    push ds
    cs
    mov ds, [DataSegment-ROM_BASE]
    test byte [BoardFlags], PC_KEYBOARD
    pop ds
    je TandyKeys
    jmp PcKeyboardInterrupt
    TandyKeys:
.endif
    call SaveRegisters
    push ax

    ; CH is <ShiftState> until the end, and CL <ShiftKeysDown>.
    mov ax, BIOS_DATA
    mov ds, ax
    mov ch, [ShiftState]
    mov cl, [ShiftKeysDown]
    mov dx, KeyboardData
    in al, dx

    ; $FF: the keyboard lost keys.
    cmp al, $FF
    jne HaveCode
    call Beep
    jmp EndKey

    ; The keys that change the shift state go their own ways.
    HaveCode:
    mov ah, al
    and al, $7F
    cmp al, CTRL_KEY
    jne NotCtrl
    jmp CtrlKey
    NotCtrl:
    cmp al, LEFT_SHIFT_KEY
    jne NotLeftShift
    jmp LeftShiftKey
    NotLeftShift:
    cmp al, RIGHT_SHIFT_KEY
    jne NotRightShift
    jmp RightShiftKey
    NotRightShift:
    cmp al, ALT_KEY
    jne NotAlt
    jmp AltKey
    NotAlt:
    cmp al, CAPS_LOCK_KEY
    jne NotCapsLock
    jmp CapsLockKey
    NotCapsLock:
    cmp al, NUM_LOCK_KEY
    jne NotNumLock
    jmp NumLockKey
    NotNumLock:
    cmp al, HOLD_KEY
    jne NotHold
    jmp HoldKey
    NotHold:
    cmp al, INSERT_KEY
    jne CheckPause
    mov al, ah
    jmps NotPaused

    ; While the machine is stopped, only Hold lets it go on. Ctrl can still go up, and another key that goes down
    ; clears the other bits of <ShiftKeysDown>.
    CheckPause:
    mov al, ah
    test cl, PAUSED
    je NotPaused
    cmp al, $9D
    jne NotCtrlUp
    and ch, <(~CTRL_DOWN)
    jmps Ignore
    NotCtrlUp:
    cmp al, 0
    jl Ignore
    and cl, 8
    Ignore:
    call EndKeyboardInterrupt
    jmp EndKey::StoreShiftState

    ; Insert goes up.
    NotPaused:
    cmp al, $D5
    jne NotInsertUp
    jmp InsertUp

    ; No other key does anything when it goes up.
    NotInsertUp:
    cmp al, 0
    jge KeyDown
    jmp EndKey

    ; The keypad, Down, Right, Break, Delete, Insert, Home, F11 and F12 are from $47 on.
    KeyDown:
    cmp al, FIRST_PAD_KEY
    jl MainKey
    jmp PadKey

    ; A key of the main block ends a character that is typed with Alt. Shift and Print print the screen.
    MainKey:
    mov byte [KeypadCode], 0
    cmp al, PRINT_KEY
    jne ChooseTable
    test ch, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    je ChooseTable
    jmp PrintScreenKey
    ChooseTable:
    lea bx, [PlainKeys-ROM_BASE]

    ; Caps Lock on, and a letter: Q to P, A to L, and Z to M.
    test ch, CAPS_LOCK_ON
    je CheckShift
    cmp al, 16
    jl CheckShift
    cmp al, 26
    jl CapsLetter
    cmp al, 30
    jl CheckShift
    cmp al, 39
    jl CapsLetter
    cmp al, 44
    jl CheckShift
    cmp al, 51
    jge CheckShift
    CapsLetter:
    lea bx, [ShiftedKeys-ROM_BASE]

    ; Shift takes the other one of the two tables.
    CheckShift:
    test ch, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    je CheckAlt
    cmp bx, ShiftedKeys-ROM_BASE
    jne Shifted
    lea bx, [PlainKeys-ROM_BASE]
    jmps CheckAlt
    Shifted:
    lea bx, [ShiftedKeys-ROM_BASE]

    ; Alt goes before Ctrl, and Ctrl before Shift.
    CheckAlt:
    test ch, ALT_DOWN
    je CheckCtrl
    lea bx, [AltKeys-ROM_BASE]
    jmps Translate
    CheckCtrl:
    test ch, CTRL_DOWN
    je Translate
    lea bx, [CtrlKeys-ROM_BASE]

    ; $FF: the key means nothing.
    Translate:
    call TranslateKey
    cmp al, $FF
    jne HaveCharacter
    jmps EndKey
    nop

    ; These have no character, so AH has what the table says and AL is 0: the arrows that the PC's keyboard has other
    ; keys for, and the function keys.
    HaveCharacter:
    cmp ah, 41
    je StoreScanCode
    cmp ah, 43
    je StoreScanCode
    cmp ah, CAPS_LOCK_KEY
    jg StoreScanCode
    test ch, CTRL_DOWN
    je NotWithCtrl

    ; With Ctrl, the digits, and some more.
    cmp ah, 1
    je StoreKey
    cmp ah, 7
    je StoreKey
    cmp ah, 11
    jbe StoreScanCode
    cmp ah, 13
    je StoreScanCode
    cmp ah, 15
    je StoreScanCode
    cmp ah, 39
    je StoreScanCode
    cmp ah, 40
    je StoreScanCode
    cmp ah, 51
    je StoreScanCode
    cmp ah, 52
    je StoreScanCode
    cmp ah, 53
    je StoreScanCode
    cmp ah, PRINT_KEY
    je StoreScanCode
    NotWithCtrl:
    test ch, ALT_DOWN
    je NotWithAlt

    ; With Alt all but the space bar, and Shift and Tab.
    cmp ah, 57
    je StoreKey
    jmps StoreScanCode
    NotWithAlt:
    cmp ah, 15
    jne MaybeAlt
    cmp al, 15
    je StoreScanCode
    MaybeAlt:
    test ch, ALT_DOWN
    je StoreKey
    ; Falls into <StoreScanCode>.
.endproc

;; Stores a key without a character, and ends <KeyboardInterrupt>.
;; In: AL = the scan code
.proc StoreScanCode
    mov ah, al
    xor al, al
    ; Falls into <StoreKey>.
.endproc

;; Stores a key, and ends <KeyboardInterrupt>. <KeyRoutine> gets it first, when there is one, and can keep it from the
;; buffer.
;; In: AH = the scan code, AL = the character, CX = the shift state
.proc StoreKey
    mov bx, KeyRoutine
    mov dx, [bx]
    or dx, [bx+2]
    je Store
    callf [bx]
    jb EndKey
    Store:
    call PutKey
    ; Falls into <EndKey>.
.endproc

;; Ends <KeyboardInterrupt>: lets the keyboard go on, and stores the shift state.
;; In: CX = the shift state
.proc EndKey
    call EndKeyboardInterrupt
.if VERSION = 1
    ; While the machine is stopped it waits here, until Hold turns the bit off.
    test cl, PAUSED
    je StoreShiftState
    mov [ShiftState], ch
    mov [ShiftKeysDown], cl
    Paused:
    test byte [ShiftKeysDown], PAUSED
    je Continue
    sti
    jmps Paused
    Continue:
    cli
    jmps LeaveKeyboardInterrupt
.endif
    StoreShiftState:
    mov [ShiftState], ch
    mov [ShiftKeysDown], cl
    ; Falls into <LeaveKeyboardInterrupt>.
.endproc

;; Ends <KeyboardInterrupt>.
.proc LeaveKeyboardInterrupt
    pop ax
    jmp RestoreRegisters
.endproc

;; Ctrl went down or up. Down it takes Shift's place.
;; In: AH = the scan code, CX = the shift state
.proc CtrlKey
    cmp ah, CTRL_KEY
    jne Up
    or ch, CTRL_DOWN
    and ch, <(~(LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN))
    jmps EndKey
    Up:
    and ch, <(~CTRL_DOWN)
    jmps EndKey
.endproc

;; The left Shift went down or up.
;; In: AH = the scan code, CX = the shift state
.proc LeftShiftKey
    cmp ah, LEFT_SHIFT_KEY
    jne Up
    or ch, LEFT_SHIFT_DOWN
    jmps EndKey
    Up:
    and ch, <(~LEFT_SHIFT_DOWN)
    jmps EndKey
.endproc

;; The right Shift went down or up.
;; In: AH = the scan code, CX = the shift state
.proc RightShiftKey
    cmp ah, RIGHT_SHIFT_KEY
    jne Up
    or ch, RIGHT_SHIFT_DOWN
    jmps EndKey
    Up:
    and ch, <(~RIGHT_SHIFT_DOWN)
    jmps EndKey
.endproc

;; Alt went down or up. Down it takes Shift's place and begins a new character from the keypad, and up it ends that.
;; In: AH = the scan code, CX = the shift state
.proc AltKey
    cmp ah, ALT_KEY
    jne Up
    or ch, ALT_DOWN
    mov byte [KeypadCode], 0
    and ch, <(~(LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN))
    jmps EndKey
    Up:
    and ch, <(~ALT_DOWN)
    cmp byte [KeypadCode], 0
    je None
    xor ax, ax
    mov al, [KeypadCode]
.if VERSION = 2
    jmps StoreKey
.else
    jmp StoreKey
.endif
    None:
    jmps EndKey
.endproc

;; Caps Lock locks or unlocks. The keyboard sends the key's code for down when it locks, and the one for up when it is
;; pressed again.
;; In: AH = the scan code, CX = the shift state
.proc CapsLockKey
    cmp ah, CAPS_LOCK_KEY
    jne Up
    test cl, CAPS_LOCK_DOWN
    jne Done
    or cl, CAPS_LOCK_DOWN
    test ch, CAPS_LOCK_ON
    jne TurnOff
    or ch, CAPS_LOCK_ON
.if VERSION = 2
    Done:
    jmps EndKey
.else
    Done:
    jmp EndKey
.endif
    TurnOff:
    and ch, <(~CAPS_LOCK_ON)
.if VERSION = 2
    jmps EndKey
.else
    jmp EndKey
.endif
    Up:
    and ch, <(~CAPS_LOCK_ON)
    and cl, <(~CAPS_LOCK_DOWN)
    jmp EndKey
.endproc

;; Num Lock locks or unlocks, like <CapsLockKey>. With Ctrl it doesn't lock.
;; In: AH = the scan code, CX = the shift state
.proc NumLockKey
    cmp ah, NUM_LOCK_KEY
    jne Up
    test ch, CTRL_DOWN
    je WithoutCtrl
    jmp EndKey
    WithoutCtrl:
    or cl, NUM_LOCK_DOWN
    test ch, NUM_LOCK_ON
    jne TurnOff
    or ch, NUM_LOCK_ON
    jmp EndKey
    TurnOff:
    and ch, <(~NUM_LOCK_ON)
    jmp EndKey

    ; Pressed again: it unlocks.
    Up:
    and ch, <(~NUM_LOCK_ON)
    and cl, <(~NUM_LOCK_DOWN)
    jmp EndKey
.endproc

;; Hold went down or up. In the 1000 SX, bit 1 of <ShiftKeysDown> says that it is down.
;; In: AH = the scan code, CX = the shift state
.proc HoldKey
    cmp ah, HOLD_KEY
.if VERSION = 2
    jne Up
    test cl, HOLD_DOWN

    ; It turns the pause on, and off the next time.
    jne Done
    or cl, HOLD_DOWN
    xor cl, PAUSED
    call EndKeyboardInterrupt
    mov [ShiftState], ch
    mov [ShiftKeysDown], cl

    ; The machine waits here, while other keys interrupt, until Hold turns the bit off.
    Paused:
    test byte [ShiftKeysDown], PAUSED
    je Continue
    sti
    jmps Paused
    Continue:
    cli
    jmp LeaveKeyboardInterrupt
    Up:
    and cl, <(~HOLD_DOWN)
.else
    jne Up

    ; It ends a pause.
    test cl, PAUSED
    je NotPaused
    and cl, <(~PAUSED)
    jmp EndKey

    ; It turns the bit of a PC's Scroll Lock over, and stops the machine when that goes on.
    NotPaused:
    test cl, SCROLL_LOCK_DOWN
    jne CapsLockKey::Done
    or cl, SCROLL_LOCK_DOWN
    test ch, SCROLL_LOCK_ON
    jne TurnOff
    or ch, SCROLL_LOCK_ON
    jmps Pause
    nop

    ; Never gets here: with one of these keys it would stop the machine as well.
    test ch, CTRL_DOWN
    je WithoutCtrl
    Pause:
    or cl, PAUSED
    jmp EndKey
    WithoutCtrl:
    test ch, ALT_DOWN
    je WithoutAlt
    jmps Pause
    WithoutAlt:
    test ch, RIGHT_SHIFT_DOWN
    je WithoutRightShift
    jmps Pause
    WithoutRightShift:
    test ch, LEFT_SHIFT_DOWN
    je TurnOff
    jmps Pause
    TurnOff:
    and ch, <(~SCROLL_LOCK_ON)
    jmp EndKey
    Up:
    and cl, <(~SCROLL_LOCK_DOWN)
    and ch, <(~SCROLL_LOCK_ON)
.endif
    Done:
    jmp EndKey
.endproc

;; Insert went up. It was the plus if Num Lock and Shift said so.
;; In: CX = the shift state
.proc InsertUp
    test ch, NUM_LOCK_ON
    jne WithNumLock
    test ch, ALT_DOWN+CTRL_DOWN+LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
.if VERSION = 2
    jne Done
.else
    jne OldDisketteServices
.endif
    Clear:
    and cl, <(~INSERT_DOWN)
    jmp EndKey
    WithNumLock:
    test ch, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne Clear
.if VERSION = 2
    Done:
    jmp EndKey
    .res $FEC59-*, $FF
.endif
.endproc

;; Where an IBM PC has its <DisketteServices>.
.proc OldDisketteServices
.if VERSION = 2
    jmp DisketteServices
.else
    jmp EndKey
.endif
.endproc

;; A key of the cursor's, the keypad, F11, F12, Break or Delete went down.
;; In: AL = the scan code, AH = the same, CX = the shift state
.proc PadKey
    ; With Ctrl, Break is itself, and Delete with Alt starts the machine again.
    test ch, CTRL_DOWN
    je WithoutCtrl
    cmp al, 84
    jne NotBreak
    jmp BreakKey
    NotBreak:
    cmp al, 83
    jne WithCtrl
    test ch, ALT_DOWN
    je WithCtrl
    jmp RestartMachine
    WithCtrl:
    lea bx, [KeypadCtrl-ROM_BASE]
    jmp Translate
    WithoutCtrl:
    test ch, ALT_DOWN
    je WithoutAlt
    cmp al, 83
    jne WithAlt
    test ch, CTRL_DOWN
    je WithAlt
    jmp RestartMachine

    ; With Alt, digits make a character's code. The second test for $4E finds nothing after the first.
    WithAlt:
    cmp al, 74
    je AltCode
    cmp al, 78
    je AltCode
    cmp al, 84
    je ScrollLock
    cmp al, 83
    jge AltCode
    cmp al, 78
    je Done
    mov dx, ax

    ; The code so far, times 10, and the new digit.
    xor ax, ax
    mov al, [KeypadCode]
    shl ax, 1
    push ax
    shl ax, 1
    shl ax, 1
    pop bx
    add ax, bx
    push ax
    mov ax, dx
    lea bx, [KeypadDigits-ROM_BASE]
    sub al, 70
    call TranslateKey
    sub al, '0'
    xor ah, ah
    pop dx
    add dx, ax
    mov [KeypadCode], dl
    Done:
    jmp EndKey

    ; Alt and Break is a PC's Scroll Lock.
    ScrollLock:
    cmp al, 84
    jne NeverUp
    or cl, SCROLL_LOCK_DOWN
    test ch, SCROLL_LOCK_ON
    jne TurnOff
    or ch, SCROLL_LOCK_ON
    jmp EndKey
    TurnOff:
    and ch, <(~SCROLL_LOCK_ON)
    jmp EndKey
    NeverUp:
    and cl, <(~SCROLL_LOCK_DOWN)
    jmp EndKey

    ; The others have scan codes of their own.
    AltCode:
    lea bx, [KeypadAlt-ROM_BASE]
    sub al, 70
    call TranslateKey
    cmp al, $FF
    jne FarStore
    jmp EndKey
    FarStore:
    jmp StoreScanCode

    ; Num Lock and Shift take each other back for the digits. For Down, Right, Home, F11 and F12 only Shift counts.
    WithoutAlt:
    test ch, NUM_LOCK_ON
    jne WithNumLock
    cmp al, 74
    je NotDigit
    cmp al, 78
    je NotDigit
    cmp al, 88
    jge NotDigit
    jmps CheckShift
    NotDigit:
    test ch, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne Cursor
    jmps Digits
    CheckShift:
    test ch, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne Digits

    ; Insert turns its bit over. In version 1 the keypad's 0 does it.
    Cursor:
    lea bx, [KeypadCursor-ROM_BASE]
.if VERSION = 2
    cmp al, 85
.else
    cmp al, 82
.endif
    jne Translate
    or cl, INSERT_DOWN
    test ch, INSERT_ON
    jne InsertOff
    or ch, INSERT_ON
    jmps Translate
    InsertOff:
    and ch, <(~INSERT_ON)
    jmps Translate
    WithNumLock:
    test ch, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jne Cursor
    Digits:
    lea bx, [KeypadDigits-ROM_BASE]

    ; $FF: the key means nothing.
    Translate:
    sub al, 70
    call TranslateKey
    cmp al, $FF
    jne HaveCharacter
    jmp EndKey

    ; In <KeypadDigits> these are scan codes: Down, Right, Break's 0, Home, F11 and F12.
    HaveCharacter:
    cmp bx, KeypadDigits-ROM_BASE
    jne NotFromDigits
    cmp al, 80
    je FarStoreScanCode
    cmp al, 77
    je FarStoreScanCode
    cmp al, 0
    je FarStoreScanCode
    cmp al, 71
    je FarStoreScanCode
    cmp al, $98
    je FarStoreScanCode
    cmp al, $99
    je FarStoreScanCode
    FarStoreKey:
    jmp StoreKey

    ; In the other tables only these are characters.
    NotFromDigits:
    cmp al, 92
    je FarStoreKey
    cmp al, 124
    je FarStoreKey
    cmp al, 126
    je FarStoreKey
    cmp al, 96
    je FarStoreKey
    cmp al, 13
    je FarStoreKey
    cmp al, 94
    je FarStoreKey
    cmp al, 60
    je FarStoreKey
    cmp al, 35
    je FarStoreKey
    cmp al, 123
    je FarStoreKey
    cmp al, 125
    je FarStoreKey
    cmp al, 10
    je FarStoreKey
    FarStoreScanCode:
    jmp StoreScanCode
.endproc

;; Ctrl, Alt and Delete: starts the machine again with <WARM_START>.
.proc RestartMachine
    mov bx, RestartFlag
    mov word [bx], WARM_START
    call EndKeyboardInterrupt
    jmp PowerOn
.endproc

;; Ctrl and Break: empties the keyboard's buffer, calls interrupt $1B, and stores a 0.
;; In: CX = the shift state
.proc BreakKey
    mov ax, [KeyBufferStart]
    mov [KeyBufferHead], ax
    mov [KeyBufferTail], ax
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    mov bx, BreakPressed
    mov byte [bx], $80
    pop ds
    int $1B
    xor ax, ax
    call PutKey
    jmp EndKey
.endproc

;; Shift and Print: prints the screen, if the keyboard's buffer has room.
.proc PrintScreenKey
    call EndKeyboardInterrupt
    call CheckBufferRoom
    jb Done
    int 5
    Done:
    jmp LeaveKeyboardInterrupt
.endproc

;; Puts a key into the keyboard's buffer, or beeps when that is full.
;; In: AX = the key
;; Keeps: BX, CX
.proc PutKey
    cli
    call CheckBufferRoom
    jb Full
    mov si, [KeyBufferTail]
    mov [si], ax
    inc si
    inc si
    cmp si, [KeyBufferEnd]
    jb Store
    mov si, [KeyBufferStart]
    Store:
    mov [KeyBufferTail], si
    ret
    Full:
    sti
    call Beep
    ret
.endproc

;; Out: carry = set when the keyboard's buffer has no room, SI = where <KeyBufferTail> would go next
;; Keeps: AX, BX, CX, DX, DI
.proc CheckBufferRoom
    mov si, [KeyBufferTail]
    inc si
    inc si
    cmp si, [KeyBufferEnd]
    jb Compare
    mov si, [KeyBufferStart]
    Compare:
    cmp si, [KeyBufferHead]
    je Full
    clc
    jmps Return
    Full:
    stc
    Return:
    ret
.endproc

;; In: BX = one of the tables below, AL = the key's place in it, from 1
;; Out: AL = the table's byte
;; Keeps: BX, CX, DX, SI, DI, DS
.proc TranslateKey
    push ds
    push ax
    mov ax, cs
    mov ds, ax
    pop ax
    dec al
    xlat
    pop ds
    ret
.endproc

;; Clears the keyboard, so that it can send its next code, and lets the next interrupt come once the caller turns
;; interrupts on again.
;; Keeps: AH, BX, CX, SI, DI
.proc EndKeyboardInterrupt
    cli
    mov dx, BoardControl
    in al, dx
    or al, $80
    out dx, al
    and al, $7F
    out dx, al
    mov al, END_OF_INTERRUPT
    mov dx, InterruptControl
    out dx, al
    ret
.endproc

;; The characters of the keys 1 to 70, and scan codes for those that have none: the function keys, Up and Left. $FE is a
;; key that is dealt with elsewhere, and $FF one that means nothing.
PlainKeys:
    .byte $1B, "1234567890-=", $08, $09, "qwertyuiop[]", $0D, $FE, "asdfghjkl;", $27
    .byte 'H', $FE, "Kzxcvbnm,./", $FE, $10, $FE, ' ', $FE, ";<=>?@ABCD", $FE, $FE

;; The same with Shift.
ShiftedKeys:
    .byte $1B, "!@#$%^&*()_+", $08, $0F, "QWERTYUIOP{}", $0D, $FF, "ASDFGHJKL:", '"'
    .byte $85, $FF, $87, "ZXCVBNM<>?", $FF, $FE, $FF, ' ', $FF, "TUVWXYZ[\]", $FF
    .byte $FE

;; The same with Ctrl. Codes above $83 are Tandy's own.
CtrlKeys:
    .byte $1B, $E1, $03, $E3, $E4, $E5, $1E, $E7, $E8, $E9, $E0, $1F, $F5, $7F
    .byte $8D, $11, $17, $05, $12, $14, $19, $15, $09, $0F, $10, $1B, $1D, $0A
    .byte $FF, $01, $13, $04, $06, $07, $08, $0A, $0B, $0C, $F6, $F7, $90, $FF
    .byte $73, $1A, $18, $03, $16, $02, $0E, $0D, $F9, $FA, $FB, $FF, $72, $FF
    .byte $20, $FF, $5E, $5F, $60, $61, $62, $63, $64, $65, $66, $67, $FF, $FE

;; The scan codes of the keys 1 to 70 with Alt.
AltKeys:
    .byte $8B, $78, $79, $7A, $7B, $7C, $7D, $7E, $7F, $80, $81, $82, $83, $8C
    .byte $8E, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $EB, $F0, $8F
    .byte $FF, $1E, $1F, $20, $21, $22, $23, $24, $25, $26, $F8, $F1, $91, $FF
    .byte $92, $2C, $2D, $2E, $2F, $30, $31, $32, $89, $8A, $F2, $FF, $46, $FF
    .byte $20, $FF, $68, $69, $6A, $6B, $6C, $6D, $6E, $6F, $70, $71, $FF, $FE

;; The keys 71 to 95 as characters, or their scan codes: 7, 8, 9, Down, 4, 5, 6, Right, 1, 2, 3, 0, the minus on
;; Delete, Break, the plus on Insert, the point, Enter, Home, F11, F12 and five codes that no key has.
KeypadDigits:
    .byte "789P456M1230-", $00, "+.", $0D, 'G', $98, $99, "^>@[]"

;; The same keys as the cursor's, or with Shift. Some are characters.
KeypadCursor:
    .byte $5C, $7E, $49, $86, $7C, $F3, $F4, $88, $4F, $60, $51, $9B, $53
    .byte $00, $52, $A1, $0D, $4A, $A2, $A3, $5E, $3C, $23, $7B, $7D

;; The same with Ctrl.
KeypadCtrl:
    .byte $93, $94, $84, $96, $95, $FC, $FD, $74, $75, $9A, $76, $9C, $9D
    .byte $00, $9F, $A4, $0A, $77, $AC, $AD, $A7, $A8, $A9, $AA, $AB

;; The same with Alt.
KeypadAlt:
    .byte $FE, $FE, $FE, $97, $FE, $FE, $FE, $EA, $FE, $FE, $FE, $FE, $9E
    .byte $FE, $A0, $A5, $8F, $A6, $B6, $B7, $AE, $AF, $45, $4C, $4E
.if VERSION = 2
    .res $FEFC7-*, $FF
.else
    .repeat 35
    .word $ADDE
.endrepeat
.endif
