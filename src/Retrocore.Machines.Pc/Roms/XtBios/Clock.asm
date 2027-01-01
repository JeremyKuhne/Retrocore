; retrocore: style=strict

;; The time of day and the count of days, the speaker, and the test of the memory.

;; Interrupt $1A: the ticks since midnight, and the days. The XT has no clock with a battery.
;; In: AH = 0 to read the ticks, 1 to set them, 10 to read the days, 11 to set them; CX and DX as each function has
;;     them
;; Out: carry = set when there is no such function; AH = 0 unless it is over 11; CX and DX as each function has them
;; Keeps: DS
;; Also: TIME_OF_DAY_1 (PCAT86)
.proc ClockServices
    sti
    cmp ah, 12
    cmc                                 ; carry = set when there is no such function
    jc Return
    push ds
    call SetDataSegment
    push si
    mov al, ah
    cbw
    add ax, ax
    mov si, ax
    cli
    cs
    call word [si+ClockFunctions-ROM_BASE]
    sti
    mov ah, 0
    pop si
    pop ds
    ;; Also: TIME_9 (PCAT86)
    Return:
    retf 2                              ; drops the flags that the interrupt saved
.endproc

;; What <ClockServices> calls, by AH.
;; Also: RTC_TB (PCAT86)
ClockFunctions:
    .word ReadTicks-ROM_BASE
    .word SetTicks-ROM_BASE
    .word NoFunction-ROM_BASE
    .word NoFunction-ROM_BASE
    .word NoFunction-ROM_BASE
    .word NoFunction-ROM_BASE
    .word NoFunction-ROM_BASE
    .word NoFunction-ROM_BASE
    .word NoFunction-ROM_BASE
    .word NoFunction-ROM_BASE
    .word ReadDays-ROM_BASE
    .word SetDays-ROM_BASE

;; Function 0.
;; Out: CX:DX = <TicksHigh> and <Ticks>, AL = <MidnightPassed>, which becomes 0
;; Also: RTC_00 (PCAT86)
.proc ReadTicks
    mov al, [MidnightPassed]
    mov byte [MidnightPassed], 0
    mov cx, [TicksHigh]
    mov dx, [Ticks]
    ret
.endproc

;; Function 1.
;; In: CX:DX = the ticks
;; Also: RTC_10 (PCAT86)
.proc SetTicks
    mov [Ticks], dx
    mov [TicksHigh], cx
    mov byte [MidnightPassed], 0
    ret
.endproc

;; Functions 2 to 9. Those to 7 are the PC AT's clock's.
;; Out: carry = set
.proc NoFunction
    stc
    ret
.endproc

;; Function 10.
;; Out: CX = <Days>
.proc ReadDays
    mov cx, [Days]
    ret
.endproc

;; Function 11.
;; In: CX = the days
.proc SetDays
    mov [Days], cx
    ret
.endproc

    .res $FEC59-*, $CC

;; Where the PC's BIOS has <DisketteServices>, for programs that go there.
.proc OldDiskette
    jmp DisketteServices
.endproc

;; Sounds the speaker for a time.
;; In: BL = how many times 1/64 second, CX = what divides the timer's 1,193,182 Hz
;; Out: BL = 0, CX = 0, AX = changed
;; Also: BEEP (PCAT86)
.proc Beep
    pushf
    cli
    mov al, %10110110
    out TimerControl, al
    nop
    mov al, cl
    out Timer2, al
    nop
    mov al, ch
    out Timer2, al
    in al, BoardControl
    mov ah, al
    or al, TIMER2_GATE+SPEAKER_ON
    out BoardControl, al
    popf
    ;; Also: G7 (XTTR83)
    Wait:
    mov cx, 1035                        ; 1/64 second
    call WaitForRefreshes
    dec bl
    jnz Wait
    pushf
    cli
    in al, BoardControl                 ; off, and nothing else changed
    or al, <(~(TIMER2_GATE+SPEAKER_ON))
    and ah, al
    mov al, ah
    and al, <(~(TIMER2_GATE+SPEAKER_ON))
    out BoardControl, al
    popf
    mov cx, 1035                        ; and 1/64 second of silence
    call WaitForRefreshes
    pushf
    cli
    in al, BoardControl                 ; the two bits as they were
    and al, TIMER2_GATE+SPEAKER_ON
    or al, ah
    out BoardControl, al
    popf
    ret
.endproc

;; Waits for a time, measured by the memory's refresh, whose channel of the DMA controller counts its addresses up. The
;; address's low byte, without its bit 0, changes at each other one.
;; In: CX = how many times 15.09 microseconds, or 0 for no time
;; Out: CX = 0
;; Keeps: AX
;; Also: WAITF (PCAT86)
.proc WaitForRefreshes
    push ax
    shr cx, 1                           ; by twos, which version 2 rounds up
.if VERSION >= 2
    adc cx, 0
.endif
    jcxz Done
    out DmaByteOrder, al                ; the low byte comes first
    ;; Also: WAITF1 (PCAT86)
    Wait:
    pushf
    cli
    WaitForChange:
    in al, DmaAddress0
    and al, $FE
    cmp ah, al
    mov ah, al
    in al, DmaAddress0                  ; the high byte, which is not needed
    je WaitForChange
    popf
    loop Wait
    Done:
    pop ax
    ret
.endproc

;; Shows a segment's address, as `xxxx0 `.
;; In: DX = the segment
;; Also: PRT_SEG (PCAT86)
.proc PrintSegment
    mov al, dh
    call PrintByte
    mov al, dl
    call PrintByte
    mov al, '0'
    call PrintCharacter
    mov al, ' '
    call PrintCharacter
    ret
.endproc

;; Tests memory: writes each number (but 0 in version 2) to its first byte, fills it, and goes over it five times,
;; down and up by turns, reading what the last pass wrote and writing something else. The words are $55AA, $AA55,
;; $FFFE, $0201 and at last 0, and in version 1 $FFFF and $0101 in place of the third and the fourth.
;; In: CX = the number of words, DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;;
;; A fault of version 1, which version 2 corrects: zero is set too when only a word's high byte was wrong, so the memory
;; is taken for good.
;; Also: STGTST_CNT (XTTR83)
.proc TestMemory
    mov bx, cx
    cld
    sub di, di

    ; The numbers.
.if VERSION >= 2
    mov ah, $FF
.else
    sub ax, ax
.endif
    ;; Also: C2_1 (XTTR83)
    NextNumber:
.if VERSION >= 2
    mov [di], ah
.else
    mov [di], al
.endif
    mov al, [di]
    xor al, ah
.if VERSION >= 2
    jnz Return
    dec ah
.else
    jnz Return
    inc ah
    mov al, ah
.endif
    jnz NextNumber

    ; DX is what the next pass reads.
    mov ax, $55AA
    mov dx, ax
    rep
    stosw
    in al, BoardControl                 ; clear what the parity checks have found so far
    or al, $30
    out BoardControl, al
    nop
    and al, $CF
    out BoardControl, al

    ; The last word, and down from there.
    dec di
    dec di
    std
    mov si, di
    mov cx, bx
    NextDown1:
    lodsw
    xor ax, dx
    jnz Failed
    mov ax, $AA55
    stosw
    loop NextDown1

    ; Up again.
    cld
    inc di
    inc di
    mov si, di
    mov cx, bx
    mov dx, ax
    NextUp1:
    lodsw
    xor ax, dx
    jnz Failed
.if VERSION >= 2
    dec ax                              ; $FFFE
    dec ax
.else
    mov ax, $FFFF
.endif
    stosw
    loop NextUp1

    ; Down.
    dec di
    dec di
    std
    mov si, di
    mov cx, bx
    mov dx, ax
    NextDown2:
    lodsw
    xor ax, dx
    jnz Failed
.if VERSION >= 2
    mov ax, $0201
.else
    mov ax, $0101
.endif
    stosw
    loop NextDown2

    ; Up, writing the zero that the comparison leaves.
    cld
    inc di
    inc di
    mov si, di
    mov cx, bx
    mov dx, ax
    NextUp2:
    lodsw
    xor ax, dx
.if VERSION >= 2
    stosw
    loope NextUp2
    jnz Failed
.else
    jnz Failed
    stosw
    loop NextUp2
.endif

    ; And down, reading the zeros.
    dec di
    dec di
    std
    mov si, di
    mov cx, bx
    mov dx, ax
    NextDown3:
    lodsw
    xor ax, dx
.if VERSION >= 2
    loope NextDown3
    jnz Failed
.else
    jnz Failed
    loop NextDown3
.endif
    in al, BoardStatus
    and al, $C0                         ; the parity errors
    mov al, 0
.if VERSION >= 2
    Done:
    jmps Return
    nop

    ; The wrong bits of the word's low byte, or else of its high one.
    Failed:
    cmp al, 0
    jnz Return
    or al, ah
    ;; Also: C7 (XTTR83)
    Return:
    cld
    ret
.else
    ;; Also: C7 (XTTR83)
    Return:
    cld
    ret

    ; The wrong bits of the word's low byte, or else of its high one.
    Failed:
    cmp al, 0
    jnz Return
    mov al, ah
    jmps Return
.endif
.endproc

    .res $FEF57-*, $CC
