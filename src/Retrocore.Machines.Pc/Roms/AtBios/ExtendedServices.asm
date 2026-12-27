; retrocore: style=strict

;; Interrupt $15 of the IBM PC AT: waits, the joysticks, the memory over 1 MB, and protected mode. In the IBM PC it has
;; the cassette, which the AT hasn't got.

;; Interrupt $15.
;; In: AH = $80, $81 or $82 to open a device, close it, or end a program; $83 to have a byte marked when a time is over,
;;     $84 to read the joysticks; $85 for a press of the SysRq key; $86 to wait; $87 to move a block of memory; $88 to
;;     read how much memory there is over 1 MB; $89 to enter protected mode; $90 for a device that a program begins to
;;     wait for, $91 for one that is done; in the versions of 1985 also $C0 for where <SystemDescription> is
;; Out: carry = set after an error, AH = $86 when there is no such function
;;
;; Nothing in the BIOS does more for $80, $81, $82, $85, $90 and $91 than return. An operating system that runs several
;; programs takes them over.
;; Also: CASSETTE_IO_1 (PCAT86)
.proc SystemServices
    sti
    cmp ah, $80
    jb BadFunction
.if VERSION >= 2
    cmp ah, $C0
    je FindDescription
.endif
    sub ah, $80
    or ah, ah
    jz OpenDevice
    dec ah
    jz CloseDevice
    dec ah
    jz EndProgram
    dec ah
    jz MarkLater
    dec ah
.if VERSION >= 2
    jnz NotJoystick
    jmp ReadJoysticks
    ;; Also: NOT_JOYSTICK (PCAT86)
    NotJoystick:
.else
    jz ReadJoysticks
.endif
    dec ah
    jz SysRqKey
    dec ah
    jz Wait
    dec ah
    jnz TryMemorySize
    jmp MoveBlock
    ;; Also: C1_A (PCAT86)
    Wait:
    jmp WaitForTime
    ;; Also: C1_B (PCAT86)
    TryMemorySize:
    dec ah
    jnz TryProtectedMode
    jmp ReadMemorySizeAbove
    ;; Also: C1_C (PCAT86)
    TryProtectedMode:
    dec ah
    jnz TryDevice
    jmp EnterProtectedMode
    ;; Also: C1_D (PCAT86)
    TryDevice:
    sub ah, 7
    jnz TryDeviceDone
    jmp DeviceBusy
    ;; Also: C1_E (PCAT86)
    TryDeviceDone:
    dec ah
    jnz BadFunction
    jmp DeviceDone
    ;; Also: C1 (PCAT86)
    BadFunction:
    mov ah, $86
    stc
    ;; Also: C1_F (PCAT86)
    Return:
    retf 2                              ; drops the flags that the interrupt saved
    ;; Also: DEV_OPEN (PCAT86)
    OpenDevice:
    ;; Also: DEV_CLOSE (PCAT86)
    CloseDevice:
    ;; Also: PROG_TERM (PCAT86)
    EndProgram:
    ;; Also: SYS_REQ (PCAT86)
    SysRqKey:
    jmps Return
.endproc

.if VERSION >= 2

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
.endif

;; Function $83: has the clock's interrupt set a byte to $80 when a time is over, and returns at once.
;; In: CX:DX = the microseconds, 32 bits, which count by 976, but 65,536 fewer in the version of 1984, ES:BX = the byte,
;;     in the versions of 1985 AL = 0, or 1 to stop a wait that was asked for
;; Out: carry = set when another wait goes on
;; Also: EVENT_WAIT (PCAT86)
.proc MarkLater
    push ds
    call SetDataSegment
.if VERSION >= 2
    or al, al
    jz Start
    dec al
    jz Stop
.else
    test byte [WaitState], 1
    jz IsFree
.endif
    pop ds
    stc
    jmps SystemServices::Return
.if VERSION >= 2
    ;; Also: EVENT_WAIT_2 (PCAT86)
    Start:
    cli
    test byte [WaitState], 1
    jz IsFree
    sti
    pop ds
    stc
    jmps SystemServices::Return
.endif
    ;; Also: EVENT_WAIT_1 (PCAT86)
    IsFree:
.if VERSION >= 2
    in al, SecondInterruptMask
    jmps *+2
.else
    cli
    in al, SecondInterruptMask
.endif
    and al, $FE                         ; the clock's interrupt on: IRQ 8
    out SecondInterruptMask, al
    mov [WaitFlagSegment], es
    mov [WaitFlagOffset], bx
    mov [WaitTimeHigh], cx
    mov [WaitTime], dx
    mov byte [WaitState], 1
.if VERSION >= 2
    mov al, ClockStatusB
    call ReadCmos
.else
    mov al, $0B
    out CmosAddress, al
    in al, CmosData
.endif
    and al, $7F
    or al, $40                          ; an interrupt 1,024 times a second
    push ax
.if VERSION >= 2
    mov ah, al
    mov al, ClockStatusB
    call WriteCmos
    pop ax
    pop ds
    sti
    clc
    jmps SystemServices::Return
    ;; Also: EVENT_WAIT_3 (PCAT86)
    Stop:
    push ax
    cli
    mov ax, BOTH*ClockStatusB
    call ReadCmos
    and al, $BF                         ; no more interrupts
    xchg ah, al
    call WriteCmos
    pop ax
    mov byte [WaitState], 0
.else
    mov al, $0B
    out CmosAddress, al
    pop ax
    out CmosData, al
.endif
    sti
    pop ds
.if VERSION >= 2
    clc
.endif
    jmps SystemServices::Return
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
.if VERSION >= 2
    jmp SystemServices::BadFunction
.else
    jmps SystemServices::BadFunction
.endif
    ;; Also: JOY_1 (PCAT86)
    Done:
    sti
.if VERSION >= 2
    jmp SystemServices::Return
.else
    jmps SystemServices::Return
.endif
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
.if VERSION >= 2
    shr cx, 4
.else
    shr cx, 1
    shr cx, 1
    shr cx, 1
    shr cx, 1
.endif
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

;; Function $86: waits.
;; In: CX:DX = the microseconds, 32 bits, which count by 976, but 65,536 fewer in the version of 1984
;; Out: carry = set when another wait goes on
;; Also: WAIT (PCAT86)
.proc WaitForTime
    push ds
    call SetDataSegment
    test byte [WaitState], 1
    jz IsFree
    pop ds
    stc
    jmp SystemServices::Return
    ;; Also: WAIT_1 (PCAT86)
    IsFree:
    cli
    in al, SecondInterruptMask
.if VERSION >= 2
    jmps *+2
.endif
    and al, $FE                         ; the clock's interrupt on: IRQ 8
    out SecondInterruptMask, al
    mov [WaitFlagSegment], ds
    mov word [WaitFlagOffset], WaitState ; the clock's interrupt marks its own flag
    mov [WaitTimeHigh], cx
    mov [WaitTime], dx
    mov byte [WaitState], 1
.if VERSION >= 2
    push ax
    mov ax, BOTH*ClockStatusB
    call ReadCmos
.else
    mov al, $0B
    out CmosAddress, al
    in al, CmosData
.endif
    and al, $7F
    or al, $40                          ; an interrupt 1,024 times a second
.if VERSION >= 2
    xchg ah, al
    call WriteCmos
    pop ax
    sti
    push cx
    push dx

    ; Go on after some time even if the clock stands still.
    xchg dx, cx
.else
    push ax
    mov al, $0B
    out CmosAddress, al
    pop ax
    out CmosData, al
    sti
.endif
    ;; Also: WAIT_2 (PCAT86)
    Wait:
    test byte [WaitState], $80
.if VERSION >= 2
    loope Wait
    jnz Done
    sub dx, 1
    jnc Wait
    ;; Also: WAIT_9 (PCAT86)
    Done:
    mov byte [WaitState], 0
    pop dx
    pop cx
    pop ds
    clc
.else
    jz Wait
    mov byte [WaitState], 0
    pop ds
.endif
    jmp SystemServices::Return
.endproc

;; Function $87: moves a block of memory, also over 1 MB, which takes protected mode. An 80286 only leaves that by a
;; reset, after which <CmosShutdown> has the startup come back to <MoveBlock::MovedBlock>.
;; In: ES:SI = a table of six descriptors, as in <MOVE_GDT>, of which <MOVE_SOURCE> and <MOVE_TARGET> are filled in and
;;     the rest is 0, CX = the number of words, up to $8000
;; Out: AH = 0, or 1 after a parity error, 2 when something else went wrong in protected mode, 3 when address line 20
;;     doesn't work, in the versions of 1985 also carry = set after an error, and zero = set when all is well
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;;
;; No interrupt can come in meanwhile, which is a long time for a large block.
;; Also: BLOCKMOVE (PCAT86)
.proc MoveBlock
.if VERSION = 1
    cli
.endif
    cld
    pusha
    push es
    push ds
.if VERSION >= 2
    call SetDataSegment
    mov [FarPointerSegment], ss         ; the stack after the reset
    mov [FarPointer], sp

    ; The table's own address, 24 bits.
    mov ax, es
    mov ds, ax
    mov dh, ah
    shr dh, 4
    shl ax, 4
    add ax, si
    adc dh, 0
    mov word [si+MOVE_GDT+DescriptorLimit], SEGMENT_64K
    mov [si+MOVE_GDT+DescriptorBase], ax
    mov [si+MOVE_GDT+DescriptorBaseHigh], dh
    mov word [si+MOVE_GDT+DescriptorReserved], 0

    ; The BIOS.
    mov word [si+MOVE_CODE+DescriptorLimit], SEGMENT_64K
    mov word [si+MOVE_CODE+DescriptorBase], ROM_LOW
    mov byte [si+MOVE_CODE+DescriptorBaseHigh], ROM_HIGH
    mov byte [si+MOVE_CODE+DescriptorAccess], CODE_ACCESS
    mov word [si+MOVE_CODE+DescriptorReserved], 0

    ; The stack.
    mov ax, ss
    mov dh, ah
    shr dh, 4
    shl ax, 4
    mov word [si+MOVE_STACK+DescriptorLimit], SEGMENT_64K
    mov [si+MOVE_STACK+DescriptorBase], ax
    mov [si+MOVE_STACK+DescriptorBaseHigh], dh
    mov byte [si+MOVE_STACK+DescriptorAccess], DATA_ACCESS
.else
    sub al, al
    out Checkpoint, al
.endif
    mov ah, A20_ON                      ; or addresses go round at 1 MB
    call SetA20
    cmp al, 0
    jz HaveA20
    mov al, 3
    out Checkpoint, al
.if VERSION >= 2
    jmps MovedBlock
.else
    jmp MovedBlock
.endif
    HaveA20:
.if VERSION >= 2
    mov ax, 9*HIGH+CmosShutdown+NMI_OFF ; what the startup does after the reset
    call WriteCmos
    sub al, al
    out Checkpoint, al
.else
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    jmps *+2
    mov al, 9
    out CmosData, al
    mov ax, es
    mov bx, si
    mov dh, ah
    and dh, $F0
    shr dh, 4
    and ah, $0F
    shl ax, 4
    add bx, ax
    jnc HaveBase
    inc dh
    HaveBase:
    es
    mov [si+MOVE_GDT+DescriptorBaseHigh], dh
    es
    mov [si+MOVE_GDT+DescriptorBase], bx
    es
    mov word [si+MOVE_GDT+DescriptorLimit], SEGMENT_64K
    es
    mov word [si+MOVE_GDT+DescriptorReserved], 0
.endif
    mov bp, MoveInterruptTable-ROM_BASE ; in protected mode no interrupt of real mode works
    cs
    lidt [bp+0]
.if VERSION >= 2
    lgdt [si+MOVE_GDT]
.else
    es
    lgdt [si+MOVE_GDT]
    call SetDataSegment
    mov ax, ss
    mov [FarPointerSegment], ax
    mov ax, sp
    mov [FarPointer], ax
    mov ax, ss
    mov dh, ah
    and dh, $F0
    shr dh, 4
    and ah, $0F
    shl ax, 4
    es
    mov [si+MOVE_STACK+DescriptorBaseHigh], dh
    es
    mov [si+MOVE_STACK+DescriptorBase], ax
    es
    mov word [si+MOVE_STACK+DescriptorLimit], SEGMENT_64K
    es
    mov byte [si+MOVE_STACK+DescriptorAccess], DATA_ACCESS
    es
    mov byte [si+MOVE_CODE+DescriptorBaseHigh], ROM_HIGH
    es
    mov word [si+MOVE_CODE+DescriptorBase], ROM_LOW
    es
    mov word [si+MOVE_CODE+DescriptorLimit], SEGMENT_64K
    es
    mov byte [si+MOVE_CODE+DescriptorAccess], CODE_ACCESS
    es
    mov word [si+MOVE_CODE+DescriptorReserved], 0
.endif
    mov ax, PROTECTED_MODE

    ; The jump gives CS its descriptor.
    lmsw ax
    jmpf MOVE_CODE:IsProtected-ROM_BASE
    ;; Also: VIRT (PCAT86)
    IsProtected:
    mov ax, MOVE_STACK
    mov ss, ax
    mov ax, MOVE_SOURCE
    mov ds, ax
    mov ax, MOVE_TARGET
    mov es, ax
.if VERSION >= 2
    sub si, si
    sub di, di
.else
    sub di, di
    sub si, si
.endif
    rep
    movsw
    in al, BoardControl                 ; has a parity error come up?
    and al, PARITY_ERRORS
    jz LeaveProtectedMode
.if VERSION = 1
    ; Write the word after the block again, in the target, so that its parity is good.
    es
    mov ax, [si]
    es
    mov [si], ax
.endif

    ; Write the word after the block again, in the source, so that its parity is good.
    mov ax, [di]
    mov [di], ax
    mov al, 1                           ; for the status
    out Checkpoint, al
    in al, BoardControl
.if VERSION = 1
    jmps *+2
.endif
    or al, PARITY_CHECKS_OFF
    out BoardControl, al
.if VERSION = 1
    jmps *+2
.endif
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    ;; Also: DONE1 (PCAT86)
    LeaveProtectedMode:
    jmp ResetProcessor
    ;; Also: SHUT9 (PCAT86)
    MovedBlock:
.if VERSION >= 2
    ; The startup comes here after the reset, with no stack yet.
    mov ax, BIOS_DATA
    mov ds, ax
    mov ss, [FarPointerSegment]
    mov sp, [FarPointer]
.else
    sub al, al
    out CmosAddress, al
.endif
    mov ah, A20_OFF
    call SetA20
    cmp al, 0
    jz HaveStatus
    in al, Checkpoint                   ; an error counts more
    cmp al, 0
    jnz HaveStatus
    mov al, 3
    out Checkpoint, al
    ;; Also: DONE3 (PCAT86)
    HaveStatus:
.if VERSION >= 2
    mov ax, ClockStatusD                ; AH = 0, and the clock's address isn't left at a byte that matters
    out CmosAddress, al
.else
    call SetDataSegment
    mov ax, [FarPointerSegment]
    mov ss, ax
    mov ax, [FarPointer]
    mov sp, ax
.endif
    pop ds
    pop es
.if VERSION >= 2
    in al, Checkpoint
    mov bp, sp
    mov [bp+15], al                     ; the caller's AH, which POPA fetches
    cmp ah, al                          ; carry = set after an error
    popa
    sti
.else
    popa
    xchg al, ah
    in al, Checkpoint
    cmp al, 0                           ; to no use, as IRET brings the caller's flags back
    xchg ah, al
    sti
    iret
.endif
.endproc

.if VERSION >= 2

;; The end of <MoveBlock>.
;; Also: DONE4 (PCAT86)
.proc EndMoveBlock
    retf 2
.endproc
.endif

.if VERSION = 3

;; Ends <MoveBlock> after an interrupt that only an error can have made.
;; Also: EX_INT (PCAT86)
.proc MoveInterrupt
    mov al, 2
    out Checkpoint, al
    jmp ResetProcessor
.endproc
.endif

.if VERSION = 2

;; Ends <MoveBlock> after an interrupt that only an error can have made.
;; Also: EX_INT (PCAT86)
.proc MoveInterrupt
    mov al, 2
    out Checkpoint, al
    jmp ResetProcessor
.endproc
.endif

;; What LIDT takes: the size of <MoveInterrupts>, and its address, 24 bits.
;; Also: ROM_IDT_LOC (PCAT86)
MoveInterruptTable:
    .word 32*8, MoveInterrupts-ROM_BASE
    .byte ROM_HIGH, 0

;; The interrupts' gates while <MoveBlock> is in protected mode: all 32 go to <MoveInterrupt>.
;; Also: ROM_IDT (PCAT86)
MoveInterrupts:
.repeat 32
    .word MoveInterrupt-ROM_BASE, MOVE_CODE
    .byte 0, TRAP_GATE
    .word 0
.endrepeat

.if VERSION = 1

;; Ends <MoveBlock> after an interrupt that only an error can have made.
;; Also: EX_INT (PCAT86)
.proc MoveInterrupt
    mov al, 2
    out Checkpoint, al
    jmp ResetProcessor
    ;; Also: EX_INT1 (PCAT84)
    Forever:
    jmps Forever
.endproc
.endif

;; Has the keyboard's controller let address line 20 through, or hold it at 0.
;; In: AH = <A20_ON> or <A20_OFF>
;; Out: AL = 0 when it did, interrupt = clear
;; Keeps: AH, BX, CX, DX
;; Also: GATE_A20 (PCAT86)
.proc SetA20
.if VERSION >= 2
    push cx
.endif
    cli
    call WaitUntilTaken
    jnz Done
    mov al, $D1
    out KeyboardController, al
    call WaitUntilTaken
    jnz Done
    mov al, ah
    out KeyboardData, al
    call WaitUntilTaken
    ;; Also: GATE_A20_RETURN (PCAT86)
    Done:
.if VERSION >= 2
    pop cx
.endif
    ret
.endproc

;; Waits until the keyboard's controller has taken the last byte.
;; Out: AL = 0 and zero = set when it has, <INPUT_FULL> and zero = clear after a time out; in the versions of 1985 CX
;;     changes
;; Keeps: AH
;; Also: EMPTY_8042 (PCAT86)
.proc WaitUntilTaken
.if VERSION >= 2
    sub cx, cx
    ;; Also: EMPTY_L (PCAT86)
    Wait:
.else
    push cx
    sub cx, cx
    ;; Also: EMPTY_LOOP (PCAT84)
    Wait:
.endif
    in al, KeyboardController
    and al, INPUT_FULL
.if VERSION >= 2
    loopne Wait
.else
    loopne Wait
    pop cx
.endif
    ret
.endproc

;; Function $88: reads how much memory there is over 1 MB, which the startup has found.
;; Out: AX = the number of kilobytes
;; Also: EXT_MEMORY (PCAT86)
.proc ReadMemorySizeAbove
.if VERSION >= 2
    mov ax, CmosFoundMemory*HIGH+CmosFoundMemoryHigh
    call ReadCmos
    xchg al, ah
    call ReadCmos
.else
    sti
    mov al, $31
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg al, ah
    mov al, $30
    out CmosAddress, al
    jmps *+2
    in al, CmosData
.endif
    iret
.endproc

;; Function $89: goes into protected mode, and returns there. It is for the program to handle all interrupts then, as
;; the BIOS can't.
;; In: ES:SI = a table of eight descriptors, as in <ENTER_GDT>, of which the first isn't used, and <ENTER_BIOS> is left
;;     for the BIOS, BH = the number of the first of eight interrupts for IRQ 0, BL = the same for IRQ 8
;; Out: AH = 0, or $FF when address line 20 doesn't work, CS, DS, ES and SS = selectors of the table; all of the
;;     interrupts' lines are off
;;
;; AX and BX change.
;; Also: X_VIRTUAL (PCAT86), SET_VMODE (PCAT86)
.proc EnterProtectedMode
    cli
    mov ah, A20_ON
    call SetA20
    cmp al, 0
    jz HaveA20
    mov ah, $FF
    stc
    iret
    ;; Also: BIT20_ON (PCAT86)
    HaveA20:
.if VERSION >= 2
    push es
    pop ds
.else
    es
    lgdt [si+ENTER_GDT]
    es
    lidt [si+ENTER_IDT]
.endif

    ; The first interrupt controller: edges, a second controller on line 2, and an 8086's interrupts.
    mov al, $11
    out InterruptControl, al
    jmps *+2
    mov al, bh
    out InterruptMask, al
    jmps *+2
    mov al, 4
    out InterruptMask, al
    jmps *+2
    mov al, 1
    out InterruptMask, al
    jmps *+2
    mov al, $FF
    out InterruptMask, al

    ; The second one, for line 2 of the first.
    mov al, $11
    out SecondInterruptControl, al
    jmps *+2
    mov al, bl
    out SecondInterruptMask, al
    mov al, 2
    jmps *+2
    out SecondInterruptMask, al
    jmps *+2
    mov al, 1
    out SecondInterruptMask, al
    jmps *+2
    mov al, $FF
    out SecondInterruptMask, al
.if VERSION >= 2
    ; The BIOS's descriptor.
    mov word [si+ENTER_BIOS+DescriptorLimit], SEGMENT_64K
    mov byte [si+ENTER_BIOS+DescriptorBaseHigh], ROM_HIGH
    mov word [si+ENTER_BIOS+DescriptorBase], ROM_LOW
    mov byte [si+ENTER_BIOS+DescriptorAccess], CODE_ACCESS
    mov word [si+ENTER_BIOS+DescriptorReserved], 0
    lgdt [si+ENTER_GDT]
    lidt [si+ENTER_IDT]
.else
    es

    ; The BIOS's descriptor.
    mov word [si+ENTER_BIOS+DescriptorLimit], SEGMENT_64K
    es
    mov byte [si+ENTER_BIOS+DescriptorBaseHigh], ROM_HIGH
    es
    mov word [si+ENTER_BIOS+DescriptorBase], ROM_LOW
    es
    mov byte [si+ENTER_BIOS+DescriptorAccess], CODE_ACCESS
    es
    mov word [si+ENTER_BIOS+DescriptorReserved], 0
.endif

    ; The jump gives CS its descriptor.
    mov ax, PROTECTED_MODE
    lmsw ax
    jmpf ENTER_BIOS:IsProtected-ROM_BASE
    ;; Also: VMODE (PCAT86)
    IsProtected:
    mov ax, ENTER_DS
    mov ds, ax
    mov ax, ENTER_ES
    mov es, ax
    mov ax, ENTER_SS
    mov ss, ax
    pop bx                              ; where to return to
    add sp, 4                           ; drops the segment and the flags
.if VERSION >= 2
    push 48                             ; <ENTER_CS>
.else
    push ENTER_CS
.endif
    push bx
    retf
.endproc

;; Function $90: a program begins to wait for a device. AL says which: 0 is the fixed disk, 1 a diskette, 2 the
;; keyboard, $80 a network, $FD a diskette's motor, $FE a printer. An operating system may run another program until
;; function $91 has the same AL, and return with carry = set when that took too long.
;; Out: carry = clear: nobody waited
;; Also: DEVICE_BUSY (PCAT86)
.proc DeviceBusy
    clc
    jmp SystemServices::Return
.endproc

;; Function $91: an interrupt says that the device in AL is done.
;; Also: INT_COMPLETE (PCAT86)
.proc DeviceDone
    iret
.endproc
