; retrocore: style=strict

;; The keyboard's services and its interrupt in the BIOSes of January 10, 1984 and of June 10, 1985.

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>; in the version of
;;     November 15, 1985 also 3 to set how fast keys repeat, 5 to put a key into the buffer, and $10 to $12, which are 0
;;     to 2 for all of the enhanced keyboard's keys, AL = 5 for function 3, BH = the time before a key repeats, 0 to 3;
;;     BL = how fast it repeats, 0 to 31, CX = the key for function 5
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key; AL =
;;     <ShiftState> for function 2, or 0 for function 5, or 1 when the buffer is full
;; Keeps: BX, DS
;; Also: KEYBOARD_IO_1 (PCAT86)
.proc KeyboardServices
    sti
    push ds
    push bx
    call SetDataSegment
    or ah, ah
    jz WaitForKey
    dec ah
    jz LookAtKey
    dec ah
    jz ReadShiftState
    pop bx
    pop ds
    iret
    WaitForKey:
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]             ; none yet
    jne Look
    mov ax, $9002
    int $15                             ; another task may run until a key comes
    TakeKey:
    sti
    nop
    Look:
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]             ; is there one now?
    push bx
    pushf

    ; The lock keys' lights may not be right yet.
    call GetLights
    mov bl, [KeyboardLights]
    xor bl, al
.if VERSION = 2
    and bl, LIGHTS
.else
    and bl, 7
.endif
    jz LightsGood
    call SetLights
    cli
    LightsGood:
    popf
    pop bx
    jz TakeKey                          ; no: wait on
    mov ax, [bx]
    call AdvanceKeyPointer
    mov [KeyBufferHead], bx
    pop bx
    pop ds
    iret
    LookAtKey:
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    mov ax, [bx]
    pushf
    push ax
    call GetLights
    mov bl, [KeyboardLights]
    xor bl, al
.if VERSION = 2
    and bl, LIGHTS
.else
    and bl, 7
.endif
    jz KeySeen
    call SetLights
    KeySeen:
    pop ax
    popf
    sti
    pop bx
    pop ds

    ; It drops the flags that the interrupt saved, so that the caller sees the zero flag.
    retf 2
    ReadShiftState:
    mov al, [ShiftState]
    pop bx
    pop ds
    iret
.endproc

;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCAT86)
.proc AdvanceKeyPointer
    inc bx
    inc bx
    cmp bx, [KeyBufferEnd]
    jne Done
    mov bx, [KeyBufferStart]
    Done:
    ret
.endproc

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Del start the machine again. The keyboard's answers to what the
;; BIOS sends it come here too.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: KB_INT_1 (PCAT86)
.proc KeyboardInterrupt
    sti
    push bp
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

    ; The keyboard waits while this goes on.
    mov al, KEYBOARD_OFF
    call SendKeyboardCommand
    cli
    sub cx, cx
    ;; Also: KB_INT_01 (PCAT86)
    WaitUntilTaken:
    in al, KeyboardController
    test al, INPUT_FULL
    loopne WaitUntilTaken
    in al, KeyboardData
.if VERSION = 2
    ; Interrupt $15 lets a program see the scan code first, and change it. It clears the carry to keep the key for
    ; itself.
    mov ah, $4F
    stc
    int $15
    jc TakeCode
    jmp Return
    ;; Also: KB_INT_02 (PCAT86)
    TakeCode:
.endif
    sti

    ; The keyboard's own answers: it wants the last byte again, or it has taken it.
    cmp al, KEYBOARD_WANTS_AGAIN
    je AskedAgain
    cmp al, KEYBOARD_ACKNOWLEDGES
    jnz CheckLights
    cli
    or byte [KeyboardLights], ACKNOWLEDGED
    jmp Return
    ;; Also: KB_INT_4 (PCAT86)
    AskedAgain:
    cli
    or byte [KeyboardLights], RESEND_ASKED
    jmp Return
    ; The lock keys' lights may not show <ShiftState>, which programs change too.
    ;; Also: KB_INT_2 (PCAT86)
    CheckLights:
    push ax
    call GetLights
    mov bl, [KeyboardLights]
    xor bl, al
.if VERSION = 2
    and bl, LIGHTS
.else
    and bl, 7
.endif
    jz LightsGood
    call EndAndSetLights
    LightsGood:
    pop ax
    mov ah, al
    cmp al, KEYBOARD_OVERRUN            ; the keyboard's own buffer was full
    jnz HandleKey
    jmp OtherKeys::BufferFull
.if VERSION = 2
    ;; Also: K_TAB1 (PCAT86)
    CursorKeys:
    .byte 72, 80, 82, 83, 75, 77
    .byte 73, 81, 71, 79
.endif
    HandleKey:
    and al, $7F
    push cs
    pop es
.if VERSION = 2
    test byte [KeyboardType], READING_IDENTITY+FIRST_IDENTITY_SEEN
    jz NotIdentity
    jns SecondIdentity
    cmp ah, IDENTITY_FIRST
    jne EndIdentity
    or byte [KeyboardType], FIRST_IDENTITY_SEEN
    ;; Also: RST_RD_ID (PCAT86)
    EndIdentity:
    and byte [KeyboardType], <(~READING_IDENTITY)
    jmps EndEnhanced
    ;; Also: TST_ID_2 (PCAT86)
    SecondIdentity:
    and byte [KeyboardType], <(~FIRST_IDENTITY_SEEN) ; the second one
    cmp ah, IDENTITY_SECOND
    jne EndEnhanced
    or byte [KeyboardType], 1
    test byte [KeyboardType], NUM_LOCK_WANTED
    jz EndEnhanced
    or byte [ShiftState], NUM_LOCK_ON   ; the startup wanted Num Lock on
    call EndAndSetLights
    jmps EndKey
    ; The code after the keyboard's hidden code is a cursor key's.
    ;; Also: NOT_ID (PCAT86)
    NotIdentity:
    test byte [KeyboardType], 2
    jz TryHiddenCode
    and byte [KeyboardType], $FD
    cmp al, $52
    je NotInsert
    test ah, $80
    jnz EndKey
    ;; Also: NOT_I (PCAT86)
    NotInsert:
    mov di, CursorKeys-ROM_BASE
    mov cx, $000A
    repne
    scasb
    jne TryF11
    test byte [ShiftKeysDown], PAUSED
    jz NoPause
    and byte [ShiftKeysDown], <(~PAUSED)
    ;; Also: DO_EXT (PCAT86)
    EndEnhanced:
    jmps EndKey
    ;; Also: N_HLD (PCAT86)
    NoPause:
    test byte [ShiftState], ALT_DOWN
    jz TryCtrl
    test byte [ShiftState], CTRL_DOWN
    jz EndKey                           ; Alt alone does nothing with a cursor key
    cmp al, $53
    jne EndKey
    jmp WithAlt
    ;; Also: NOT_ALT (PCAT86)
    TryCtrl:
    test byte [ShiftState], CTRL_DOWN
    jnz CtrlCursorKey
    cmp al, $52
    jne CursorKey
    mov al, ah
    mov ah, INSERT_DOWN
    test al, $80
    jnz InsertUp
    jmp ToggleLock
    ;; Also: B_C (PCAT86)
    InsertUp:
    jmp LockKeyUp
    ;; Also: N_INS (PCAT86)
    CursorKey:
    jmp OtherKeys::KeypadKey
    ;; Also: CTL_ON (PCAT86)
    CtrlCursorKey:
    cmp cl, 5
    ja EndKey                           ; only the first ones do something with Ctrl
    jmp OtherKeys::TranslateCtrl
    ;; Also: NOT_LC_HC (PCAT86)
    TryHiddenCode:
    cmp ah, $E0                         ; the mark before the code of a key that older keyboards don't have
    jne TryF11
    or byte [KeyboardType], 3
    ;; Also: EXIT (PCAT86)
    EndKey:
    jmp Return
    ;; Also: NOT_CUR (PCAT86)
    TryF11:
    cmp ah, $D9
    jne TryF12
    mov cl, $85
    jmps ExtraFunctionKey
    ;; Also: T_F12 (PCAT86)
    TryF12:
    cmp ah, $DA
    jne TrySystemKey
    mov cl, $86
    ;; Also: DO_FN (PCAT86)
    ExtraFunctionKey:
    cmp ah, $D7
    je EndKey
    cmp ah, $D8
    je EndKey
    test byte [ShiftKeysDown], PAUSED
    jz HaveFunctionKey
    and byte [ShiftKeysDown], <(~PAUSED)
    jmps EndKey
    ;; Also: N_HLD1 (PCAT86)
    HaveFunctionKey:
    mov ah, cl
    test byte [ShiftState], ALT_DOWN
    jz TryCtrlFunction
    add ah, 6                           ; 6 more than without a shift key
    jmps StoreFunction
    ;; Also: T_CTL (PCAT86)
    TryCtrlFunction:
    test byte [ShiftState], CTRL_DOWN
    jz TryShiftFunction
    add ah, 4                           ; 4 more
    jmps StoreFunction
    ;; Also: T_SHF (PCAT86)
    TryShiftFunction:
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz StoreFunction
    add ah, 2                           ; 2 more
    ;; Also: SET_FN (PCAT86)
    StoreFunction:
    sub al, al
    jmp OtherKeys::Store
    ;; Also: T_SYS_KEY (PCAT86)
    TrySystemKey:
.endif

    ; The System key has nothing but interrupt $15.
    cmp al, SYSTEM_KEY
    jnz FindShiftKey
    test ah, $80
    jnz SystemKeyUp
    test byte [ShiftKeysDown], SYSTEM_KEY_DOWN ; it is only repeating
    jnz EndKeyToo
    or byte [ShiftKeysDown], SYSTEM_KEY_DOWN
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    mov ax, $8500
    sti
    int $15
    jmp Leave
    EndKeyToo:
    jmp Return
    SystemKeyUp:
    and byte [ShiftKeysDown], <(~SYSTEM_KEY_DOWN)
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    mov ax, $8501
    sti
    int $15
    jmp Leave
    FindShiftKey:
    mov di, ShiftKeys-ROM_BASE
    mov cx, 8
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
    jz ShiftKeyDown
    jmps ShiftKeyUp
    ShiftKeyDown:
    cmp ah, SCROLL_LOCK_DOWN
    jae LockKey

    ; Shift, Ctrl or Alt: it is on while the key is down.
    or [ShiftState], ah
    jmp Return
    LockKey:
    test byte [ShiftState], CTRL_DOWN
.if VERSION = 2
    jnz OtherKey
.else
    jz TryInsert
    jmps OtherKey
    nop
    TryInsert:
.endif
    cmp al, INSERT_KEY
    jnz ToggleLock
    test byte [ShiftState], ALT_DOWN
.if VERSION = 2
    jnz OtherKey
.else
    jz InsertKey
    jmps OtherKey
    nop
    InsertKey:
.endif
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
    ; It is only repeating.
    ToggleLock:
    test [ShiftKeysDown], ah
    jz Toggle
    jmps Return
    ;; Also: K22A0 (PCAT86)
    Toggle:
    or [ShiftKeysDown], ah
    xor [ShiftState], ah
    test ah, CAPS_LOCK_DOWN+NUM_LOCK_DOWN+SCROLL_LOCK_DOWN
    jz AfterLights
    push ax
    call EndAndSetLights
    pop ax
    AfterLights:
    cmp al, INSERT_KEY
    jne Return
.if VERSION = 2
    mov ax, INSERT_KEY*HIGH
.else
    mov ax, INSERT_KEY*256
.endif
    jmp OtherKeys::StoreKey
    ShiftKeyUp:
    cmp ah, SCROLL_LOCK_DOWN
    jae LockKeyUp
    not ah
    and [ShiftState], ah
    cmp al, $B8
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
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    Leave:
    cli
    pop es
    pop ds
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    iret
    NotPaused:
    test byte [ShiftState], ALT_DOWN
    jnz WithAlt
    jmp OtherKeys
    WithAlt:
    test byte [ShiftState], CTRL_DOWN
    jz AltKey
.if VERSION = 2
    ; With Ctrl and Alt, Num Lock and Scroll Lock do nothing.
    cmp al, NUM_LOCK_KEY
    je Return
    cmp al, SCROLL_LOCK_KEY
    je Return
.endif

    ; Ctrl, Alt and Del. <TestProcessor> and what follows tell a restart by <RestartFlag>.
    cmp al, DELETE_KEY
    jne AltKey
    mov word [RestartFlag], $1234
    jmp TestProcessor
.endproc

;; The scan codes of the keypad's digits, from 0 to 9, and then those of the letters: from Q to P, from A to L and from
;; Z to M.
;; Also: K30 (PCAT86)
KeypadDigits:
.if VERSION = 2
    .byte 82, 79, 80, 81, 75, 76
    .byte 77, 71, 72, 73
    .byte 16, 17, 18, 19, 20, 21
    .byte 22, 23, 24, 25, 30, 31
    .byte 32, 33, 34, 35, 36, 37
    .byte 38, 44, 45, 46, 47, 48
.else
    .byte 82, 79, 80, 81, 75, 76, 77
    .byte 71, 72, 73
    .byte 16, 17, 18, 19, 20, 21, 22, 23
    .byte 24, 25, 30, 31, 32, 33, 34, 35
    .byte 36, 37, 38, 44, 45, 46, 47, 48
.endif
    .byte 49, 50

;; A key while Alt is down, in <KeyboardInterrupt>.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment; in the version of November 15, 1985 also BL =
;;     <ShiftState>, BH = <KeyboardType>
;; Also: K31 (PCAT86)
.proc AltKey
    cmp al, 57                          ; the space bar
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
.if VERSION = 2
    jmp KeyboardInterrupt::Return
.else
    jmps KeyboardInterrupt::Return
.endif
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
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment; in the version of November 15, 1985 also BL =
;;     <ShiftState>, BH = <KeyboardType>
;; Also: K38 (PCAT86)
.proc OtherKeys
    test byte [ShiftState], CTRL_DOWN
    jz WithoutCtrl

    ; Ctrl and Break empty the buffer, and call interrupt $1B.
    cmp al, SCROLL_LOCK_KEY
    jne TryPause
    mov bx, [KeyBufferStart]
    mov [KeyBufferHead], bx
    mov [KeyBufferTail], bx
    mov byte [BreakPressed], $80
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    int $1B
    sub ax, ax                          ; then a key that is nothing goes in
    jmp StoreKey

    ; Ctrl and Num Lock stop the machine here, until another key's interrupt ends the pause.
    TryPause:
    cmp al, NUM_LOCK_KEY
    jne TryPrintToggle
    or byte [ShiftKeysDown], PAUSED
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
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
    jmp KeyboardInterrupt::Leave

    ; Ctrl and PrtSc: a program prints what the display shows from then on.
    TryPrintToggle:
    cmp al, 55
    jne TranslateCtrl
.if VERSION = 2
    mov ax, 114*HIGH
.else
    mov ax, 114*256
.endif
    jmp StoreKey
    TranslateCtrl:
    mov bx, CtrlCharacters-ROM_BASE
    cmp al, 59
    jb Translate
    mov bx, CtrlScanCodes-ROM_BASE
    jmp TranslateScan
    WithoutCtrl:
    cmp al, 71
    jae Keypad
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz Plain
    cmp al, 15
    jne TryPrintScreen
.if VERSION = 2
    mov ax, 15*HIGH
.else
    mov ax, 15*256
.endif
    jmps StoreKey

    ; PrtSc prints the screen.
    TryPrintScreen:
    cmp al, 55
    jne TryShiftFunction
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    push bp
    int 5
    pop bp
    jmp KeyboardInterrupt::ReturnAfterEnd

    ; Its function keys have scan codes only.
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
    KeypadKey:
    cmp al, 74                          ; the keypad's -
    je Minus
    cmp al, 78                          ; the keypad's +
    je Plus
    sub al, 71
    mov bx, KeypadScanCodes-ROM_BASE
    jmp TakeScan
    Minus:
.if VERSION = 2
    mov ax, 74*HIGH+'-'
.else
    mov ax, 74*256+'-'
.endif
    jmps StoreKey
    Plus:
.if VERSION = 2
    mov ax, 78*HIGH+'+'
.else
    mov ax, 78*256+'+'
.endif
    jmps StoreKey
    WithNumLock:
    test byte [ShiftState], LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz KeypadKey
    KeypadDigit:
    sub al, 70
    mov bx, KeypadCharacters-ROM_BASE
    jmps Translate
    Plain:
    cmp al, 59
    jb Lower
    mov al, 0
    jmps StoreKey
    Lower:
    mov bx, LowerCharacters-ROM_BASE

    ; The character comes from BX and AL, and the scan code is the key's.
    Translate:
    dec al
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
    cli
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    mov ax, $9102                       ; another task that waits for a key may go on
    int $15
    jmp KeyboardInterrupt::Leave
    TranslateScan:
    sub al, 59                          ; F1 is 0
    TakeScan:
    cs
    xlat
    mov ah, al
    mov al, 0
    jmps StoreKey
    BufferFull:
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
.if VERSION = 2
    mov cx, 678
    mov bl, 4
    call Beep
.else
    mov bx, $0082
    in al, BoardControl
    push ax
    NextCycle:
    and al, $FC
    jmps *+2
    out BoardControl, al
    mov cx, $00CE
    WaitLow:
    loop WaitLow
    or al, 2
    out BoardControl, al
    mov cx, $00E5
    WaitHigh:
    loop WaitHigh
    dec bx
    jnz NextCycle
    pop ax
    out BoardControl, al
.endif
    jmp KeyboardInterrupt::ReturnAfterEnd
.endproc

;; Sends a byte to the keyboard, three times if it must, and waits for <KeyboardInterrupt> to get the answer.
;; In: AL = the byte
;; Out: KeyboardLights = with <SEND_FAILED> when it didn't take the byte, interrupt = set
;; Keeps: AX, BX, CX
;; Also: SND_DATA (PCAT86)
.proc SendToKeys
    push ax
    push bx
    push cx
    mov bh, al
    mov bl, 3                           ; tries
    ;; Also: SD0 (PCAT86)
    Again:
    cli
    and byte [KeyboardLights], <(~(RESEND_ASKED+ACKNOWLEDGED))
    sub cx, cx
.if VERSION = 2
    WaitUntilTaken:
.else
    WaitUntilTaken:
.endif
    in al, KeyboardController
    test al, INPUT_FULL
.if VERSION = 2
    loopne WaitUntilTaken
.else
    loopne WaitUntilTaken
.endif
    mov al, bh
    out KeyboardData, al
    sti
    mov cx, $1A00
.if VERSION = 2
    WaitForAnswer:
    test byte [KeyboardLights], RESEND_ASKED+ACKNOWLEDGED
    jnz HaveAnswer
    loop WaitForAnswer
    NoAnswer:
.else
    ;; Also: SD1 (PCAT86)
    WaitForAnswer:
    test byte [KeyboardLights], RESEND_ASKED+ACKNOWLEDGED
    jnz HaveAnswer
    loop WaitForAnswer
    ;; Also: SD2 (PCAT86)
    NoAnswer:
.endif
    dec bl
    jnz Again
    or byte [KeyboardLights], SEND_FAILED
.if VERSION = 2
    jmps Done
    HaveAnswer:
    test byte [KeyboardLights], ACKNOWLEDGED ; it may want it again
    jz NoAnswer
    Done:
.else
    jmps Done
    HaveAnswer:
    test byte [KeyboardLights], ACKNOWLEDGED ; it may want it again
    jz NoAnswer
    Done:
.endif
    pop cx
    pop bx
    pop ax
    ret
.endproc

;; Ends the keyboard's interrupt, and makes the lights show <ShiftState>, for <KeyboardInterrupt>.
;; Out: interrupt = set, AX = changed
;; Also: SND_LED (PCAT86)
.proc EndAndSetLights
    cli
    test byte [KeyboardLights], LIGHTS_CHANGING ; an interrupt within this one
.if VERSION = 2
    jnz SetLights::Leave
.else
    jnz SetLights::Leave
.endif
    or byte [KeyboardLights], LIGHTS_CHANGING
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
.if VERSION = 2
    jmps SetLights::Send
.else
    jmps SetLights::Send
.endif
.endproc

;; Makes the keyboard's lights show <ShiftState>.
;; Out: interrupt = set, AX = changed
;; Also: SND_LED1 (PCAT86)
.proc SetLights
    cli
    test byte [KeyboardLights], LIGHTS_CHANGING
.if VERSION = 2
    jnz Leave
    or byte [KeyboardLights], LIGHTS_CHANGING
    Send:
.else
    jnz Leave
    or byte [KeyboardLights], LIGHTS_CHANGING
    Send:
.endif
    mov al, SET_LIGHTS
    call SendToKeys
    cli
    call GetLights
.if VERSION = 2
    and byte [KeyboardLights], <(~LIGHTS)
.else
    and byte [KeyboardLights], $F8
.endif
    or [KeyboardLights], al
    test byte [KeyboardLights], SEND_FAILED ; it isn't there, or it doesn't know the command
.if VERSION = 2
    jnz Failed
.else
    jnz Failed
.endif
    call SendToKeys
    cli
    test byte [KeyboardLights], SEND_FAILED
.if VERSION = 2
    jz Done
    Failed:
.else
    jz Done
    Failed:
.endif
    mov al, ENABLE_KEYBOARD             ; let it send keys again
    call SendToKeys
    cli
.if VERSION = 2
    Done:
    and byte [KeyboardLights], <(~(LIGHTS_CHANGING+SEND_FAILED))
    Leave:
.else
    Done:
    and byte [KeyboardLights], <(~(LIGHTS_CHANGING+SEND_FAILED))
    Leave:
.endif
    sti
    ret
.endproc

;; Makes the keyboard's lights from <ShiftState>.
;; Out: AL = the lights, as in <LIGHTS>
;; Also: MAKE_LED (PCAT86)
.proc GetLights
    push cx
    mov al, [ShiftState]
    and al, CAPS_LOCK_ON+NUM_LOCK_ON+SCROLL_LOCK_ON
    mov cl, 4
    rol al, cl                          ; bits 4 to 6 to 0 to 2
    and al, 7
    pop cx
    ret
.endproc

;; Sends a command to the keyboard's controller, once it has taken what came before.
;; In: AL = the command
;; Out: CX = what is left of 65,536 tries, interrupt = set
;; Keeps: AX
;; Also: SHIP_IT (PCAT86)
.proc SendKeyboardCommand
    push ax
    cli
    sub cx, cx
    ;; Also: S10 (PCAT86)
    WaitUntilTaken:
    in al, KeyboardController
    test al, INPUT_FULL
    loopne WaitUntilTaken
    pop ax
    out KeyboardController, al
    sti
    ret
.endproc
