; retrocore: style=strict

;; The keyboard's services and its interrupt in the BIOS of November 15, 1985, which also knows the enhanced keyboard of
;; 101 or 102 keys.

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
    push cx
    call SetDataSegment
    or ah, ah
    jz TakeKey
    dec ah
    jz LookAtKey
    dec ah
    jz ReadShiftState
    dec ah
    jz SetRepeat
    sub ah, 2                           ; 5?
    jnz TryEnhanced
    jmp PutKey
    TryEnhanced:
    sub ah, 11
    jz TakeEnhanced                     ; $10
    dec ah
    jz LookAtEnhanced                   ; $11
    dec ah
    jz ReadAllShifts
    ;; Also: K10_EXIT (PCAT86)
    Return:
    pop cx
    pop bx
    pop ds
    iret
    TakeEnhanced:
    call WaitForKey
    call MakeEnhancedKey
    jmps Return
    TakeKey:
    call WaitForKey
    call MakeStandardKey
    jc TakeKey
    jmps Return
    LookAtEnhanced:
    call PeekKey
    jz NoKey
    pushf
    call MakeEnhancedKey
    jmps HaveKey
    LookAtKey:
    call PeekKey
    jz NoKey
    pushf
    call MakeStandardKey
    jnc HaveKey
    popf
    call WaitForKey
    jmps LookAtKey
    HaveKey:
    popf
    NoKey:
    pop cx
    pop bx
    pop ds

    ; It drops the flags that the interrupt saved, so that the caller sees the zero flag.
    retf 2

    ; The System key goes to bit 7, and the right Ctrl and Alt to bits 2 and 3. Bits 0, 1 and 4 to 6 stay.
    ReadAllShifts:
    mov ah, [ShiftKeysDown]
    and ah, SYSTEM_KEY_DOWN
    mov cl, 5
    shl ah, cl
    mov al, [ShiftKeysDown]
    and al, %01110011
    or ah, al
    mov al, [KeyboardType]
    and al, %00001100
    or ah, al
    ReadShiftState:
    mov al, [ShiftState]
    jmps Return
    SetRepeat:
    cmp al, 5                           ; only its first form is there
    jne Return
    test bl, $E0
    jnz Return
    test bh, $FC
    jnz Return
    mov al, $F3
    call SendToKeys
    mov cx, 5
    shl bh, cl                          ; to bits 5 and 6
    mov al, bl
    or al, bh
    call SendToKeys
    jmps Return
    PutKey:
    push si
    cli
    mov bx, [KeyBufferTail]
    mov si, bx
    call AdvanceKeyPointer
    cmp bx, [KeyBufferHead]
    je NoRoom
    mov [si], cx
    mov [KeyBufferTail], bx
    sub al, al
    jmps PutDone
    nop
    NoRoom:
    mov al, 1
    PutDone:
    sti
    pop si
    jmp Return
.endproc

;; Waits for a key and takes it from the keyboard's buffer.
;; Out: AX = the key, BX = <KeyBufferHead>
;; Also: K1S (PCAT86)
.proc WaitForKey
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    jne Look
    mov ax, $9002
    int $15                             ; another task may run until a key comes
    LetKeysIn:
    sti
    nop
    Look:
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    push bx
    pushf

    ; The lock keys' lights may not be right yet.
    call GetLights
    mov bl, [KeyboardLights]
    xor bl, al
    and bl, 7
    jz LightsGood
    call SetLights
    cli
    LightsGood:
    popf
    pop bx
    jz LetKeysIn                        ; no key
    mov ax, [bx]
    call AdvanceKeyPointer
    mov [KeyBufferHead], bx
    ret
.endproc

;; Looks at the next key in the keyboard's buffer.
;; Out: AX = the key, zero = set when there is none, BX = <KeyBufferHead>
;; Also: K2S (PCAT86)
.proc PeekKey
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    mov ax, [bx]
    pushf
    push ax
    call GetLights
    mov bl, [KeyboardLights]
    xor bl, al
    and bl, 7
    jz LightsGood
    call EndAndSetLights
    LightsGood:
    pop ax
    popf
    sti
    ret
.endproc

;; Makes a key of the buffer what the functions $10 and $11 give: a character $F0, the mark of a key that only they
;; give, becomes 0.
;; In: AX = the key
;; Out: AX = the key
;; Also: K10_E_XLAT (PCAT86)
.proc MakeEnhancedKey
    cmp al, $F0
    jne Done
    or ah, ah
    jz Done                             ; it is the character $F0, typed with Alt
    xor al, al
    ;; Also: K10_E_RET (PCAT86)
    Done:
    ret
.endproc

;; Makes a key of the buffer what the functions 0 and 1 give, as an older keyboard would.
;; In: AX = the key
;; Out: AX = the key, carry = set when there is no such key, and it must be left out
;; Also: K10_S_XLAT (PCAT86)
.proc MakeStandardKey
    cmp ah, $E0                         ; the keypad's Enter or /
    jne TryNewKey
    cmp al, $0D
    je KeypadEnter
    cmp al, $0A
    je KeypadEnter
    mov ah, $35                         ; the scan code of the other /
    jmps Use
    nop
    ;; Also: K10_S1 (PCAT86)
    KeypadEnter:
    mov ah, $1C                         ; the scan code of the other Enter
    jmps Use
    nop
    ;; Also: K10_S2 (PCAT86)
    TryNewKey:
    cmp ah, $84                         ; the last that an older keyboard gives
    ja LeaveOut
    cmp al, $F0
    jne TryMarked
    or ah, ah                           ; the character $F0, typed with Alt
    jz Use
    jmps LeaveOut
    nop
    ;; Also: K10_S3 (PCAT86)
    TryMarked:
    cmp al, $E0
    jne Use
    or ah, ah                           ; the character $E0, typed with Alt
    jz Use
    xor al, al                          ; one of the cursor keys beside the keypad
    jmps Use
    nop
    ;; Also: K10_USE (PCAT86)
    Use:
    clc
    ret
    ;; Also: K10_DIS (PCAT86)
    LeaveOut:
    stc
    ret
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

    ; Interrupt $15 lets a program see the scan code first, and change it. It clears the carry to keep the key for
    ; itself.
    mov ah, $4F
    stc
    int $15
    jc TakeCode
    jmp Return
    ;; Also: KB_INT_02 (PCAT86)
    TakeCode:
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
    and bl, LIGHTS
    jz LightsGood
    call EndAndSetLights
    LightsGood:
    pop ax
    mov ah, al
    cmp al, KEYBOARD_OVERRUN            ; the keyboard's own buffer was full
    jnz HandleKey
    jmp OtherKeys::BufferFull
    HandleKey:
    push cs
    pop es
    ; After a question what the keyboard is, two bytes say it.
    mov bh, [KeyboardType]
    test bh, READING_IDENTITY+FIRST_IDENTITY_SEEN
    jz NotIdentity
    jns SecondIdentity
    cmp al, IDENTITY_FIRST
    jne EndIdentity
    or byte [KeyboardType], FIRST_IDENTITY_SEEN
    ;; Also: RST_RD_ID (PCAT86)
    EndIdentity:
    and byte [KeyboardType], <(~READING_IDENTITY)
    jmps IdentityDone
    ;; Also: TST_ID_2 (PCAT86)
    SecondIdentity:
    and byte [KeyboardType], <(~FIRST_IDENTITY_SEEN) ; the second one
    cmp al, IDENTITY_SECOND_OTHER       ; an enhanced keyboard's in its usual or its other form
    je IsEnhanced
    cmp al, IDENTITY_SECOND
    jne IdentityDone
    test bh, NUM_LOCK_WANTED
    jz IsEnhanced
    or byte [ShiftState], NUM_LOCK_ON   ; the startup wanted Num Lock on
    call EndAndSetLights
    ;; Also: KX_BIT (PCAT86)
    IsEnhanced:
    or byte [KeyboardType], ENHANCED_KEYBOARD
    ;; Also: ID_EX (PCAT86)
    IdentityDone:
    jmp Return

    ; A key that older keyboards don't have sends a mark before its scan code.
    ;; Also: NOT_ID (PCAT86)
    NotIdentity:
    cmp al, MARK_E0
    jne TryE1
    or byte [KeyboardType], SEEN_E0+ENHANCED_KEYBOARD
    jmps EndMark
    ;; Also: TEST_E1 (PCAT86)
    TryE1:
    cmp al, MARK_E1
    jne NotMark
    or byte [KeyboardType], SEEN_E1+ENHANCED_KEYBOARD
    ;; Also: EXIT (PCAT86)
    EndMark:
    jmp EndInterrupt
    ;; Also: NOT_HC (PCAT86)
    NotMark:
    and al, $7F
    ; After the first mark, a code for a Shift key is none: the keyboard sends it so that its cursor keys are right
    ; with an older BIOS.
    test bh, SEEN_E0
    jz NoE0
    mov cx, 2
    mov di, ShiftKeys-ROM_BASE+6
    repne
    scasb
    jne FindShiftKey
    jmps EndKeyToo
    ;; Also: NOT_LC_E0 (PCAT86)
    NoE0:
    test bh, SEEN_E1                    ; the Pause key, which sends no code when it goes up
    jz TrySystemKey
    mov cx, 4
    mov di, ShiftKeys-ROM_BASE+4
    repne
    scasb
    je EndMark
    cmp al, NUM_LOCK_KEY                ; as if Ctrl and Num Lock were down
    jne EndKeyToo
    test ah, $80
    jnz EndKeyToo
    jmp OtherKeys::StartPause

    ; The System key has nothing but interrupt $15.
    ;; Also: T_SYS_KEY (PCAT86)
    TrySystemKey:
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

    ; Look for a shift or a lock key.
    FindShiftKey:
    mov bl, [ShiftState]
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
    mov cl, 2
    test al, $80
    jz ShiftKeyDown
    jmps ShiftKeyUp
    nop
    ShiftKeyDown:
    cmp ah, SCROLL_LOCK_DOWN
    jae LockKey

    ; Shift, Ctrl or Alt: it is on while the key is down.
    or [ShiftState], ah
    test ah, CTRL_DOWN+ALT_DOWN
    jnz IsCtrlOrAlt
    jmp Return
    IsCtrlOrAlt:
    test bh, SEEN_E0
    jz LeftCtrlOrAlt
    or [KeyboardType], ah               ; the right one
    jmp Return
    LeftCtrlOrAlt:
    shr ah, cl                          ; the left one, two bits down
    or [ShiftKeysDown], ah
    jmp Return
    LockKey:
    test bl, CTRL_DOWN                  ; with Ctrl they do something else
    jz TryInsert
    jmp OtherKey
    TryInsert:
    cmp al, INSERT_KEY
    jne ToggleLock
    test bl, ALT_DOWN                   ; with Alt it is a digit
    jz TryOtherInsert
    jmp OtherKey
    TryOtherInsert:
    test bh, SEEN_E0                    ; not the keypad's: it is always Ins
    jnz ToggleLock

    ; The keypad's Ins types a 0 when either Num Lock or Shift is on, but not both.
    InsertKey:
    test bl, NUM_LOCK_ON
    jnz InsertWithNumLock
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz ToggleLock
    KeypadZero:
    mov ah, al
    jmps OtherKey
    nop
    InsertWithNumLock:
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz KeypadZero
    ; It is only repeating.
    ToggleLock:
    test [ShiftKeysDown], ah
    jz Toggle
    jmp Return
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
    mov ah, al
    jmps NotPaused
    nop
    ShiftKeyUp:
    cmp ah, SCROLL_LOCK_DOWN
    not ah
    jae LockKeyUp
    and [ShiftState], ah
    cmp ah, <(~CTRL_DOWN)
    ja TryAltUp                         ; Shift
    test bh, SEEN_E0
    jz LeftKeyUp
    and [KeyboardType], ah
    jmps Combine
    LeftKeyUp:
    sar ah, cl                          ; the left one, two bits down
    and [ShiftKeysDown], ah
    Combine:
    mov ah, al                          ; keep the scan code
    ; Ctrl or Alt is off only when neither of the two keys is down.
    mov al, [KeyboardType]
    shr al, cl
    or al, [ShiftKeysDown]
    shl al, cl
    and al, ALT_DOWN+CTRL_DOWN
    or [ShiftState], al
    mov al, ah
    TryAltUp:
    cmp al, $B8
    jne Return

    ; The character code typed on the keypad while Alt was down goes to the buffer, with no scan code.
    mov al, [KeypadCode]
    mov ah, 0
    mov [KeypadCode], ah
    cmp al, 0
    je Return
    jmp OtherKeys::Store
    LockKeyUp:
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

    ; The marks were for this key only.
    Return:
    and byte [KeyboardType], $FC
    EndInterrupt:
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
    cmp al, 88                          ; only an enhanced keyboard's second form
    ja Return
    test bl, ALT_DOWN
    jz NoRestart
    test bh, ENHANCED_KEYBOARD
    jz WithAlt
    test byte [ShiftKeysDown], SYSTEM_KEY_DOWN ; with the System key, it is not Alt
    jz WithAlt
    NoRestart:
    jmp OtherKeys
    WithAlt:
    test bl, CTRL_DOWN
    jz AltKey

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
    .byte 82, 79, 80, 81, 75
    .byte 76, 77, 71, 72, 73
    .byte 16, 17, 18, 19, 20, 21
    .byte 22, 23, 24, 25, 30, 31
    .byte 32, 33, 34, 35, 36, 37
    .byte 38, 44, 45, 46, 47, 48
    .byte 49, 50

;; A key while Alt is down, in <KeyboardInterrupt>.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment; in the version of November 15, 1985 also BL =
;;     <ShiftState>, BH = <KeyboardType>
;; Also: K31 (PCAT86)
.proc AltKey
    cmp al, 57                          ; the space bar
    jne TryTab
    mov al, ' '
    jmp OtherKeys::StoreKey
    TryTab:
    cmp al, 15
    jne TryPlusAndMinus
    mov ax, $A500                       ; Tab
    jmp OtherKeys::StoreKey
    TryPlusAndMinus:
    cmp al, 74                          ; the keypad's -
    je StoreMarked
    cmp al, 78                          ; the keypad's +
    je StoreMarked
    TryDigit:
    mov di, KeypadDigits-ROM_BASE
    mov cx, 10
    repne
    scasb
    jne TryLetter
    test bh, SEEN_E0                    ; not on the keypad, but beside it
    jnz StoreCursorKey
    sub di, KeypadDigits-ROM_BASE+1     ; the digit
    mov al, [KeypadCode]
    mov ah, 10
    mul ah
    add ax, di
    mov [KeypadCode], al                ; ten times what there was, and the digit
    DigitDone:
    jmp KeyboardInterrupt::Return
    TryLetter:
    mov byte [KeypadCode], 0
    mov cx, 26
    repne
    scasb
    je StoreScan                        ; a letter
    TryTopRow:
    cmp al, 2
    jb StoreMarked
    cmp al, 13
    ja TryF11
    add ah, 118                         ; 2 to 13 become 120 to 131
    jmps StoreScan
    TryF11:
    cmp al, F11_KEY
    jb TryEnter
    cmp al, F12_KEY
    ja TryEnter
    add ah, 52                          ; 87 and 88 become 139 and 140
    jmps StoreScan
    TryEnter:
    test bh, SEEN_E0
    jz TryFunctionKey
    cmp al, 28
    jnz TryCursorKey
    mov ax, $A600                       ; the keypad's Enter
    jmp OtherKeys::StoreKey
    TryCursorKey:
    cmp al, 83                          ; below it: the Ins, Del and cursor keys
    je StoreCursorKey
    cmp al, 53
    jne DigitDone
    mov ax, $A400                       ; the keypad's /
    jmp OtherKeys::StoreKey
    TryFunctionKey:
    cmp al, 59
    jb StoreMarked
    cmp al, 68
    ja DigitDone
    add ah, 45                          ; 59 to 68 become 104 to 113
    StoreScan:
    mov al, 0
    jmp OtherKeys::StoreKey
    StoreMarked:
    mov al, $F0                         ; only the functions $10 and $11 give it
    jmp OtherKeys::StoreKey
    StoreCursorKey:
    add al, 80                          ; 71 to 83 become 151 to 163
    mov ah, al
    jmps StoreScan
.endproc

;; A key that is no shift key, without Alt, in <KeyboardInterrupt>. Turns it into a character and a scan code, and puts
;; them into the keyboard's buffer.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment; in the version of November 15, 1985 also BL =
;;     <ShiftState>, BH = <KeyboardType>
;; Also: K38 (PCAT86)
.proc OtherKeys
    test bl, CTRL_DOWN
    jnz WithCtrl
    jmp WithoutCtrl

    ; Ctrl and Break empty the buffer, and call interrupt $1B.
    WithCtrl:
    cmp al, SCROLL_LOCK_KEY
    jne TryPause
    ; An enhanced keyboard's Break has the first mark before it. Without the mark it is Scroll Lock.
    test bh, ENHANCED_KEYBOARD
    jz IsBreak
    test bh, SEEN_E0
    jz TryPause
    IsBreak:
    mov bx, [KeyBufferHead]
    mov [KeyBufferTail], bx
    mov byte [BreakPressed], $80
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    int $1B
    sub ax, ax                          ; then a key that is nothing goes in
    jmp StoreKey
    TryPause:
    test bh, ENHANCED_KEYBOARD
    jnz TryPrintToggle

    ; Ctrl and Num Lock stop the machine here, until another key's interrupt ends the pause.
    cmp al, NUM_LOCK_KEY
    jne TryPrintToggle
    StartPause:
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
    jmp KeyboardInterrupt::ReturnAfterEnd

    ; Ctrl and PrtSc: a program prints what the display shows from then on.
    TryPrintToggle:
    cmp al, 55
    jne TryCtrlTab
    test bh, ENHANCED_KEYBOARD
    jz PrintToggle
    test bh, SEEN_E0                    ; only PrtSc has the mark, and not the keypad's *
    jz CtrlScan
    PrintToggle:
    mov ax, 114*256
    jmp StoreKey
    TryCtrlTab:
    cmp al, 15                          ; Tab
    je CtrlScan
    cmp al, 53                          ; /
    jne TryCtrlCharacter
    test bh, SEEN_E0
    jz TryCtrlCharacter
    mov ax, $9500                       ; the keypad's /
    jmp StoreKey
    TryCtrlCharacter:
    mov bx, CtrlCharacters-ROM_BASE
    cmp al, 59
    jb ToCharacter
    CtrlScan:
    mov bx, CtrlCharacters-ROM_BASE
    jmp TakeScan

    ; PrtSc prints the screen.
    WithoutCtrl:
    cmp al, 55
    jne TryCharacter
    test bh, ENHANCED_KEYBOARD
    jz TryShiftPrint
    test bh, SEEN_E0
    jnz PrintScreen
    jmps Lower                          ; the keypad's *
    TryShiftPrint:
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN ; an older keyboard needs Shift for it
    jz Lower
    PrintScreen:
    mov al, KEYBOARD_ON
    call SendKeyboardCommand
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    push bp
    int 5
    pop bp
    and byte [KeyboardType], $FC
    jmp KeyboardInterrupt::ReturnAfterEnd
    TryCharacter:
    cmp al, 58
    ja TryFunctionKey
    cmp al, 53                          ; the keypad's / is the same with Shift
    jne TryLetter
    test bh, SEEN_E0
    jnz Lower
    TryLetter:
    mov cx, 26
    mov di, KeypadDigits-ROM_BASE+10
    repne
    scasb
    jne TryShift
    test bl, CAPS_LOCK_ON               ; it is a letter: Caps Lock turns the case round
    jnz CapsLetter
    TryShift:
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz Upper
    Lower:
    mov bx, LowerCharacters-ROM_BASE
    jmps Translate
    CapsLetter:
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz Lower
    Upper:
    mov bx, UpperCharacters-ROM_BASE
    ToCharacter:
    jmps Translate
    TryFunctionKey:
    cmp al, 68                          ; F1 to F10
    ja TryKeypad
    jmps FunctionKey
    TryKeypad:
    cmp al, 83                          ; the keypad
    ja TryKey102
    Keypad:
    cmp al, 74                          ; the keypad's -
    je Upper
    cmp al, 78                          ; the keypad's +
    je Upper
    test bh, SEEN_E0                    ; beside the keypad, Num Lock counts for nothing
    jnz KeypadKey

    ; Without Num Lock and Shift, or with both, it is a cursor key.
    test bl, NUM_LOCK_ON
    jnz WithNumLock
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz KeypadDigit
    KeypadKey:
    cmp al, 76                          ; the 5 in the middle
    jne ScanOnly
    mov al, $F0
    jmps StoreKey
    nop
    ScanOnly:
    mov bx, LowerCharacters-ROM_BASE
    jmps TakeScan
    WithNumLock:
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jnz KeypadKey
    KeypadDigit:
    jmps Upper
    TryKey102:
    cmp al, 86                          ; the key that only keyboards of 102 keys have, beside the left Shift
    jne FunctionKey
    jmps TryShift
    FunctionKey:
    test bl, LEFT_SHIFT_DOWN+RIGHT_SHIFT_DOWN
    jz KeypadKey
    ; Shift has the second table, whose characters from F1 on are scan codes.
    mov bx, UpperCharacters-ROM_BASE
    jmps TakeScan

    ; The character comes from BX and AL, and the scan code is the key's.
    Translate:
    dec al
    cs
    xlat
    test byte [KeyboardType], SEEN_E0
    jz StoreKey
    mov ah, MARK_E0                     ; the keypad's / and Enter have this in place of a scan code
    jmps StoreKey

    ; A key without a character: the scan code comes from the table.
    TakeScan:
    dec al
    cs
    xlat
    mov ah, al
    mov al, 0
    test byte [KeyboardType], SEEN_E0
    jz StoreKey
    mov al, MARK_E0                     ; a key beside the keypad has this in place of a character

    ; $FF is no key at all.
    StoreKey:
    cmp al, $FF
    je Ignore
    cmp ah, $FF
    jne Store
    Ignore:
    jmp KeyboardInterrupt::Return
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
    and byte [KeyboardType], $FC        ; the marks were for this key only
    jmp KeyboardInterrupt::Leave
    BufferFull:
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov cx, 678
    mov bl, 4
    call Beep
    jmp KeyboardInterrupt::ReturnAfterEnd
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
    WaitUntilTaken:
    in al, KeyboardController
    test al, INPUT_FULL
    loopne WaitUntilTaken
    mov al, bh
    out KeyboardData, al
    sti
    mov cx, $1A00
    ;; Also: SD1 (PCAT86)
    WaitForAnswer:
    test byte [KeyboardLights], RESEND_ASKED+ACKNOWLEDGED
    jnz HaveAnswer
    loop WaitForAnswer
    ;; Also: SD2 (PCAT86)
    NoAnswer:
    dec bl
    jnz Again
    or byte [KeyboardLights], SEND_FAILED
    jmps Done
    HaveAnswer:
    test byte [KeyboardLights], ACKNOWLEDGED ; it may want it again
    jz NoAnswer
    Done:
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
    jnz SetLights::Leave
    or byte [KeyboardLights], LIGHTS_CHANGING
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    jmps SetLights::Send
.endproc

;; Makes the keyboard's lights show <ShiftState>.
;; Out: interrupt = set, AX = changed
;; Also: SND_LED1 (PCAT86)
.proc SetLights
    cli
    test byte [KeyboardLights], LIGHTS_CHANGING
    jnz Leave
    or byte [KeyboardLights], LIGHTS_CHANGING
    Send:
    mov al, SET_LIGHTS
    call SendToKeys
    cli
    call GetLights
    and byte [KeyboardLights], $F8
    or [KeyboardLights], al
    test byte [KeyboardLights], SEND_FAILED ; it isn't there, or it doesn't know the command
    jnz Failed
    call SendToKeys
    cli
    test byte [KeyboardLights], SEND_FAILED
    jz Done
    Failed:
    mov al, ENABLE_KEYBOARD             ; let it send keys again
    call SendToKeys
    cli
    Done:
    and byte [KeyboardLights], <(~(LIGHTS_CHANGING+SEND_FAILED))
    Leave:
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
