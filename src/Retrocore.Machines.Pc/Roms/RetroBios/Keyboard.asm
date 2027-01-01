; retrocore: style=strict
;; The keyboard: interrupt 9, which turns scan codes into characters, and INT 16h.

; Scan codes.

;; The Esc key.
SCAN_ESCAPE = $01
;; The Tab key.
SCAN_TAB = $0F
;; The left Shift key.
SCAN_LEFT_SHIFT = $2A
;; The right Shift key.
SCAN_RIGHT_SHIFT = $36
;; The Ctrl key.
SCAN_CTRL = $1D
;; The Alt key.
SCAN_ALT = $38
;; The Caps Lock key.
SCAN_CAPS_LOCK = $3A
;; The Num Lock key.
SCAN_NUM_LOCK = $45
;; The Scroll Lock key, which is also Break.
SCAN_SCROLL_LOCK = $46
;; The Ins key.
SCAN_INSERT = $52
;; The Del key.
SCAN_DELETE = $53
;; The Sys Req key.
SCAN_SYSTEM_REQUEST = $54
;; The key with an asterisk, which is also PrtSc.
SCAN_PRINT_SCREEN = $37
;; The first of the function keys.
SCAN_F1 = $3B
;; The last of the function keys.
SCAN_F10 = $44
;; The keypad's 7, its first key.
SCAN_KEYPAD = $47
;; The key after the last one with a character in <PlainKeys>.
SCAN_AFTER_SPACE = $3A

; The bits of ShiftState, and of HeldKeys in its high half.

;; Either Shift key.
SHIFT_KEYS = $03
;; The Ctrl key.
CTRL_KEY = $04
;; The Alt key.
ALT_KEY = $08
;; Num Lock.
NUM_LOCK = $20
;; Caps Lock.
CAPS_LOCK = $40
;; In <HeldKeys>, a pause.
PAUSED = $08
;; In <HeldKeys>, Sys Req.
SYSTEM_REQUEST_HELD = $04

; The keyboard's answers and its command.

;; The keyboard took a byte.
ACKNOWLEDGE = $FA
;; The keyboard wants a byte again.
RESEND = $FE
;; Sets the lamps, with the byte that follows.
SET_LAMPS = $ED
;; Sets how keys repeat, with the byte that follows.
SET_REPEAT = $F3
;; Has keys repeat as when the power comes on.
SET_DEFAULT = $F6
;; Has the keyboard send its keys, which a program can turn off.
ENABLE_KEYS = $F4
;; The bit of <LampState> for an answer.
ANSWERED = $10
;; The bit of <LampState> while the keyboard gets a command that <SetLamps>'s can't come into.
SETTING_LAMPS = $40

;; The keyboard's interrupt, 9.
.proc KeyInterrupt
    EnterService
    in al,KEYBOARD_DATA
    cmp al,ACKNOWLEDGE
    je Answer
    cmp al,RESEND
    jne NotAnswer
    Answer:
    or byte [LampState],ANSWERED
    jmp End

    ; Another system can change the code or take it.
    NotAnswer:
    mov ah,$4F
    stc
    int $15
    jnc Ended

    mov ah,al
    and al,$7F
    cmp al,SCAN_SYSTEM_REQUEST
    jne NotSystemRequest
    jmp SystemRequest
    NotSystemRequest:
    cmp ah,SCAN_NUM_LOCK
    jne NotPauseKey
    test byte [ShiftState],CTRL_KEY
    jnz Pause
    NotPauseKey:
    call ShiftKey
    jc End

    ; From here only a key that goes down counts.
    test ah,$80
    jnz End
    test byte [HeldKeys],PAUSED
    jz NotPaused
    and byte [HeldKeys],~PAUSED & $FF
    jmps End
    NotPaused:
    mov bl,[ShiftState]

    ; Ctrl, Alt and Del start the machine again.
    cmp al,SCAN_DELETE
    jne NotRestart
    mov bh,bl
    and bh,CTRL_KEY | ALT_KEY
    cmp bh,CTRL_KEY | ALT_KEY
    jne NotRestart
    mov word [ResetFlag],WARM_START
    jmp Start::PowerOn

    NotRestart:
    cmp al,SCAN_PRINT_SCREEN
    jne NotPrint
    test bl,SHIFT_KEYS
    jz NotPrint
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    int $05
    jmps Leave

    NotPrint:
    call TranslateKey
    jc End
    call PutKey
    jc Full
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    mov ax,$9102
    int $15
    Leave:
    LeaveService

    Ended:
    End:
    cli
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    Lamps:
    call SetLamps
    jmps Leave

    ; A beep says that the key is lost. It is over before the next tick but one, as interrupts are off.
    Full:
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    mov cx,30000 / 15
    call Sound
    jmps Leave

    ; Ctrl and Num Lock wait here for another key, whose own interrupt ends the pause. They do nothing more as they
    ; repeat. A scroll that the pause came in can have the picture off.
    Pause:
    test byte [HeldKeys],PAUSED
    jnz End
    or byte [HeldKeys],PAUSED
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    call ShowPicture
    Hold:
    sti
    hlt
    cli
    test byte [HeldKeys],PAUSED
    jnz Hold
    jmps Lamps

    ; Sys Req calls INT 15h with AL 0 when it goes down, and 1 when it goes up. The interrupt is over before, so that
    ; a program that answers can wait for other keys.
    SystemRequest:
    mov bl,SYSTEM_REQUEST_HELD
    rol ah,1
    and ah,1
    jnz RequestUp
    test [HeldKeys],bl
    jnz End
    or [HeldKeys],bl
    jmps Request
    RequestUp:
    not bl
    and [HeldKeys],bl
    Request:
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    mov al,ah
    mov ah,$85
    sti
    int $15
    jmps Leave
.endproc

;; Takes the shift and lock keys and Break.
;; In: AL = the key's scan code
;;     AH = the same, with bit 7 set when the key goes up
;; Out: carry = set when the key was one of them
;; Keeps: AX
.proc ShiftKey
    mov si,ShiftKeys - ROM_BASE
    Next:
    cs
    mov cx,[si]
    jcxz NotShift
    cmp cl,al
    je Found
    add si,4
    jmps Next

    NotShift:
    clc
    ret

    ; CH has the key's bit in ShiftState, and DL that in HeldKeys.
    Found:
    cs
    mov dl,[si+2]
    cmp al,SCAN_CAPS_LOCK
    je Lock
    cmp al,SCAN_NUM_LOCK
    je Lock
    cmp al,SCAN_SCROLL_LOCK
    je Lock
    cmp al,SCAN_INSERT
    je Insert
    test ah,$80
    jnz Up
    or [ShiftState],ch
    or [HeldKeys],dl
    stc
    ret
    Up:
    not ch
    not dl
    and [ShiftState],ch
    and [HeldKeys],dl

    ; Alt ends a number.
    cmp al,SCAN_ALT
    jne Taken
    push ax
    sub ax,ax
    xchg al,[AltNumber]
    or al,al
    jz NoNumber
    call PutKey
    NoNumber:
    pop ax
    Taken:
    stc
    ret

    ; Ins is a lock, but also a key, and with Shift or Num Lock a digit.
    Insert:
    test ah,$80
    jnz Release
    mov dh,[ShiftState]
    test dh,CTRL_KEY | ALT_KEY
    jnz NotLock
    test dh,NUM_LOCK
    jz NoNumLock
    test dh,SHIFT_KEYS
    jz NotLock
    jmps Toggle
    NoNumLock:
    test dh,SHIFT_KEYS
    jnz NotLock
    Toggle:
    test [HeldKeys],dl
    jnz NotLock
    or [HeldKeys],dl
    xor [ShiftState],ch
    NotLock:
    clc
    ret
    Release:
    not dl
    and [HeldKeys],dl
    stc
    ret

    ; A lock changes when its key goes down, and not as the key repeats.
    Lock:
    test ah,$80
    jnz Release
    test byte [ShiftState],CTRL_KEY
    jz Plain
    cmp al,SCAN_SCROLL_LOCK
    je Break
    Plain:
    test [HeldKeys],dl
    jnz Taken
    or [HeldKeys],dl
    xor [ShiftState],ch
    stc
    ret

    ; Break empties the buffer, and leaves a 0 there.
    Break:
    or byte [BreakState],$80
    mov bx,[BufferStart]
    mov [BufferHead],bx
    mov [BufferTail],bx
    push ax
    int $1B
    sub ax,ax
    call PutKey
    pop ax
    stc
    ret
.endproc

;; Turns a key into what goes in the buffer.
;; In: AL = the scan code
;;     BL = <ShiftState>
;; Out: AL = the character, or 0
;;      AH = the code
;;      carry = set when the key gives nothing
.proc TranslateKey
    mov ah,al
    sub bh,bh
    cmp al,SCAN_AFTER_SPACE
    jb IsPlain
    jmp NotPlain
    IsPlain:
    test bl,ALT_KEY
    jnz Alt
    mov si,ControlKeys - ROM_BASE
    test bl,CTRL_KEY
    jnz Look

    ; Caps Lock turns Shift around for letters, whose plain characters are from a to z.
    push bx
    mov bl,al
    cs
    mov dl,[bx + PlainKeys - ROM_BASE]
    pop bx
    cmp dl,'a'
    jb NoCaps
    cmp dl,'z'
    ja NoCaps
    test bl,CAPS_LOCK
    jz NoCaps
    test bl,SHIFT_KEYS
    jz Shifted
    jmps Unshifted
    NoCaps:
    test bl,SHIFT_KEYS
    jz Unshifted
    Shifted:
    mov si,ShiftedKeys - ROM_BASE
    jmps Look
    Unshifted:
    mov si,PlainKeys - ROM_BASE
    Look:
    cmp al,SCAN_PRINT_SCREEN
    jne NotPrint
    test bl,CTRL_KEY
    jz NotPrint
    mov ax,CTRL_PRINT
    clc
    ret
    NotPrint:
    cmp al,SCAN_TAB
    jne NotTab
    test bl,CTRL_KEY
    jz NotTab
    mov ax,CTRL_TAB
    clc
    ret
    NotTab:
    mov bl,al
    cs
    mov al,[bx+si]
    cmp al,NO_KEY
    je Nothing

    ; Tab with Shift, and 2 with Ctrl, have a code alone.
    Found:
    clc
    ret
    Nothing:
    stc
    ret

    ; With Alt, a digit's code is 76h more, and a letter keeps its own.
    Alt:
    mov bl,al
    cs
    mov dl,[bx + PlainKeys - ROM_BASE]
    cmp dl,NO_KEY
    je Nothing
    cmp al,SCAN_ESCAPE
    je AltNew
    cmp al,$0D
    ja NotDigit
    add ah,$76
    jmps NoCharacter
    NotDigit:
    cmp al,SCAN_TAB
    je AltTab
    mov al,' '
    cmp dl,al
    je Found
    mov al,NEW_KEY
    cmp dl,'a'
    jb Found
    cmp dl,'z'
    ja Found
    jmps NoCharacter
    AltNew:
    mov al,NEW_KEY
    clc
    ret
    AltTab:
    mov ah,ALT_TAB
    NoCharacter:
    mov al,0
    clc
    ret

    ; The function keys have their own code, and 54h, 5Eh and 68h on with Shift, Ctrl and Alt.
    NotPlain:
    cmp al,SCAN_F10
    ja NotFunction
    mov al,0
    mov dl,$68 - SCAN_F1
    test bl,ALT_KEY
    jnz AddCode
    mov dl,$5E - SCAN_F1
    test bl,CTRL_KEY
    jnz AddCode
    mov dl,$54 - SCAN_F1
    test bl,SHIFT_KEYS
    jz Found
    AddCode:
    add ah,dl
    clc
    ret

    ; The keypad.
    NotFunction:
    sub al,SCAN_KEYPAD
    jb Nothing
    cmp al,SCAN_DELETE - SCAN_KEYPAD
    ja Nothing
    mov dl,bl
    mov bl,al
    cs
    mov al,[bx + KeypadKeys - ROM_BASE]
    test dl,ALT_KEY
    jnz AltKeypad
    test dl,CTRL_KEY
    jnz ControlKeypad

    ; The signs are the same with Shift and without.
    cmp al,'-'
    je Found
    cmp al,'+'
    je Digit
    test dl,NUM_LOCK
    jz NoNumLock
    test dl,SHIFT_KEYS
    jz Digit
    jmps Direction
    NoNumLock:
    test dl,SHIFT_KEYS
    jnz Digit
    Direction:
    cmp al,'5'
    mov al,0
    jne Digit
    mov al,NEW_KEY
    Digit:
    clc
    ret

    ; With Ctrl, each has a code of its own.
    ControlKeypad:
    cs
    mov ah,[bx + ControlKeypadKeys - ROM_BASE]
    mov al,0
    clc
    ret
    NoKey:
    stc
    ret

    ; With Alt, the digits make a character's number, and the signs are new keys.
    AltKeypad:
    cmp al,'.'
    je NoKey
    sub al,'0'
    jb NewKey
    cmp al,9
    ja NoKey
    mov dl,al
    mov al,[AltNumber]
    mov ah,10
    mul ah
    add al,dl
    mov [AltNumber],al
    stc
    ret
    NewKey:
    mov al,NEW_KEY
    clc
    ret
.endproc

;; Puts a key in the buffer.
;; In: AX = the key
;; Out: carry = set when the buffer is full
;; Keeps: AX
.proc PutKey
    mov bx,[BufferTail]
    mov si,bx
    inc bx
    inc bx
    cmp bx,[BufferEnd]
    jb NotEnd
    mov bx,[BufferStart]
    NotEnd:
    cmp bx,[BufferHead]
    je Full
    mov [si],ax
    mov [BufferTail],bx
    clc
    ret
    Full:
    stc
    ret
.endproc

;; Shows the locks on the keyboard's lamps when they have changed. Interrupts are off after it.
.proc SetLamps
    cli
    mov al,[LampState]
    test al,SETTING_LAMPS
    jnz Done
    mov ah,[ShiftState]
    shr ah,4
    and ax,$0707
    cmp al,ah
    je Done
    or byte [LampState],SETTING_LAMPS
    mov bl,ah
    mov al,SET_LAMPS
    call SendKeyboard
    jc Failed
    mov al,bl
    call SendKeyboard
    Failed:
    cli
    and byte [LampState],~(SETTING_LAMPS | ANSWERED | 7) & $FF
    or [LampState],bl
    Done:
    ret
.endproc

;; Has the keyboard send its keys and repeat them as when the power comes on, and turns its lamps off, as Ctrl, Alt
;; and Del don't reset the keyboard itself. After the power comes on it is still testing itself, and doesn't answer.
;; Interrupts are off after it.
.proc ResetKeyboard
    mov byte [LampState],SETTING_LAMPS
    mov al,SET_DEFAULT
    call SendKeyboard
    jc NoAnswer
    mov al,ENABLE_KEYS
    call SendKeyboard
    NoAnswer:

    ; As if all the lamps were on.
    mov byte [LampState],7
    jmp SetLamps
.endproc

;; Sends the keyboard a byte and waits up to 20 milliseconds for its answer.
;; In: AL = the byte
;; Out: carry = set when none came
;; Keeps: BX
.proc SendKeyboard
    cli
    and byte [LampState],~ANSWERED & $FF
    push ax
    call WaitController
    pop ax
    out KEYBOARD_DATA,al
    sti
    mov cx,20000 / 15
    Wait:
    test byte [LampState],ANSWERED
    jnz Done
    call WaitRefresh
    loop Wait
    stc
    Done:
    ret
.endproc

;; Waits for the next refresh, which comes every 15 microseconds, whatever the processor's speed.
;; Keeps: BX, CX, DX
.proc WaitRefresh
    in al,PORT_B
    and al,REFRESH_BIT
    mov ah,al
    Same:
    in al,PORT_B
    and al,REFRESH_BIT
    cmp al,ah
    je Same
    ret
.endproc

;; The keyboard's services: INT 16h.
;; In: AH = the service
.proc KeyboardService
    EnterService
    and ah,$EF
    jz Read
    dec ah
    jz Status
    dec ah
    jz Shifts
    dec ah
    jz Repeat
    sub ah,2
    jz Write
    Done:
    LeaveService

    ; AH 0 and 10h: take the next key, and wait for it.
    Read:
    call FindKey
    jnz Take
    mov ax,$9002
    int $15
    Wait:
    sti
    hlt
    call FindKey
    jz Wait
    Take:
    call FindKey
    mov [bp+Caller::AL_BYTE],ax
    call RemoveKey
    jmps Done

    ; AH 1 and 11h: the next key, which stays, or the zero flag.
    Status:
    call FindKey
    jz None
    mov [bp+Caller::AL_BYTE],ax
    and byte [bp+Caller::FLAGS],~ZERO_FLAG & $FF
    jmps Done
    None:
    or byte [bp+Caller::FLAGS],ZERO_FLAG
    jmps Done

    ; AH 2, and 12h, which adds the keys that are held.
    Shifts:
    mov al,[ShiftState]
    mov [bp+Caller::AL_BYTE],al
    test byte [bp+Caller::AH_BYTE],$10
    jz Done
    mov al,[HeldKeys]
    mov ah,al
    and ax,$0473
    shl ah,5
    or al,ah
    mov [bp+Caller::AH_BYTE],al
    jmps Done

    ; AH 5: put a key in the buffer.
    Write:
    cli
    mov ax,cx
    call PutKey
    mov al,0
    adc al,0
    mov [bp+Caller::AL_BYTE],al
    LeaveService

    ; AH 3 with AL 5: how keys repeat.
    Repeat:
    cmp al,5
    jne Leave
    cmp bh,3
    ja Leave
    cmp bl,$1F
    ja Leave
    shl bh,5
    or bl,bh

    ; The lamps' command can't come between this one's two bytes.
    or byte [LampState],SETTING_LAMPS
    mov al,SET_REPEAT
    call SendKeyboard
    jc Sent
    mov al,bl
    call SendKeyboard
    Sent:
    and byte [LampState],~SETTING_LAMPS & $FF

    ; A lock can have changed meanwhile.
    call SetLamps
    Leave:
    LeaveService
.endproc

;; The character of a key that the first PC's keyboard gave nothing for, such as Alt and Esc.
NEW_KEY = $F0

;; The character of the 101-key keyboard's second arrows and the like, and the code of its second Enter and slash.
SECOND_KEY = $E0

;; The last code that programs written for the first keyboards know.
LAST_OLD_CODE = $84

;; Looks for a key in the buffer, with interrupts off after it. The services from 10h on get each key, and the first
;; ones only those that the first keyboards have: the others are taken out.
;; In: BP = the <Caller>, whose AH has the service
;; Out: zero = set when there is none
;;      AX = the key
.proc FindKey
    cli
    Next:
    mov bx,[BufferHead]
    cmp bx,[BufferTail]
    jz None
    mov ax,[bx]

    ; A character that Alt and the keypad made has no code, and any value.
    or ah,ah
    jz Found
    test byte [bp+Caller::AH_BYTE],$10
    jnz New
    cmp ah,SECOND_KEY
    je SecondCode
    cmp ah,LAST_OLD_CODE
    ja Remove
    cmp al,NEW_KEY
    je Remove
    cmp al,SECOND_KEY
    jne Found
    NoCharacter:
    mov al,0
    Found:
    or bx,bx
    None:
    ret
    New:
    cmp al,NEW_KEY
    je NoCharacter
    jmps Found
    Remove:
    call RemoveKey
    jmps Next

    ; The second Enter gives 13, or 10 with Ctrl.
    SecondCode:
    mov ah,$35
    cmp al,'/'
    je Found
    mov ah,$1C
    jmps Found
.endproc

;; Takes the first key out of the buffer.
;; Keeps: AX, CX, DX
.proc RemoveKey
    mov bx,[BufferHead]
    inc bx
    inc bx
    cmp bx,[BufferEnd]
    jb NotEnd
    mov bx,[BufferStart]
    NotEnd:
    mov [BufferHead],bx
    ret
.endproc
