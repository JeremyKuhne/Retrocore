; retrocore: style=strict

;; The keyboard's services and its interrupt, for the first keyboard, of 83 keys, and the enhanced one of 101 or 102.
;; What type the keyboard is, the startup finds out (<ENHANCED_KEYBOARD>).

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>, 5 to put a key into the
;;     buffer, $10 to $12, which are 0 to 2 for all of the enhanced keyboard's keys, CX = the key for function 5
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key; AL =
;;     <ShiftState> for function 2, or 0 for function 5, or 1 when the buffer is full
;; Keeps: BX, CX, DS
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
    sub ah, 3                           ; 5?
    jz PutKey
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
    jmps Return
.endproc

;; Waits for a key and takes it from the keyboard's buffer.
;; Out: AX = the key, BX = <KeyBufferHead>
;; Also: K1S (PCAT86)
.proc WaitForKey
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    jne LetKeysIn
    mov ax, $9002
    int $15                             ; another task may run until a key comes
    LetKeysIn:
    sti
    nop
    Look:
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    jz LetKeysIn                        ; no key
    mov ax, [bx]
    call AdvanceKeyPointer
    mov [KeyBufferHead], bx
    ret
.endproc

;; Looks at the next key in the keyboard's buffer.
;; Out: AX = the key, zero = set when there is none, BX = changed
;; Also: K2S (PCAT86)
.proc PeekKey
    cli
    mov bx, [KeyBufferHead]
    cmp bx, [KeyBufferTail]
    mov ax, [bx]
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
    jb Done
    mov bx, [KeyBufferStart]
    Done:
    ret
.endproc

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Del start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KB_INT_1 (PCAT86)
.proc KeyboardInterrupt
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
    in al, KeyboardData
    xchg ax, bx
    in al, BoardControl

    ; Bit 7 clears the keyboard's scan code, and then lets the next one come.
    mov ah, al
    or al, $80
    out BoardControl, al
    xchg ah, al
    out BoardControl, al
    sti
    xchg ax, bx

    ; Interrupt $15 lets a program see the scan code first, and change it. It clears the carry to keep the key for
    ; itself.
    mov ah, $4F
    stc
    int $15
    jc TakeCode
    jmp Return
    ;; Also: KB_INT_02 (PCAT86), KB_INT_PC (XTTR86)
    TakeCode:
    mov ah, al
    cmp al, KEYBOARD_OVERRUN            ; the keyboard's own buffer was full
    jnz HandleKey
    jmp OtherKeys::BufferFull
    HandleKey:
    push cs
    pop es
    mov bh, [KeyboardType]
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
.if VERSION >= 2
    test byte [ShiftKeysDown], PAUSED
    jnz EndKeyToo
.endif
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
    mov ax, $8501
    sti
    int $15
    jmp Leave

    ; Look for a shift or a lock key.
    FindShiftKey:
    mov bl, [ShiftState]
    mov di, ShiftKeys-ROM_BASE
    mov cx, 8
    nop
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
    ToggleLock:
    test [ShiftKeysDown], ah
    jz Toggle
    jmps Return                         ; it is only repeating
    nop
    Toggle:
    or [ShiftKeysDown], ah
    xor [ShiftState], ah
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
    Leave:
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
    cmp al, 88                          ; F12, the last key that there is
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
    mov word [RestartFlag], WARM_START
    and word [KeyboardType], ENHANCED_KEYBOARD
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
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment, BL = <ShiftState>, BH = <KeyboardType>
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
    Ignore:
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
    cmp al, 83                          ; Del, as the others were among the digits
    je StoreCursorKey
    cmp al, 53
    jne Ignore
    mov ax, $A400                       ; the keypad's /
    jmp OtherKeys::StoreKey
    TryFunctionKey:
    cmp al, 59
    jb StoreMarked
    cmp al, 68
    ja Ignore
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
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment, BL = <ShiftState>, BH = <KeyboardType>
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
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    int 5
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
    ; Shift has the second table, whose entries for F1 to F12 are scan codes.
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
    cli
    mov bx, [KeyBufferTail]
    mov si, bx
    call AdvanceKeyPointer
    cmp bx, [KeyBufferHead]             ; there was only one place left
    je BufferFull
    mov [si], ax
    mov [KeyBufferTail], bx
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov ax, $9102                       ; another task that waits for a key may go on
    int $15
    and byte [KeyboardType], $FC        ; the marks were for this key only
    jmp KeyboardInterrupt::Leave
    BufferFull:
.if VERSION >= 2
    cli
    in al, InterruptMask
    or al, 2                            ; no more keys while it beeps
    out InterruptMask, al
.endif
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
.if VERSION >= 2
    sti
.endif
    mov cx, 678
.if VERSION >= 2
    mov bl, 3
.else
    mov bl, 4
.endif
    call Beep
.if VERSION >= 2
    cli
    in al, InterruptMask
    and al, %11111101
    out InterruptMask, al
.endif
    jmp KeyboardInterrupt::Leave
.endproc

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCAT86)
ShiftKeys:
    .byte INSERT_KEY
    .byte CAPS_LOCK_KEY, NUM_LOCK_KEY, SCROLL_LOCK_KEY, ALT_KEY, CTRL_KEY
    .byte LEFT_SHIFT_KEY, RIGHT_SHIFT_KEY

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCAT86)
ShiftBits:
    .byte INSERT_DOWN
    .byte CAPS_LOCK_DOWN, NUM_LOCK_DOWN, SCROLL_LOCK_DOWN, ALT_DOWN, CTRL_DOWN
    .byte LEFT_SHIFT_DOWN, RIGHT_SHIFT_DOWN

;; What the keys with scan codes 1 to 58 are with Ctrl, and then, from 59 on, what F1 to F10, Num Lock, Scroll Lock and
;; the keypad give in place of a character, as Tab and the keypad's * do before, or $FF for nothing. The last two are
;; F11 and F12.
;; Also: K8 (PCAT86)
CtrlCharacters:
    .byte 27, $FF, 0, $FF, $FF, $FF
    .byte 30, $FF, $FF, $FF, $FF, 31
    .byte $FF, 127, 148, 17, 23, 5
    .byte 18, 20, 25, 21, 9, 15
    .byte 16, 27, 29, 10, $FF, 1
    .byte 19, 4, 6, 7, 8, 10
    .byte 11, 12, $FF, $FF, $FF, $FF
    .byte 28, 26, 24, 3, 22, 2
    .byte 14, 13, $FF, $FF, $FF, $FF
    .byte 150, $FF, ' ', $FF
    .byte 94, 95, 96, 97, 98, 99
    .byte 100, 101, 102, 103, $FF, $FF
    .byte 119, 141, 132, 142, 115, 143
    .byte 116, 144, 117, 145, 118, 146
    .byte 147, $FF, $FF, $FF, 137, 138

;; What the keys with scan codes 1 to 58 are without Shift, or $FF for nothing, and then what F1 to F10 give in place of
;; a character. <KeypadScanCodes> goes on with scan code 71.
;; Also: K10 (PCAT86)
LowerCharacters:
    .byte 27, "12345"
    .byte "67890-"
    .byte '=', 8, 9, "qwe"
    .byte "rtyuio"
    .byte "p[]", $0D, $FF, 'a'
    .byte "sdfghj"
    .byte "kl;'`", $FF
    .byte "\zxcvb"
    .byte "nm,./"
    .byte $FF, '*', $FF, ' ', $FF
    .byte 59, 60, 61, 62, 63
    .byte 64, 65, 66, 67, 68
    .byte $FF, $FF

;; What the keypad's keys give without Num Lock, and then the key beside the left Shift of a keyboard with 102 keys, F11
;; and F12.
;; Also: K15 (PCAT86)
KeypadScanCodes:
    .byte 71, 72, 73, $FF, 75, $FF
    .byte 77, $FF, 79, 80, 81, 82
    .byte 83
    .byte $FF, $FF, '\', 133, 134

;; What the keys with scan codes 1 to 58 are with Shift, or $FF for nothing. <ShiftScanCodes> and <KeypadCharacters> go
;; on with those from 59.
;; Also: K11 (PCAT86)
UpperCharacters:
    .byte 27, "!@#$%"
    .byte "^&*()_"
    .byte '+', 8, 0, "QWE"
    .byte "RTYUIO"
    .byte "P{}", $0D, $FF, 'A'
    .byte "SDFGHJ"
    .byte "KL:", '"', '~', $FF
    .byte "|ZXCVB"
    .byte "NM<>?"
    .byte $FF, '*', $FF, ' ', $FF

;; What F1 to F10 give with Shift in place of a character.
;; Also: K12 (PCAT86)
ShiftScanCodes:
    .byte 84, 85, 86, 87, 88
    .byte 89, 90, 91, 92, 93
    .byte $FF, $FF

;; What the keypad's keys are with Num Lock, and then the key beside the left Shift, F11 and F12 with Shift.
;; Also: K14 (PCAT86)
KeypadCharacters:
    .byte "789-456+1230."
    .byte $FF, $FF, '|', 135, 136
