; retrocore: style=strict
;; The joysticks: INT 15h with AH 84h.

;; The Game Control Adapter's port. A write starts a time for each axis, whose bit, from 0 to 3, is on until its end.
GAME_PORT = $201

;; The counts of the timer's first counter, two for each of its clocks, after which an axis has no joystick.
JOYSTICK_LIMIT = 4000

;; Returns the joysticks' buttons or places.
;; In: DX = 0 for the buttons, 1 for the places
.proc Joysticks
    cmp dx,1
    je Places
    jb Buttons
    jmp SystemService::Fail
    Buttons:
    mov dx,GAME_PORT
    in al,dx
    and al,$F0
    mov [bp+Caller::AL_BYTE],al
    jmp SystemService::Done

    ; All four at once: BL has the axes whose time runs, and SI the time when it began.
    Places:
    sub ax,ax
    mov [bp+Caller::AL_BYTE],ax
    mov [bp+Caller::BL_BYTE],ax
    mov [bp+Caller::CL_BYTE],ax
    mov [bp+Caller::DL_BYTE],ax
    mov dx,GAME_PORT
    mov bl,$0F
    cli
    call ReadTimer
    mov si,ax
    out dx,al
    Next:
    in al,dx
    and al,bl
    mov bh,bl
    xor bh,al
    mov bl,al
    call ReadTimer
    mov cx,si
    sub cx,ax
    cmp cx,JOYSTICK_LIMIT
    ja End
    shr cx,4

    ; Keep the time of each axis that ended now.
    test bh,$01
    jz NotFirstX
    mov [bp+Caller::AL_BYTE],cx
    NotFirstX:
    test bh,$02
    jz NotFirstY
    mov [bp+Caller::BL_BYTE],cx
    NotFirstY:
    test bh,$04
    jz NotSecondX
    mov [bp+Caller::CL_BYTE],cx
    NotSecondX:
    test bh,$08
    jz NotSecondY
    mov [bp+Caller::DL_BYTE],cx
    NotSecondY:
    or bl,bl
    jnz Next
    End:
    sti
    jmp SystemService::Done
.endproc

;; Reads the timer's first counter, which counts down by two with each of its clocks.
;; Out: AX = the count
;; Keeps: BX, CX, DX, BP, SI, DI
.proc ReadTimer
    mov al,0
    out TIMER + 3,al
    in al,TIMER
    mov ah,al
    in al,TIMER
    xchg al,ah
    ret
.endproc
