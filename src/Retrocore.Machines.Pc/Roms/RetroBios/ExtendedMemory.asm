; retrocore: style=strict
;; The memory above the first megabyte: INT 15h with AH 87h, which moves it, and 89h, which stays in protected mode.

; The caller's descriptors: the four that the BIOS uses, at their offsets in the table.

;; The table itself.
MOVE_TABLE = $08
;; The memory to read.
MOVE_SOURCE = $10
;; The memory to write.
MOVE_TARGET = $18
;; The BIOS's code.
MOVE_CODE = $20

;; The move's result in <SCRATCH_PORT> until it has ended: an exception.
MOVE_FAILED = $02

;; Moves words in protected mode, for <SystemService>. The processor leaves protected mode only by a reset, and a
;; shutdown brings one sooner than the keyboard controller does.
;; In: ES:SI = the table of descriptors
;;     CX = the words, up to 8000h
.proc MoveBlock
    cli
    mov [ResumeAddress],sp
    mov [ResumeAddress + 2],ss
    mov ah,LINE_20_ON
    call SetLine20
    mov al,CMOS_RESUME | $80
    mov ah,RESUME_BLOCK_MOVE
    call WriteCmos
    mov al,MOVE_FAILED
    out SCRATCH_PORT,al

    ; Fill in the table's own descriptor and the code's.
    mov ax,es
    mov dx,ax
    shl ax,4
    shr dx,12
    add ax,si
    adc dl,0
    es
    mov word [si+MOVE_TABLE],$2F
    es
    mov [si+MOVE_TABLE + 2],ax
    es
    mov [si+MOVE_TABLE + 4],dl
    es
    mov word [si+MOVE_CODE],$FFFF
    es
    mov word [si+MOVE_CODE + 2],0
    es
    mov word [si+MOVE_CODE + 4],$9B0F

    es
    lgdt [si+MOVE_TABLE]
    cs
    lidt [NoInterrupts - ROM_BASE]
    mov ax,1
    lmsw ax
    jmpf MOVE_CODE:Inside - ROM_BASE

    Inside:
    mov ax,MOVE_SOURCE
    mov ds,ax
    mov ax,MOVE_TARGET
    mov es,ax
    sub si,si
    sub di,di
    rep
    movsw
    sub al,al
    out SCRATCH_PORT,al

    ; With no table of interrupts this shuts the processor down, and the board resets it.
    int3

    ;; A table of interrupts with nothing in it.
    NoInterrupts:
    .word 0, 0, 0
.endproc

;; Goes back to the caller of <MoveBlock> after the reset. DS is the variables' segment.
.proc FinishBlockMove
    mov ss,[ResumeAddress + 2]
    mov sp,[ResumeAddress]
    mov bp,sp
    mov ah,LINE_20_LOW
    call SetLine20
    in al,SCRATCH_PORT
    mov [bp+Caller::AH_BYTE],al
    and byte [bp+Caller::FLAGS],~(CARRY_FLAG | ZERO_FLAG) & $FF
    or al,al
    mov al,ZERO_FLAG
    jz Done
    mov al,CARRY_FLAG
    Done:
    or [bp+Caller::FLAGS],al
    LeaveService
.endproc

; The caller's descriptors for <StartProtected>.

;; The table of interrupts.
PROTECTED_INTERRUPTS = $10
;; The segment that DS gets.
PROTECTED_DATA = $18
;; The segment that ES gets.
PROTECTED_EXTRA = $20
;; The segment that SS gets.
PROTECTED_STACK = $28
;; The segment that CS gets.
PROTECTED_CODE = $30
;; The BIOS's code.
PROTECTED_BIOS = $38

;; Goes to protected mode and back to the caller there, for <SystemService>: AH 89h. AX and BP change.
;; In: ES:SI = the table of descriptors
;;     BP = the <Caller>, whose BH has the interrupt of the first controller's first line, and BL the second one's
.proc StartProtected
    cli
    mov ah,LINE_20_ON
    call SetLine20

    ; The controllers begin again at the caller's interrupts, with every line held back.
    mov al,$11
    out MASTER_PIC,al
    out SLAVE_PIC,al
    mov al,[bp+Caller::BH_BYTE]
    out MASTER_PIC + 1,al
    mov al,[bp+Caller::BL_BYTE]
    out SLAVE_PIC + 1,al
    mov al,$04
    out MASTER_PIC + 1,al
    mov al,$02
    out SLAVE_PIC + 1,al
    mov al,$01
    out MASTER_PIC + 1,al
    out SLAVE_PIC + 1,al
    mov al,$FF
    out MASTER_PIC + 1,al
    out SLAVE_PIC + 1,al

    ; The BIOS's own descriptor, for the few instructions after the change.
    es
    mov word [si+PROTECTED_BIOS],$FFFF
    es
    mov word [si+PROTECTED_BIOS + 2],0
    es
    mov word [si+PROTECTED_BIOS + 4],$9B0F
    es
    mov word [si+PROTECTED_BIOS + 6],0
    es
    lgdt [si+MOVE_TABLE]
    es
    lidt [si+PROTECTED_INTERRUPTS]

    ; The return's offset waits in BP, as the stack changes.
    popa
    add sp,4
    pop bp
    add sp,4
    smsw ax
    or al,1
    lmsw ax
    jmpf PROTECTED_BIOS:Inside - ROM_BASE
    Inside:
    mov ax,PROTECTED_DATA
    mov ds,ax
    mov ax,PROTECTED_EXTRA
    mov es,ax
    mov ax,PROTECTED_STACK
    mov ss,ax
    push PROTECTED_CODE
    push bp
    mov ah,0
    retf
.endproc
