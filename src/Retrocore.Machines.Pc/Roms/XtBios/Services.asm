; retrocore: style=strict

;; The system's services, and the joysticks.

;; Interrupt $15, which is the cassette in the IBM PC. Of the PC AT's functions it has those that don't need an 80286 or
;; the AT's clock.
;; In: AH = $80, $81 or $82 to open a device, close it, or end a program; $84 to read the joysticks; $85 for a press of
;;     the SysRq key; $88 to read how much memory there is over 1 MB, which is none; $90 for a device that a program
;;     begins to wait for, $91 for one that is done; $C0 for where <SystemDescription> is
;; Out: carry = set after an error, AH = $86 when there is no such function
;;
;; Nothing in the BIOS does more for $80, $81, $82, $85, $90 and $91 than return. An operating system that runs several
;; programs takes them over.
;; Also: CASSETTE_IO_1 (PCAT86)
.proc SystemServices
    sti
    cmp ah, $80
    jnc NotCassette
    ;; Also: C1 (PCAT86)
    BadFunction:
    mov ah, $86
    stc
    ;; Also: C1_F (PCAT86)
    Return:
    retf 2                              ; drops the flags that the interrupt saved
    NotCassette:
    cmp ah, $C0
    je FindDescription
    sub ah, $80
    jz Succeed
    dec ah                              ; $81
    jz Succeed
    dec ah                              ; $82
    jz Succeed
    dec ah                              ; $83 has the AT's clock mark a time, and is an error here
    dec ah                              ; $84
    jz ReadJoysticks
    dec ah                              ; $85
    jz Succeed
    dec ah                              ; $86 and $87, which are errors too
    dec ah
    dec ah                              ; $88
    jz ReadMemorySizeAbove
    sub ah, 8                           ; $90
    jz Succeed
    dec ah                              ; $91
    jz ReturnAtOnce
    jmps BadFunction
    Succeed:
    clc
    jmps Return
    ReturnAtOnce:
    iret
.endproc

;; Function $C0.
;; Out: ES:BX = <SystemDescription>, AH = 0
;; Also: CONF_PARMS (PCAT86)
.proc FindDescription
    push cs
    pop es
    mov bx, SystemDescription-ROM_BASE
    xor ah, ah
    jmps SystemServices::Return
.endproc

;; Function $88: how much memory there is over 1 MB. An 8088 can't have any.
;; Out: AX = 0
;; Also: EXT_MEMORY (PCAT86)
.proc ReadMemorySizeAbove
    xor ax, ax
    iret
.endproc

;; Function $84.
;; In: DX = 0 for the buttons, 1 for the sticks
;; Out: AL = the buttons in bits 4 to 7, 0 for one that is down, or AX, BX, CX and DX = the first stick's X and Y, and
;;     the second one's, 0 when there is none
;; Also: JOY_STICK (PCAT86)
.proc ReadJoysticks
    sti
    mov ax, dx
    mov dx, GamePort
    or al, al
    jz Buttons
    dec al
    jz Sticks
    jmps SystemServices::BadFunction
    ;; Also: JOY_1 (PCAT86)
    Done:
    sti
    jmps SystemServices::Return
    ;; Also: JOY_2 (PCAT86)
    Buttons:
    in al, dx
    and al, $F0
    jmps Done
    ;; Also: JOY_3 (PCAT86)
    Sticks:
    mov bl, 1
    call ReadStick
    push cx
    mov bl, 2
    call ReadStick
    push cx
    mov bl, 4
    call ReadStick
    push cx
    mov bl, 8
    call ReadStick
    mov dx, cx
    pop cx
    pop bx
    pop ax
    jmps Done
.endproc

;; Measures one of the sticks' resistors, by how long its line of <GamePort> stays 1.
;; In: BL = the line's bit
;; Out: CX = the time
;; Keeps: DX
;; Also: TEST_CORD (PCAT86)
.proc ReadStick
    push dx
    cli
    mov al, 0                           ; hold counter 0's count, which goes down by twos, to read
    out TimerControl, al
    jmps *+2
    in al, Timer0
    jmps *+2
    mov ah, al
    in al, Timer0
    xchg ah, al
    push ax
    mov cx, $04FF
    out dx, al                          ; any write starts the four lines
    jmps WaitForEnd
    ;; Also: TEST_CORD_1 (PCAT86)
    WaitForEnd:
    in al, dx
    test bl, al
    loopne WaitForEnd
    cmp cx, 0
    pop cx
    jnz HasEnded
    sub cx, cx
    jmps HaveValue
    ;; Also: TEST_CORD_2 (PCAT86)
    HasEnded:
    mov al, 0                           ; hold the count again
    out TimerControl, al
    jmps *+2
    in al, Timer0
    mov ah, al
    jmps *+2
    in al, Timer0
    xchg ah, al
    cmp cx, ax
    jae NoWrap

    ; The count went through 0.
    push dx
    mov dx, $FFFF
    sub dx, ax
    add cx, dx
    pop dx
    jmps HaveTime
    ;; Also: TEST_CORD_4 (PCAT86)
    NoWrap:
    sub cx, ax
    ;; Also: TEST_CORD_5 (PCAT86)
    HaveTime:
    and cx, $1FF0                       ; by 16s
    shr cx, 1
    shr cx, 1
    shr cx, 1
    shr cx, 1
    ;; Also: TEST_CORD_3 (PCAT86)
    HaveValue:
    sti
    mov dx, GamePort
    push cx
    push ax

    ; Wait until the others have ended too, for the next one.
    mov cx, $04FF
    ;; Also: TEST_CORD_6 (PCAT86)
    WaitForAll:
    in al, dx
    test al, $0F
    loopne WaitForAll
    pop ax
    pop cx
    pop dx
    ret
.endproc

    .res $F6000-*, $CC
