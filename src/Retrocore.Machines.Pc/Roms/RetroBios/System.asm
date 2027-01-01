; retrocore: style=strict
;; The system's services, INT 11h, 12h and 15h, and the interrupts that no device here uses.

;; What INT 15h returns in AH for a service that it doesn't have.
NO_SERVICE = $86

;; Returns what the machine has: INT 11h.
;; Out: AX = the equipment
.proc EquipmentService
    push ds
    push DATA_SEGMENT
    pop ds
    mov ax,[Equipment]
    pop ds
    iret
.endproc

;; Returns the memory below the display adapter: INT 12h.
;; Out: AX = the kilobytes
.proc MemoryService
    push ds
    push DATA_SEGMENT
    pop ds
    mov ax,[MemorySize]
    pop ds
    iret
.endproc

;; The system's services: INT 15h.
;; In: AH = the service
.proc SystemService
    ; A key goes through unchanged, and the calls for other systems to take do nothing.
    cmp ah,$4F
    je Unchanged
    cmp ah,$90
    je Nothing
    cmp ah,$91
    je Nothing
    EnterService
    and byte [bp+Caller::FLAGS],~CARRY_FLAG & $FF
    cmp ah,$C0
    je Describe
    sub ah,$80
    cmp ah,9
    ja Fail
    mov bl,ah
    sub bh,bh
    shl bx,1
    cs
    jmp [bx + Services - ROM_BASE]

    Fail:
    mov byte [bp+Caller::AH_BYTE],NO_SERVICE
    FailWithCode:
    or byte [bp+Caller::FLAGS],CARRY_FLAG
    Done:
    LeaveService

    Succeed:
    mov byte [bp+Caller::AH_BYTE],0
    jmps Done

    Describe:
    mov word [bp+Caller::BL_BYTE],SystemDescription - ROM_BASE
    mov [bp+Caller::ES_WORD],cs
    jmps Succeed

    ; The memory above the first megabyte.
    Extended:
    ReadCmosWord CMOS_EXTENDED
    mov [bp+Caller::AL_BYTE],ax
    jmps Done

    Unchanged:
    push bp
    mov bp,sp
    or byte [bp+6],CARRY_FLAG
    pop bp
    iret

    Nothing:
    push bp
    mov bp,sp
    and byte [bp+6],~CARRY_FLAG & $FF
    pop bp
    mov ah,0
    iret

    ;; The routines of AH 80h to 89h.
    Services:
    .word Succeed - ROM_BASE, Succeed - ROM_BASE, Succeed - ROM_BASE, EventWait - ROM_BASE
    .word Joysticks - ROM_BASE, Succeed - ROM_BASE, Wait - ROM_BASE, MoveBlock - ROM_BASE, Extended - ROM_BASE
    .word StartProtected - ROM_BASE

    ; AH 83h: set bit 7 of the caller's byte after a time, or with AL 1, not.
    EventWait:
    cmp byte [bp+Caller::AL_BYTE],1
    je Cancel
    cli
    test byte [WaitActive],1
    jnz FailBusy
    mov ax,[bp+Caller::ES_WORD]
    mov [WaitFlag + 2],ax
    mov ax,[bp+Caller::BL_BYTE]
    mov [WaitFlag],ax
    call StartWait
    jmps Succeed
    FailBusy:
    mov byte [bp+Caller::AH_BYTE],0
    jmps FailWithCode
    Cancel:
    cli
    call StopPeriods
    mov byte [WaitActive],0
    jmps Succeed

    ; AH 86h: come back after a time.
    Wait:
    cli
    test byte [WaitActive],1
    jnz FailBusy
    mov [WaitFlag + 2],ds
    mov word [WaitFlag],WaitActive
    call StartWait
    Waiting:
    sti
    hlt
    test byte [WaitActive],$80
    jz Waiting
    mov byte [WaitActive],0
    jmp Succeed
.endproc

;; Starts the clock's periods for a wait.
;; In: CX = the high word of the microseconds
;;     DX = the low word
.proc StartWait
    mov [WaitCount + 2],cx
    mov [WaitCount],dx
    mov byte [WaitActive],1
    mov ah,PERIODIC_BIT
    jmp EnableClockInterrupt
.endproc

;; Ends an interrupt of the first controller that nothing handles.
.proc MasterInterrupt
    push ax
    mov al,END_OF_INTERRUPT
    out MASTER_PIC,al
    pop ax
    iret
.endproc

;; Ends an interrupt of the second controller that nothing handles.
.proc SlaveInterrupt
    ; Falls into EndSlaveInterrupt.
.endproc

;; Ends an interrupt of the second controller, and goes back.
.proc EndSlaveInterrupt
    push ax
    mov al,END_OF_INTERRUPT
    out SLAVE_PIC,al
    out MASTER_PIC,al
    pop ax
    iret
.endproc

;; Passes interrupt 9 on as the PC's interrupt 2, which ends it at the first controller.
.proc RedirectedInterrupt
    push ax
    mov al,END_OF_INTERRUPT
    out SLAVE_PIC,al
    pop ax
    int $0A
    iret
.endproc

;; The coprocessor's interrupt, which programs expect as the NMI.
.proc CoprocessorInterrupt
    push ax
    sub al,al
    out $F0,al
    mov al,END_OF_INTERRUPT
    out SLAVE_PIC,al
    out MASTER_PIC,al
    pop ax
    int $02
    iret
.endproc

;; The NMI, which no part here causes.
.proc NmiInterrupt
    iret
.endproc
