; retrocore: style=strict

;; The cursor of graphics modes, the functions `SCREEN` and `CSRLIN`, the light pen, the joysticks, `BEEP`, and what
;; BASIC does at each clock tick, which includes ending a sound.

;; The game adapter. Reading it gives the four position timers in bits 0 to 3, 1 while they run, and the four buttons
;; in bits 4 to 7, 0 while pressed. Writing anything starts the timers.
GAME_PORT = $0201

;; The port whose bits 0 and 1 connect timer channel 2 to the speaker.
SPEAKER_PORT = $61

;; The patterns of characters $80 and $81 while <InvertCursor> draws the cursor: the lower half of the character's
;; place for insert mode, and all of it otherwise.
CursorPatterns:
    .byte $00, $00, $00, $00, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; Draws or removes the cursor in a graphics mode, where the display has none of its own. Does nothing in a text mode.
;;
;; It inverts the dots at the cursor's position, so the second call undoes the first. For that it writes a character
;; from <CursorPatterns>, for which the vector of the graphics patterns points there for a moment.
;;
;; Keeps: AX, BX, CX, DX, flags
.proc InvertCursor
    push ax
    pushf
    call TestForGraphics
    je TextMode
    push bx
    push cx
    push dx

    ; Save interrupt vector $1F, in segment 0, and point it at the cursor's patterns.
    mov si, es
    mov di, 0
    mov es, di
    es
    push word [GraphicsPatternsOffset]
    es
    push word [GraphicsPatternsSegment]
    es
    mov word [GraphicsPatternsOffset], CursorPatterns-ROM_BASE
    es
    mov [GraphicsPatternsSegment], cs
    mov es, si

    mov al, $81                         ; the full block
    add al, [InsertMode]                ; $FF in insert mode gives $80, the half block
    mov bl, $83                         ; exclusive OR (bit 7) with color 3
    mov bh, [ActivePage]
    mov cx, 1
    mov ah, 9                           ; write the character at the cursor
    int $10

    ; Restore the vector.
    mov si, es
    mov di, 0
    mov es, di
    es
    pop word [GraphicsPatternsSegment]
    es
    pop word [GraphicsPatternsOffset]
    mov es, si
    pop dx
    pop cx
    pop bx
    TextMode:
    popf
    pop ax
    ret
.endproc

;; Returns `CSRLIN`, the row of the cursor, from 1.
;;
;; In: BX = the text, at the token
;; Out: BX = the text after it, AccumulatorLow = the row, ValueType = 2
;; Also: GETLIN (GWBAS)
.proc CsrlinFunction
    call GetNextCharacter
    mov al, [CursorLine]
    jmp ReturnByteKeepingBx
.endproc

;; Returns `SCREEN(row,column[,z])`: the code of the character at a place on the screen, or its attribute if z is not 0.
;;
;; The BIOS reads the character at the cursor, so this moves the BIOS's cursor there and leaves it. It rejects a row
;; or column of 0 only when both are 0.
;;
;; In: BX = the text, at the token
;; Out: BX = the text after the parenthesis, AccumulatorLow = the code or attribute, ValueType = 2
;; Errors: Illegal function call for a place off the screen, or in row 25 while the function keys are shown there
;; Also: SCRENF (GWBAS)
.proc ScreenFunction
    call GetNextCharacter
    call ReadPairAfterParenthesis       ; CX = the row, DX = the column
    or ch, dh
    jne BadPlace                        ; one of them is above 255 or negative
    or ch, dl
    or ch, cl
    je BadPlace                         ; both are 0
    mov ah, [ScreenWidth]
    cmp ah, dl
    jb BadPlace                         ; past the screen's width
    cmp cl, 26
    jae BadPlace
    mov al, [KeyLineShown]
    or al, al
    je ReadPlace
    cmp cl, 25                          ; the function keys are in row 25
    jae BadPlace

    ReadPlace:
    push bx
    mov dh, cl
    dec dh                              ; the BIOS counts from 0
    dec dl
    mov bh, [ActivePage]
    mov ah, 2                           ; move the cursor
    int $10
    mov ah, 8                           ; read the character there
    int $10
    pop bx
    push ax                             ; AL = the character, AH = its attribute

    ; AL = the third argument, or 0 without one.
    call CurrentCharacter
    cmp al, ','
    je ReadChoice
    mov al, 0
    jmps EndArguments
    ReadChoice:
    call CheckCharacter
    .byte ','
    call EvaluateByte
    EndArguments:
    push ax
    call CheckCharacter
    .byte ')'
    pop ax
    or al, al
    pop ax                              ; the character and attribute; the flags stay
    je ReturnIt
    mov al, ah
    ReturnIt:
    jmp ReturnByteKeepingBx
    BadPlace:
    jmp IllegalFunctionCall
.endproc

;; Reads two integers in parentheses, `(a,b)`. Nothing in this ROM calls it.
;;
;; In: BX = the text, at the opening parenthesis
;; Out: CX = a, DX = b, BX = the text after the closing parenthesis
;; Errors: Syntax error, and those of <EvaluateInteger>
.proc ReadPointWithParentheses
    call ReadPairAfterParenthesis
    call CheckCharacter
    .byte ')'
    ret
.endproc

;; Reads an opening parenthesis and two integers, `(a,b`, but not what follows them.
;;
;; In: BX = the text, at the parenthesis
;; Out: CX = a, DX = b, BX = the text after b
;; Errors: Syntax error, and those of <EvaluateInteger>
.proc ReadPairAfterParenthesis
    call CheckCharacter
    .byte '('
    call EvaluateInteger
    push dx
    call CheckCharacter
    .byte ','
    call EvaluateInteger
    pop cx
    ret
.endproc

;; Runs `PEN ON` and `PEN OFF`, which set and clear <PenEnabled>.
;;
;; In: BX = the text, just after PEN's token, at a byte that is skipped unseen, normally a space
;; Out: BX = the text after ON or OFF
;; Errors: Syntax error for anything else
;; Also: PENS (GWBAS)
.proc PenStatement
    call GetNextCharacter
    cmp al, TOKEN_ON
    je TurnOn
    call CheckCharacter
    .byte TOKEN_OFF
    xor al, al
    jmps Store
    TurnOn:
    call GetNextCharacter               ; past the token
    mov al, $FF
    Store:
    mov [PenEnabled], al
    ret
.endproc

;; Returns `PEN(n)`, by the routine for n in <PenFunctions>.
;;
;; In: AccumulatorLow = n
;; Out: AccumulatorLow = the value, ValueType = 2
;; Errors: Illegal function call after `PEN OFF`, or for n above 9
;; Also: PENF (GWBAS)
.proc PenFunction
    mov al, [PenEnabled]
    or al, al
    je PenError
    call ConvertToByte
    cmp al, 10
    jae PenError
    push bx
    push si
    mov dx, RestorePenRegisters-ROM_BASE ; where the routine returns
    push dx
    xor ah, ah
    shl ax, 1
    mov si, ax
    cs
    push word [si+PenFunctions-ROM_BASE]
    ret                                 ; to the routine
.endproc

;; Ends <PenFunction>, after the routine for the number: restores the registers that it saved.
.proc RestorePenRegisters
    pop si
    pop bx
    ret
.endproc

;; The routines for `PEN(0)` to `PEN(9)`. Each leaves its value in the accumulator and may change BX.
PenFunctions:
    .word ReturnPenPressed-ROM_BASE
    .word ReturnPenPressX-ROM_BASE
    .word ReturnPenPressY-ROM_BASE
    .word ReturnPenSwitch-ROM_BASE
    .word ReturnPenX-ROM_BASE
    .word ReturnPenY-ROM_BASE
    .word ReturnPenPressRow-ROM_BASE
    .word ReturnPenPressColumn-ROM_BASE
    .word ReturnPenRow-ROM_BASE
    .word ReturnPenColumn-ROM_BASE

;; Gives an Illegal function call for <PenFunction>.
.proc PenError
    jmp IllegalFunctionCall
.endproc

;; Returns `PEN(0)`: -1 if the pen was pressed since the last `PEN(0)`, else 0.
;;
;; Out: AccumulatorLow = the value, ValueType = 2, PenPressed = 0
.proc ReturnPenPressed
    mov bx, PenPressed
    mov al, [bx]                        ; $FF or 0
    mov byte [bx], 0
    jmp ByteToIntegerKeepingBx
.endproc

;; Returns `PEN(1)`: the dot column where the pen was last pressed.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenPressX
    mov bx, [PenPressX]
    jmp StoreInteger
.endproc

;; Returns `PEN(2)`: the dot row where the pen was last pressed.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenPressY
    mov al, [PenPressY]
    jmp ReturnByteKeepingBx
.endproc

;; Returns `PEN(3)`: -1 while the pen's switch is down and the pen sees the display, else 0.
;;
;; When it is down, this also stores where the pen is.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenSwitch
    mov ah, 4                           ; read the light pen
    int $10
    push ax
    or ah, ah
    je NotDown
    mov [PenX], bx
    mov [PenY], ch
    mov [PenColumn], dx                 ; and PenRow
    NotDown:
    pop ax
    mov al, ah                          ; 1 or 0 becomes $FF or 0
    dec al
    not al
    jmp ByteToIntegerKeepingBx
.endproc

;; Returns `PEN(4)`: the dot column where the pen was last seen.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenX
    mov bx, [PenX]
    jmp StoreInteger
.endproc

;; Returns `PEN(5)`: the dot row where the pen was last seen.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenY
    mov al, [PenY]
    jmp ReturnByteKeepingBx
.endproc

;; Returns `PEN(6)`: the character row, from 1, where the pen was last pressed.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenPressRow
    mov al, [PenPressRow]
    inc al
    jmp ReturnByteKeepingBx
.endproc

;; Returns `PEN(7)`: the character column, from 1, where the pen was last pressed.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenPressColumn
    mov al, [PenPressColumn]
    inc al
    jmp ReturnByteKeepingBx
.endproc

;; Returns `PEN(8)`: the character row, from 1, where the pen was last seen.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenRow
    mov al, [PenRow]
    inc al
    jmp ReturnByteKeepingBx
.endproc

;; Returns `PEN(9)`: the character column, from 1, where the pen was last seen.
;;
;; Out: AccumulatorLow = the value, ValueType = 2
.proc ReturnPenColumn
    mov al, [PenColumn]
    inc al
    jmp ReturnByteKeepingBx
.endproc

;; Returns `STICK(n)`. `STICK(0)` measures all four positions of the joysticks and returns joystick A's x; 1, 2 and 3
;; return A's y, B's x and B's y as `STICK(0)` measured them.
;;
;; Each position sets how long one of the adapter's timers runs. The timers are started together and read in a loop,
;; with interrupts off so that nothing disturbs the count. Each time that some of them stop, the bits that changed and
;; the count so far go on the stack, and only afterwards into <StickPositions>. A timer that doesn't stop within about
;; 256 reads, as when no joystick is there, leaves its old position.
;;
;; In: AccumulatorLow = n
;; Out: AccumulatorLow = the position, ValueType = 2
;; Errors: Illegal function call for n above 3
;; Also: STICKF (GWBAS)
.proc StickFunction
    call ConvertToByte
    or al, al
    je Measure
    cmp al, 4
    jae StickError
    mov ah, 0
    push bx
    mov bx, StickPositions
    add bx, ax
    mov al, [bx]
    pop bx
    jmp ReturnByteKeepingBx

    Measure:
    push bx
    mov dx, GAME_PORT
    mov cx, $0101                       ; at most 257 reads; after the first, CL is 0
    mov bx, $0F                         ; BL = the timers running, BH = the changes seen
    cli
    out dx, al                          ; start the timers

    WaitForChange:
    in al, dx
    and al, $0F
    cmp al, bl
    loope WaitForChange
    jcxz EndMeasure                     ; no more reads
    xor al, bl                          ; AL = the timers that stopped
    mov ah, cl                          ; AH = the low byte of the reads left
    push ax
    inc bh
    xor bl, al                          ; the others still run
    jmps WaitForChange

    ; Take the changes off the stack, the last one first.
    EndMeasure:
    or bh, bh
    je ReturnFirst
    mov dl, bh
    NextChange:
    mov bx, StickPositions
    mov cx, 4
    pop ax
    not ah                              ; the count left becomes the reads done, less 2
    add ah, dl                          ; one more for each change up to this one
    NextPosition:
    shr al, 1
    jae StillRunning                    ; this timer did not stop then
    mov [bx], ah
    StillRunning:
    inc bx
    loop NextPosition
    dec dl
    jne NextChange

    ReturnFirst:
    sti
    pop bx
    mov al, [StickPositions]
    jmp ReturnByteKeepingBx
.endproc

;; Gives an Illegal function call for <StickFunction> and <StrigFunction>.
.proc StickError
    jmp IllegalFunctionCall
.endproc

;; Runs `STRIG ON` and `STRIG OFF`, which set and clear <TriggersEnabled>.
;;
;; In: BX = the text, just after STRIG's token, at a byte that is skipped unseen, normally a space
;; Out: BX = the text after ON or OFF
;; Errors: Syntax error for anything else
;; Also: STRIGS (GWBAS)
.proc StrigStatement
    call GetNextCharacter
    cmp al, TOKEN_ON
    je TurnOn
    call CheckCharacter
    .byte TOKEN_OFF
    xor al, al
    jmps Store
    TurnOn:
    call GetNextCharacter               ; past the token
    mov al, $FF
    Store:
    mov [TriggersEnabled], al
    ret
.endproc

;; Returns `STRIG(n)`, about the joysticks' buttons, as -1 or 0.
;;
;; `STRIG(0)` tells whether joystick A's button was pressed since the last `STRIG(0)`, and `STRIG(1)` whether it is down
;; now. 2 and 3 do the same for joystick B.
;;
;; In: AccumulatorLow = n
;; Out: AccumulatorLow = the value, ValueType = 2
;; Errors: Illegal function call after `STRIG OFF`, or for n above 3
;; Also: STRIGF (GWBAS)
.proc StrigFunction
    mov al, [TriggersEnabled]
    or al, al
    je StickError
    call ConvertToByte
    cmp al, 4
    jae StickError
    test al, 1
    je SinceLastTime

    ; 1 or 3: the button now.
    mov ah, $10                         ; joystick A's button
    dec al
    je ReadNow
    mov ah, $40                         ; joystick B's
    ReadNow:
    call ReadTrigger
    jmp ByteToIntegerKeepingBx

    ; 0 or 2: what TimerTick saw, once.
    SinceLastTime:
    push bx
    mov bx, TriggerAPressed
    or al, al
    je Return
    inc bx                              ; TriggerBPressed
    Return:
    mov al, [bx]
    mov byte [bx], 0
    pop bx
    jmp ByteToIntegerKeepingBx
.endproc

;; Interrupt $1C, which the BIOS gives at each clock tick, 18.2 times a second. It counts the present sound down and
;; stops it at the end, and watches the light pen and the joysticks' buttons if the program wants them.
;;
;; It changes DX, which the BIOS's timer interrupt has saved.
.proc TimerTick
    pushf
    push ax
    push bp
    push si
    push di
    push ds
    mov dx, 0
    mov ds, dx
    mov ds, [BasicSegment]              ; BASIC's data segment, kept in segment 0

    mov ax, [SoundTicks]
    or al, ah
    je CheckPen                         ; no sound
    dec word [SoundTicks]
    jne CheckPen
    call StopSpeaker

    CheckPen:
    mov al, [PenEnabled]
    or al, al
    je CheckTriggers
    call PollPen
    CheckTriggers:
    mov al, [TriggersEnabled]
    or al, al
    je Return
    call PollTriggers
    Return:
    pop ds
    pop di
    pop si
    pop bp
    pop ax
    popf
    iret
.endproc

;; Ends the present sound at once, for `SOUND` with a duration of 0.
;;
;; Out: SoundTicks = 0
;; Keeps: BX, CX, DX
.proc EndSound
    mov byte [SoundWaiting], 0          ; no sound follows, so turn the speaker off
    mov ax, [SoundTicks]
    or ax, ax
    je SoundReturn
    ; Falls into <StopSpeaker>.
.endproc

;; Marks the present sound as ended, and turns the speaker off unless <WaitForSound> waits to start another one.
;;
;; Out: SoundTicks = 0, interrupts on
;; Keeps: BX, CX, DX
.proc StopSpeaker
    push dx
    cli
    test byte [SoundWaiting], $FF
    jne LeaveOn
    mov dx, SPEAKER_PORT
    in al, dx
    and al, $FC                         ; disconnect the speaker from the timer
    out dx, al
    LeaveOn:
    mov word [SoundTicks], 0
    sti
    pop dx
    ; Falls into <SoundReturn>.
.endproc

;; Returns, for <EndSound> when there is no sound.
.proc SoundReturn
    ret
.endproc

;; Reads the light pen at a clock tick after `PEN ON`. It stores where the pen is, and when the switch has just been
;; pressed it stores the place again as that of the press and sets <PenPressed>.
;;
;; Keeps: BX, CX, DX
.proc PollPen
    push bx
    push cx
    push dx
    mov ah, 4                           ; read the light pen
    int $10
    push ax
    or ah, ah
    je Compare                          ; no position
    mov [PenX], bx
    mov [PenY], ch
    mov [PenColumn], dx                 ; and PenRow
    Compare:
    pop ax
    mov al, [PenSwitch]
    xor al, ah
    je Return                           ; as at the last tick
    or ah, ah
    mov [PenSwitch], ah                 ; the flags stay
    je Return                           ; released
    mov [PenPressX], bx
    mov [PenPressY], ch
    mov [PenPressColumn], dx            ; and PenPressRow
    mov al, $FF
    mov [PenPressed], al
    Return:
    pop dx
    pop cx
    pop bx
    ret
.endproc

;; Reads the joysticks' buttons at a clock tick after `STRIG ON`, and sets <TriggerAPressed> or <TriggerBPressed> for
;; one that is down. One that is set already stays set until `STRIG` reads it.
;;
;; Keeps: BX, CX, DX
.proc PollTriggers
    push bx
    mov bx, TriggerAPressed
    cmp byte [bx], 0
    jne CheckB
    mov ah, $10                         ; joystick A's button
    call ReadTrigger
    mov [bx], al
    CheckB:
    inc bx                              ; TriggerBPressed
    cmp byte [bx], 0
    jne Return
    mov ah, $40                         ; joystick B's button
    call ReadTrigger
    mov [bx], al
    Return:
    pop bx
    ret
.endproc

;; Reads a joystick button from the game adapter.
;;
;; In: AH = its bit, $10 for joystick A or $40 for joystick B
;; Out: AL = $FF if it is pressed, else 0, AH = the same
;; Keeps: BX, CX, DX
.proc ReadTrigger
    push dx
    mov dx, GAME_PORT
    in al, dx
    and al, ah                          ; 0 when pressed
    dec al
    cbw                                 ; AH = $FF only for that
    mov al, ah
    pop dx
    ret
.endproc

;; Runs `BEEP`, and sounds the bell when character 7 is printed: 800 Hz for 4 clock ticks, a little over a fifth of a
;; second. It waits for the present sound to end first, but not for its own.
;;
;; Keeps: BX, CX
;; Also: BEEPS (GWBAS)
.proc BeepStatement
    call WaitForSound
    mov ax, 1491                        ; 1193180 Hz / 800 Hz
    mov dx, 4
    push dx                             ; the duration, for StartSound
    jmps StartSound
.endproc

;; Waits until the present sound has ended. <TimerTick> counts it down.
;;
;; If there is one, <SoundWaiting> stays set, so that the speaker is not turned off between two sounds.
;;
;; Out: DX = 0
;; Keeps: AX, BX, CX
.proc WaitForSound
    mov dx, [SoundTicks]
    or dh, dl
    je Return
    mov byte [SoundWaiting], $FF
    jmps WaitForSound
    Return:
    ret
.endproc
