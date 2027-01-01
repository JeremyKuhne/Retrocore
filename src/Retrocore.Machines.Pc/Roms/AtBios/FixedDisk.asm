; retrocore: style=strict

;; The fixed disks' services, their interrupt, and what the startup does with them.
;;
;; The controller's ports are <DiskData> to <DiskCommand>. A command is made up in memory first, and then goes to all of
;; them but the first. In the version of 1984 that is at <ControllerStatus>, which the diskettes use too, and
;; later on the stack, at <CommandBlock>.

;; Sets up the fixed disks' interrupts, finds out from the settings what the disks are, and tries them, for the startup.
;; Also: DISK_SETUP (PCAT86)
.proc SetUpDisks
.if VERSION >= 2
    ; The diskettes' services move to interrupt $40, and these take their place.
    cli
    mov ax, INTERRUPT_VECTORS
    mov ds, ax
    mov ax, [DiskVector]
    mov [DisketteVector], ax
    mov ax, [DiskVector+2]
    mov [DisketteVector+2], ax
    mov word [DiskVector], DiskServices-ROM_BASE
    mov [DiskVector+2], cs
    mov word [DiskInterruptVector], DiskInterruptService-ROM_BASE
    mov [DiskInterruptVector+2], cs
    mov word [Disk0TableVector], DiskTypes-ROM_BASE
    mov [Disk0TableVector+2], cs
    mov word [Disk1TableVector], DiskTypes-ROM_BASE
    mov [Disk1TableVector+2], cs
.else
    sub ax, ax
    mov es, ax

    ; The diskettes' services move to interrupt $40, and these take their place.
    cli
    es
    mov ax, [DiskVector]
    es
    mov [DisketteVector], ax
    es
    mov ax, [DiskVector+2]
    es
    mov [DisketteVector+2], ax
    es
    mov word [DiskVector], DiskServices-ROM_BASE
    es
    mov [DiskVector+2], cs
    mov ax, DiskInterruptService-ROM_BASE
    es
    mov [DiskInterruptVector], ax
    es
    mov [DiskInterruptVector+2], cs
    es
    mov word [Disk0TableVector], DiskTypes-ROM_BASE
    es
    mov [Disk0TableVector+2], cs
    es
    mov word [Disk1TableVector], DiskTypes-ROM_BASE
    es
    mov [Disk1TableVector+2], cs
    sti
.endif

    ; Turn the fixed disk's interrupt on: IRQ 14, by way of IRQ 2.
    in al, SecondInterruptMask
    and al, $BF
.if VERSION >= 2
    jmps *+2
.endif
    out SecondInterruptMask, al
    in al, InterruptMask
    and al, $FB
.if VERSION >= 2
    jmps *+2
    out InterruptMask, al
    sti
    push ds
    pop es
    call SetDataSegment
.else
    out InterruptMask, al
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    mov byte [DiskStatus], 0
    mov byte [DiskCount], 0
    mov byte [DiskControlByte], 0
.if VERSION >= 2
    mov al, CmosDiagnostics+NMI_OFF
    call ReadCmos
    mov ah, al                          ; <CMOS_DISK_FAILED> goes until a disk fails again
    and al, CMOS_POWER_LOST+CMOS_BAD_SUM
    jz SettingsGood
    jmp Done
    SettingsGood:
    and ah, <(~CMOS_DISK_FAILED)
    mov al, CmosDiagnostics+NMI_OFF
    call WriteCmos
    mov al, CmosDisks+NMI_OFF
    call ReadCmos
.else
    mov al, $8E
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov ah, al                          ; <CMOS_DISK_FAILED> goes until a disk fails again
    and al, $C0
    jnz Done
    and ah, <(~CMOS_DISK_FAILED)
    mov al, $8E
    out CmosAddress, al
    mov al, ah
    jmps *+2
    out CmosData, al
    mov al, $92
    out CmosAddress, al
    jmps *+2
    in al, CmosData
.endif
    mov byte [DiskPortOffset], 0
    mov bl, al
.if VERSION >= 2
    and ax, $00F0                       ; the first disk's type
    jz Done
    cmp al, $F0                         ; 15 stands for a type of its own byte
    jne Have0Type
    mov al, CmosDisk0Type+NMI_OFF
    call ReadCmos
    cmp al, 0
    je Done
    cmp al, 47                          ; <DiskTypes> has 47
    ja Done
    shl ax, 4
    Have0Type:
.else
    mov ah, 0
    and al, $F0
    jz Done
.endif
    add ax, DiskTypes-ROM_BASE-16       ; 16 bytes for each type, from 1
    es
    mov [Disk0TableVector], ax
    mov byte [DiskCount], 1
    mov al, bl
    shl al, 4                           ; the second disk's type
    jz TestController
    mov ah, 0
.if VERSION >= 2
    cmp al, $F0
    jne Have1Type
    mov al, CmosDisk1Type+NMI_OFF
    call ReadCmos
    cmp al, 0
    je TestController
    cmp al, 47
    ja TestController
    shl ax, 4
    Have1Type:
    add ax, DiskTypes-ROM_BASE-16
    mov bx, ax
    cs
    cmp word [bx], 0                    ; an empty type
    je TestController
.else
    add ax, DiskTypes-ROM_BASE-16
.endif
    es
    mov [Disk1TableVector], ax
    mov byte [DiskCount], 2

    ; The controller's own test.
    TestController:
    mov dl, $80
    mov ah, $14
    int $13
    jc BadController
    mov ax, [Ticks]
    mov bx, ax
    add ax, 6*182                       ; a minute from now, in ticks
    mov cx, ax
    call TryDisk
    cmp byte [DiskCount], 1
    jbe Done
    mov dl, $81
    call TryDisk
    ;; Also: POD_DONE (PCAT86)
    Done:
.if VERSION = 1
    cli
    in al, InterruptMask
    and al, $FE                         ; the timer's interrupt on
    out InterruptMask, al
    sti
.endif
    ret
    ;; Also: CTL_ERRX (PCAT86)
    BadController:
    mov si, Error1782Text-ROM_BASE
    call MarkDiskFailed
.if VERSION >= 2
    call ShowError
.else
    call PrintMessage
    mov bp, $000F
.endif
    jmps Done
.endproc

;; Moves a fixed disk's heads to cylinder 0, and verifies a sector of the last track that programs can use. Keeps
;; trying until it is time to stop.
;; In: DL = the disk, $80 or $81, BX = the ticks at the start, CX = the ticks to stop at
;; Keeps: BX, CX
;; Also: HD_RESET_1 (PCAT86)
.proc TryDisk
    push bx
    push cx
    ;; Also: RES_1 (PCAT86)
    TryAgain:
    mov ah, 9                           ; give the controller the disk's measures
    int $13
    jc WaitMore
    mov ah, $11                         ; go to cylinder 0
    int $13
    jnc FindLastTrack
    ;; Also: RES_2 (PCAT86)
    WaitMore:
    call IsTimeLeft
    jnc TryAgain
    ;; Also: RES_FL (PCAT86)
    Failed:
    mov si, Error1781Text-ROM_BASE
    test dl, 1
    jnz Show
    mov si, Error1780Text-ROM_BASE
    call MarkDiskFailed
    jmps Show
.if VERSION >= 2
    ;; Also: RES_RS (PCAT86)
    Reset:
    mov ah, 0
    int $13
.endif
    ;; Also: RES_CK (PCAT86)
    FindLastTrack:
    mov ah, 8                           ; where its last track is
    mov bl, dl
    int $13
    jc ReadFailed
.if VERSION >= 2
    mov [ControllerStatus], cx
.endif
    mov dl, bl
    ;; Also: RES_3 (PCAT86)
    TrySector:
    mov ax, $0401                       ; verify one sector
    int $13
    jnc Done
    cmp ah, ERROR_BAD_SECTOR            ; any of these errors shows that the disk was read
    je Done
    cmp ah, ERROR_CORRECTED
    je Done
    cmp ah, ERROR_CRC
    je Done
    call IsTimeLeft
    jc ReadFailed
.if VERSION >= 2
    mov cx, [ControllerStatus]

    ; Try the sector before this one, down to the first.
    mov al, cl
    and al, $3F
    dec al
    jz Reset
    and cl, $C0
    or cl, al
    mov [ControllerStatus], cx
.else
    ; Try the sector before this one, down to the first.
    mov al, [ControllerStatus+2]
    dec al
    jz FindLastTrack
    mov ch, [ControllerStatus+3]
    mov cl, [ControllerStatus+4]
    shl cl, 6
    or cl, al
.endif
    jmps TrySector
    ;; Also: RES_ER (PCAT86)
    ReadFailed:
    mov si, Error1791Text-ROM_BASE
    test dl, 1
    jnz Show
    mov si, Error1790Text-ROM_BASE
    ;; Also: RES_E1 (PCAT86)
    Show:
.if VERSION >= 2
    call ShowError
.else
    call PrintMessage
    mov bp, $000F
.endif
    ;; Also: RES_OK (PCAT86)
    Done:
    pop cx
    pop bx
    ret
.endproc

;; Marks in the settings that the first fixed disk or the controller doesn't work, so that the system isn't started from
;; it.
;; Keeps: SI
;; Also: SET_FAIL (PCAT86)
.proc MarkDiskFailed
.if VERSION >= 2
    mov ax, BOTH*(CmosDiagnostics+NMI_OFF)
    call ReadCmos
    or al, CMOS_DISK_FAILED
    xchg ah, al
    call WriteCmos
.else
    mov al, $8E
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or al, CMOS_DISK_FAILED
    mov ah, al
    mov al, $8E
    out CmosAddress, al
    mov al, ah
    jmps *+2
    out CmosData, al
.endif
    ret
.endproc

;; Sees whether it is time to stop. The ticks may pass midnight, and begin at 0 again. The caller has pushed the ticks
;; at the start and then the ticks to stop at.
;; Out: carry = set when it is time, BX = the ticks at the start, CX = the ticks to stop at
;; Also: POD_TCHK (PCAT86)
.proc IsTimeLeft
    pop ax                              ; the return address
    pop cx
    pop bx
    push bx
    push cx
    push ax
    mov ax, [Ticks]
    cmp bx, cx
    jb SameDay
    cmp bx, ax                          ; it stops after midnight, and that is to come
    jb TimeLeft
    jmps BeforeEnd
    ;; Also: TCHK1 (PCAT86)
    SameDay:
    cmp ax, bx
    jb TimeOver
    ;; Also: TCHK2 (PCAT86)
    BeforeEnd:
    cmp ax, cx
    jb TimeLeft
    ;; Also: TCHKNG (PCAT86)
    TimeOver:
    stc
    ret
    ;; Also: TCHKG (PCAT86)
    TimeLeft:
    clc
    ret
.endproc

;; Interrupt $13 when there is a fixed disk: the disks' services. A diskette drive's number goes on to interrupt $40,
;; <DisketteServices>.
;; In: AH = 0 to reset the controller and the diskettes, 1 to read the last status, 2 to read sectors, 3 to write, 4 to
;;     verify, 5 to format a track, 8 to read a disk's measures, 9 to give them to the controller, 10 to read with the
;;     check bytes, 11 to write with them, 12 to seek, 13 to reset the disks, 16 to see whether a disk is ready, 17 to
;;     move the heads to cylinder 0, 20 to test the controller, 21 to read a disk's kind, AL = the number of sectors, CH
;;     = the cylinder's low byte, CL = the first sector, with the cylinder's bits 8 and 9 in bits 6 and 7, DH = the
;;     head, DL = the disk, $80 or $81, ES:BX = the memory
;; Out: AH = <DiskStatus>, or the disk's kind from <ReadDiskKind>, carry = set after an error
;; Keeps: SI, DS
;;
;; BX, CX, DX, DI and ES stay too, unless <ReadDiskMeasures>, <ReadDiskKind> or a diskette's <DisketteServices> gives
;; something back in them.
;; Also: DISK_IO (PCAT86)
.proc DiskServices
    cmp dl, $80
.if VERSION >= 2
    jae IsDisk
.else
    jae IsDisk
.endif
    int $40
    ;; Also: RET_2 (PCAT86)
    Return:
    retf 2                              ; drops the flags that the interrupt saved
.if VERSION >= 2
    ;; Also: A1 (PCAT86)
    IsDisk:
.else
    ;; Also: HARD_DISK (PCAT84)
    IsDisk:
.endif
    sti
    or ah, ah                           ; a reset is for the diskettes too
    jnz TryMeasures
    int $40
    sub ah, ah
    cmp dl, $81
    ja Return
    ;; Also: A2 (PCAT86)
    TryMeasures:
    cmp ah, 8
    jnz TryKind
    jmp ReadDiskMeasures
    ;; Also: A3 (PCAT86)
    TryKind:
    cmp ah, $15
    jnz Other
    jmp ReadDiskKind
    ;; Also: A4 (PCAT86)
    Other:
.if VERSION >= 2
    enter 8, 0                          ; room for the command
.endif
    push bx
    push cx
    push dx
    push ds
    push es
    push si
    push di
    or ah, ah
    jnz HaveDisk
    mov dl, $80                         ; a reset is for all disks, and may come with a wrong number
    ;; Also: A5 (PCAT86)
    HaveDisk:
    call DoDiskFunction
.if VERSION >= 2
    call SetDataSegment
.else
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
.endif
    mov ah, [DiskStatus]
    cmp ah, 1
    cmc                                 ; carry = set when AH isn't 0
    pop di
    pop si
    pop es
    pop ds
    pop dx
    pop cx
    pop bx
.if VERSION >= 2
    leave
.endif
    retf 2
.endproc

;; What <DiskServices> calls, by AH.
DiskFunctions:
    .word ResetDisks-ROM_BASE
    .word ReadDiskStatus-ROM_BASE
    .word ReadDiskSectors-ROM_BASE
    .word WriteDiskSectors-ROM_BASE
    .word VerifyDiskSectors-ROM_BASE
    .word FormatDiskTrack-ROM_BASE
    .word DoDiskFunction::Refuse-ROM_BASE
    .word DoDiskFunction::Refuse-ROM_BASE
    .word DoDiskFunction::Refuse-ROM_BASE
    .word SetDiskMeasures-ROM_BASE
    .word ReadWithCheck-ROM_BASE
    .word WriteWithCheck-ROM_BASE
    .word SeekCylinder-ROM_BASE
    .word ResetDisks-ROM_BASE
    .word DoDiskFunction::Refuse-ROM_BASE
    .word DoDiskFunction::Refuse-ROM_BASE
    .word IsDiskReady-ROM_BASE
    .word GoToCylinder0-ROM_BASE
    .word DoDiskFunction::Refuse-ROM_BASE
    .word DoDiskFunction::Refuse-ROM_BASE
    .word TestController-ROM_BASE

;; Makes a command up from the registers, and does a function of <DiskServices>.
;; Also: DISK_IO_CONT (PCAT86)
.proc DoDiskFunction
.if VERSION >= 2
    call SetDataSegment
.else
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
.endif
    cmp ah, 1
    jnz NotStatus
    jmp ReadDiskStatus
    NotStatus:
    mov byte [DiskStatus], 0
    push bx
    mov bl, [DiskCount]
    push ax
    and dl, $7F
    cmp bl, dl
    jbe PopAndRefuse
    push es
    call FindDiskTable
    es
    mov ax, [bx+5]                      ; where the writing changes for the inner cylinders
    shr ax, 2                           ; the controller wants it over 4
.if VERSION >= 2
    mov [bp+CommandBlock], al
.else
    mov [ControllerStatus], al
.endif
    es
    mov al, [bx+8]                      ; the control byte
    push dx
    mov dx, DiskControl
    out dx, al
    pop dx
    pop es
    mov ah, [DiskControlByte]
    and ah, $C0                         ; the bits that turn the retries off stay
    or ah, al
    mov [DiskControlByte], ah
    pop ax
.if VERSION >= 2
    mov [bp+CommandBlock+1], al
.else
    mov [ControllerStatus+1], al
.endif
    push ax
    mov al, cl
    and al, $3F
.if VERSION >= 2
    mov [bp+CommandBlock+2], al
    mov [bp+CommandBlock+3], ch
.else
    mov [ControllerStatus+2], al
    mov [ControllerStatus+3], ch
.endif
    mov al, cl
    shr al, 6
.if VERSION >= 2
    mov [bp+CommandBlock+4], al
.else
    mov [ControllerStatus+4], al
.endif
    mov al, dl
    shl al, 4
    and dh, $0F
    or al, dh
    or al, $A0
.if VERSION >= 2
    mov [bp+CommandBlock+5], al
.else
    mov [ControllerStatus+5], al
.endif
    pop ax
    push ax
    mov al, ah
    xor ah, ah
    shl ax, 1
    mov si, ax
    cmp ax, $002A                       ; twice the number of functions
    jnb PopAndRefuse
    pop ax
    pop bx

    ; The memory's address becomes one with an offset below 16, so that 64K are in reach.
    push cx
    push ax
    mov cx, bx
    shr cx, 4
    mov ax, es
    add ax, cx
    mov es, ax
    and bx, $000F
    pop ax
    pop cx
    cs
    jmp word [si+DiskFunctions-ROM_BASE]
    ;; Also: BAD_COMMAND_POP (PCAT86)
    PopAndRefuse:
    pop ax
    pop bx
    ;; Also: BAD_COMMAND (PCAT86)
    Refuse:
    mov byte [DiskStatus], ERROR_COMMAND
    mov al, 0
    ret
.endproc

;; Functions 0 and 13: resets the controller, gives it each disk's measures, and moves the heads to cylinder 0.
.proc ResetDisks
    cli
    in al, SecondInterruptMask          ; its interrupt on
.if VERSION >= 2
    jmps *+2
.endif
    and al, $BF
    out SecondInterruptMask, al
    sti
    mov al, 4                           ; the reset on
    mov dx, DiskControl
    out dx, al
    mov cx, 10                          ; 4.8 microseconds at least
    ;; Also: DRD (PCAT86)
    Wait:
    dec cx
    jnz Wait
    mov al, [DiskControlByte]
    and al, $0F                         ; and off
    out dx, al
    call WaitWhileBusy
    jnz Failed
    mov dx, DiskErrors
    in al, dx
    cmp al, 1                           ; its own test ends with 1
    jnz Failed
.if VERSION >= 2
    and byte [bp+CommandBlock+5], $EF   ; the first disk
.else
    and byte [ControllerStatus+5], $EF
.endif
    sub dl, dl
    call SetDiskMeasures
    call GoToCylinder0
    cmp byte [DiskCount], 1
    jbe Done
.if VERSION >= 2
    or byte [bp+CommandBlock+5], $10    ; the second one
.else
    or byte [ControllerStatus+5], $10
.endif
    mov dl, 1
    call SetDiskMeasures
    call GoToCylinder0
    ;; Also: DRE (PCAT86)
    Done:
    mov byte [DiskStatus], 0
    ret
    ;; Also: DRERR (PCAT86)
    Failed:
    mov byte [DiskStatus], ERROR_RESET
    ret
.endproc

;; Function 1.
;; Out: AL = the status of the last operation, DiskStatus = 0
;; Also: RETURN_STATUS (PCAT86)
.proc ReadDiskStatus
    mov al, [DiskStatus]
    mov byte [DiskStatus], 0
    ret
.endproc

;; Function 2.
.proc ReadDiskSectors
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_READ
.else
    mov byte [ControllerStatus+6], DISK_READ
.endif
    jmp ReadToMemory
.endproc

;; Function 3.
.proc WriteDiskSectors
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_WRITE
.else
    mov byte [ControllerStatus+6], DISK_WRITE
.endif
    jmp WriteFromMemory
.endproc

;; Function 4: has the controller read sectors and check them.
.proc VerifyDiskSectors
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_VERIFY
.else
    mov byte [ControllerStatus+6], DISK_VERIFY
.endif
    call SendDiskCommand
    jnz Done
    call WaitForDisk
    jnz Done
    call CheckDisk
    ;; Also: VERF_EXIT (PCAT86)
    Done:
    ret
.endproc

;; Function 5. The memory has two bytes for each sector of the track: $80 for a bad one or else 0, and its number.
;; Also: FMT_TRK (PCAT86)
.proc FormatDiskTrack
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_FORMAT
.else
    mov byte [ControllerStatus+6], DISK_FORMAT
.endif
    push es
    push bx
    call FindDiskTable
    es
    mov al, [bx+14]
.if VERSION >= 2
    mov [bp+CommandBlock+1], al
.else
    mov [ControllerStatus+1], al
.endif
    pop bx
    pop es
    jmp WriteFromMemory::StartWrite
.endproc

;; Function 21.
;; Out: AH = 3 for a fixed disk, with CX and DX = the number of its sectors, CX the high word, AX, CX and DX = 0 when
;;     there is no such disk, carry = clear
;; Also: READ_DASD_TYPE (PCAT86), READ_D_T (PCAT86)
.proc ReadDiskKind
    push ds
    push es
    push bx
.if VERSION >= 2
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    mov byte [DiskStatus], 0
    mov bl, [DiskCount]
    and dl, $7F
    cmp bl, dl
    jbe NoDisk
    call FindDiskTable
    es
    mov al, [bx+2]                      ; heads
    es
    mov cl, [bx+14]                     ; sectors of a track
    imul cl
    es
    mov cx, [bx]                        ; cylinders
    dec cx                              ; without the last one, which is for tests
    imul cx
    mov cx, dx
    mov dx, ax
    sub ax, ax
    mov ah, 3
    ;; Also: RDT2 (PCAT86)
    Done:
    pop bx
    pop es
    pop ds
    clc
    retf 2
    ;; Also: RDT_NOT_PRESENT (PCAT86)
    NoDisk:
    sub ax, ax
    mov cx, ax
    mov dx, ax
    jmps Done
.endproc

;; Function 8.
;; Out: CH and CL = the last cylinder and the sectors of a track, as in <DiskServices>, DH = the last head, DL = the
;;     number of disks, AX = 0, after an error, carry = set, AH = <ERROR_PARAMETERS>, and CX and DX = 0
;; Also: GET_PARM_N (PCAT86)
.proc ReadDiskMeasures
    push ds
    push es
    push bx
.if VERSION >= 2
    mov ax, INTERRUPT_VECTORS
.else
    sub ax, ax
.endif
    mov ds, ax
    test dl, 1
    jz Disk0
    les bx, [Disk1TableVector]
    jmps HaveTable
    Disk0:
    les bx, [Disk0TableVector]
    ;; Also: G1 (PCAT86)
    HaveTable:
.if VERSION >= 2
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    sub dl, $80
    cmp dl, 2
    jae NoDisk
    mov byte [DiskStatus], 0
    es
    mov ax, [bx]
    sub ax, 2                           ; from 0, and without the last one, which is for tests
    mov ch, al
    and ax, $0300
    shr ax, 1                           ; bits 8 and 9 to 6 and 7
    shr ax, 1
    es
    or al, [bx+14]
    mov cl, al
    es
    mov dh, [bx+2]
    dec dh
    mov dl, [DiskCount]
    sub ax, ax
    ;; Also: G5 (PCAT86)
    Done:
    pop bx
    pop es
    pop ds
    retf 2
    ;; Also: G4 (PCAT86)
    NoDisk:
    mov byte [DiskStatus], ERROR_PARAMETERS
    mov ah, ERROR_PARAMETERS
    sub al, al
    sub dx, dx
    sub cx, cx
    stc
    jmps Done
.endproc

;; Function 9: gives the controller a disk's measures, the heads and the sectors of a track.
;; Also: INIT_DRV (PCAT86)
.proc SetDiskMeasures
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_SET_MEASURES
.else
    mov byte [ControllerStatus+6], DISK_SET_MEASURES
.endif
    call FindDiskTable
    es
    mov al, [bx+2]
    dec al
.if VERSION >= 2
    mov ah, [bp+CommandBlock+5]
.else
    mov ah, [ControllerStatus+5]
.endif
    and ah, $F0
    or ah, al
.if VERSION >= 2
    mov [bp+CommandBlock+5], ah
.else
    mov [ControllerStatus+5], ah
.endif
    es
    mov al, [bx+14]
.if VERSION >= 2
    mov [bp+CommandBlock+1], al
    sub ax, ax                          ; cylinder 0
    mov [bp+CommandBlock+3], al
.else
    mov [ControllerStatus+1], al
    sub ax, ax                          ; cylinder 0
    mov [ControllerStatus+3], al
.endif
    call SendDiskCommand
    jnz Done
    call WaitWhileBusy
    jnz Done
    call CheckDisk
    ;; Also: INIT_EXIT (PCAT86)
    Done:
    ret
.endproc

;; Function 10: reads sectors, each with the 4 bytes of its check.
;; Also: RD_LONG (PCAT86)
.proc ReadWithCheck
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_READ|DISK_WITH_CHECK
.else
    mov byte [ControllerStatus+6], DISK_READ|DISK_WITH_CHECK
.endif
    jmp ReadToMemory
.endproc

;; Function 11: writes sectors, each with 4 bytes for its check.
;; Also: WR_LONG (PCAT86)
.proc WriteWithCheck
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_WRITE|DISK_WITH_CHECK
.else
    mov byte [ControllerStatus+6], DISK_WRITE|DISK_WITH_CHECK
.endif
    jmp WriteFromMemory
.endproc

;; Function 12.
.proc SeekCylinder
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_SEEK
.else
    mov byte [ControllerStatus+6], DISK_SEEK
.endif
    call SendDiskCommand
    jnz Done
    call WaitForDisk
    jnz Done
    call CheckDisk
    cmp byte [DiskStatus], ERROR_SEEK
    jne Done
    mov byte [DiskStatus], 0
    ;; Also: DS_EXIT (PCAT86)
    Done:
    ret
.endproc

;; Function 16.
;; Out: zero = set when it is ready
;; Also: TST_RDY (PCAT86)
.proc IsDiskReady
    call WaitWhileBusy
    jnz Done
.if VERSION >= 2
    mov al, [bp+CommandBlock+5]
.else
    mov al, [ControllerStatus+5]
.endif
    mov dx, DiskHead
    out dx, al
    call CheckDiskState
    jnz Done
    mov byte [DiskStatus], 0
    ;; Also: TR_EX (PCAT86)
    Done:
    ret
.endproc

;; Function 17.
;; Out: zero = clear after an error
;; Also: HDISK_RECAL (PCAT86)
.proc GoToCylinder0
.if VERSION >= 2
    mov byte [bp+CommandBlock+6], DISK_HOME
.else
    mov byte [ControllerStatus+6], DISK_HOME
.endif
    call SendDiskCommand
    jnz Done
    call WaitForDisk
.if VERSION >= 2
    jz Arrived
    call WaitForDisk                    ; a slow disk may take longer than one wait
    jnz Done
    ;; Also: RECAL_X (PCAT86)
    Arrived:
.else
    jnz Done
.endif
    call CheckDisk
    cmp byte [DiskStatus], ERROR_SEEK
    jne Done
    mov byte [DiskStatus], 0
    ;; Also: RECAL_EXIT (PCAT86)
    Done:
    cmp byte [DiskStatus], 0
    ret
.endproc

;; Function 20: has the controller test itself.
;; Also: CTLR_DIAGNOSTIC (PCAT86)
.proc TestController
.if VERSION >= 2
    ; Turn its interrupt on.
    cli
.endif
    in al, SecondInterruptMask
    and al, $BF
.if VERSION >= 2
    jmps *+2
.endif
    out SecondInterruptMask, al
    in al, InterruptMask
    and al, $FB
.if VERSION >= 2
    jmps *+2
    out InterruptMask, al
    sti
.else
    out InterruptMask, al
.endif
    call WaitWhileBusy
    jnz Bad
    mov dx, DiskCommand
    mov al, DISK_TEST
    out dx, al
    call WaitWhileBusy
    mov ah, ERROR_TIME_OUT
    jnz Done
    mov dx, DiskErrors
    in al, dx
    mov [DiskError], al
    mov ah, 0
    cmp al, 1                           ; 1 when all is well
    je Done
    ;; Also: CD_ERR (PCAT86)
    Bad:
    mov ah, ERROR_CONTROLLER
    ;; Also: CD_EXIT (PCAT86)
    Done:
    mov [DiskStatus], ah
    ret
.endproc

;; Does a command that reads.
;; In: ES:BX = the memory
;; Out: zero = clear after an error, but for a time out of <WaitForData>, after which only <DiskStatus> tells
;; Also: COMMANDI (PCAT86)
.proc ReadToMemory
    call CheckMemorySize
    jc Done
    mov di, bx
    call SendDiskCommand
    jnz Done
    ;; Also: CMD_I1 (PCAT86)
    NextSector:
    call WaitForDisk
    jnz Done
    mov cx, 256
    mov dx, DiskData
.if VERSION >= 2
    cli                                 ; no interrupts while the sector comes
.endif
    cld
    rep
    insw
.if VERSION >= 2
    sti
    test byte [bp+CommandBlock+6], DISK_WITH_CHECK
.else
    test byte [ControllerStatus+6], DISK_WITH_CHECK
.endif
    jz SectorDone
    call WaitForData
    jc Done
    mov dx, DiskData
    mov cx, 4
    ;; Also: CMD_I2 (PCAT86)
    NextCheckByte:
    in al, dx
    es
    mov [di], al
    inc di
    loop NextCheckByte
    ;; Also: CMD_I3 (PCAT86)
    SectorDone:
    call CheckDisk
    jnz Done
.if VERSION >= 2
    dec byte [bp+CommandBlock+1]
.else
    test byte [DiskState], DISK_BUSY
.endif
    jnz NextSector
    ;; Also: CMD_ABORT (PCAT86)
    Done:
    ret
.endproc

;; Does a command that writes.
;; In: ES:BX = the memory
;; Out: zero = clear after an error, but for a time out of <WaitForData>, after which only <DiskStatus> tells
;; Also: COMMANDO (PCAT86)
.proc WriteFromMemory
    call CheckMemorySize
    jc ReadToMemory::Done
    ;; Also: CMD_OF (PCAT86)
    StartWrite:
    mov si, bx
    call SendDiskCommand
    jnz ReadToMemory::Done
    call WaitForData
    jc ReadToMemory::Done
    ;; Also: CMD_O1 (PCAT86)
    NextSector:
    push ds
    push es
    pop ds
    mov cx, 256
    mov dx, DiskData
.if VERSION >= 2
    cli                                 ; no interrupts while the sector goes
.endif
    cld
    rep
    outsw
.if VERSION >= 2
    sti
    pop ds
    test byte [bp+CommandBlock+6], DISK_WITH_CHECK
.else
    pop ds
    test byte [ControllerStatus+6], DISK_WITH_CHECK
.endif
    jz SectorDone
    call WaitForData
    jc ReadToMemory::Done
    mov dx, DiskData
    mov cx, 4
    ;; Also: CMD_O2 (PCAT86)
    NextCheckByte:
    es
    mov al, [si]
    out dx, al
    inc si
    loop NextCheckByte
    ;; Also: CMD_O3 (PCAT86)
    SectorDone:
    call WaitForDisk
    jnz ReadToMemory::Done
    call CheckDisk
    jnz ReadToMemory::Done
    test byte [DiskState], DISK_DATA_WANTED
    jnz NextSector
.if VERSION = 3
    mov dx, DiskSectorCount
    in al, dx
    test al, $FF                        ; all sectors must be done
    jz Done
    mov byte [DiskStatus], ERROR_UNKNOWN
    ;; Also: CMD_O4 (PCAT86)
    Done:
.endif
    ret
.endproc

;; Waits for the disk to be ready, and sends the command to the controller.
;; Out: zero = clear after an error
;; Keeps: BX, DI
;; Also: COMMAND (PCAT86)
.proc SendDiskCommand
    push bx
    mov cx, $0600
    ;; Also: COMMAND1 (PCAT86)
    WaitForReady:
    push cx
    call IsDiskReady
    pop cx
    jz Ready
    cmp byte [DiskStatus], ERROR_TIME_OUT
    jz TimeOut
    loop WaitForReady
    jmps Failed
    ;; Also: COMMAND2 (PCAT86)
    Ready:
    pop bx
    push di
    mov byte [DiskInterrupt], 0
.if VERSION >= 2
    cli
.endif
    in al, SecondInterruptMask
    and al, $BF
.if VERSION >= 2
    jmps *+2
.endif
    out SecondInterruptMask, al
    in al, InterruptMask
    and al, $FB
.if VERSION >= 2
    jmps *+2
    out InterruptMask, al
    sti
    xor di, di
.else
    out InterruptMask, al
    mov di, ControllerStatus
.endif
    mov dx, DiskErrors
    test byte [DiskControlByte], $C0    ; are the retries to be off?
    jz NextPort
.if VERSION >= 2
    mov al, [bp+CommandBlock+6]
.else
    mov al, [ControllerStatus+6]
.endif
    and al, $F0
    cmp al, $20                         ; only reads, writes and verifies know about retries
    jb NextPort
    cmp al, $40
    ja NextPort
.if VERSION >= 2
    or byte [bp+CommandBlock+6], DISK_NO_RETRIES
.else
    or byte [ControllerStatus+6], DISK_NO_RETRIES
.endif
    ;; Also: COMMAND3 (PCAT86)
    NextPort:
.if VERSION >= 2
    mov al, [bp+di+CommandBlock]
.else
    mov al, [di]
.endif
    out dx, al
    inc di
    inc dx
    cmp dx, DiskData+8
    jnz NextPort
    pop di
    ret
    ;; Also: CMD_TIMEOUT (PCAT86)
    TimeOut:
    mov byte [DiskStatus], ERROR_CONTROLLER
    ;; Also: COMMAND4 (PCAT86)
    Failed:
    pop bx
    cmp byte [DiskStatus], 0
    ret
.endproc

;; Waits for the fixed disk's interrupt.
;; Out: zero = clear after a time out
.proc WaitForDisk
    sti
    sub cx, cx
    clc
    mov ax, $9000
    int $15                             ; another task may run until it comes
.if VERSION >= 2
    jc TimeOut
    mov bl, $25*WAIT_SCALE
.else
    jc TimeOut
    test byte [DiskInterrupt], $80
    jnz Arrived
    mov bl, $20
.endif
    Wait:
    test byte [DiskInterrupt], $80
    loope Wait
.if VERSION >= 2
    jnz Arrived
.else
    jnz Arrived
.endif
    dec bl
    jnz Wait
.if VERSION >= 2
    TimeOut:
    mov byte [DiskStatus], ERROR_TIME_OUT
    jmps Done
    Arrived:
.else
    jmps TimeOut
    Arrived:
.endif
    mov byte [DiskStatus], 0
    mov byte [DiskInterrupt], 0
.if VERSION >= 2
    Done:
.else
    ;; Also: WTX (PCAT84)
    Done:
.endif
    cmp byte [DiskStatus], 0
    ret
.if VERSION = 1
    TimeOut:
    mov byte [DiskStatus], ERROR_TIME_OUT
    jmps Done
.endif
.endproc

;; Waits until the controller isn't busy.
;; Out: zero = clear after a time out
;; Keeps: BX
;; Also: NOT_BUSY (PCAT86)
.proc WaitWhileBusy
    sti
    push bx
.if VERSION = 2
    mov bl, $25
.endif
.if VERSION = 1
    mov bl, $20
.endif
    sub cx, cx
    mov dx, DiskCommand
.if VERSION = 3
    mov bl, $25
.endif
    Wait:
    in al, dx
    test al, DISK_BUSY
    loopne Wait
    jz IsFree
    dec bl
    jnz Wait
.if VERSION >= 2
    mov byte [DiskStatus], ERROR_TIME_OUT
    jmps Done
.else
    jmps TimeOut
.endif
    IsFree:
    mov byte [DiskStatus], 0
.if VERSION >= 2
    Done:
.else
    ;; Also: NBX (PCAT84)
    Done:
.endif
    pop bx
    cmp byte [DiskStatus], 0
    ret
.if VERSION = 1
    TimeOut:
    mov byte [DiskStatus], ERROR_TIME_OUT
    jmps Done
.endif
.endproc

;; Waits until the controller wants or has data.
;; Out: carry = set after a time out
;; Also: WAIT_DRQ (PCAT86)
.proc WaitForData
    mov cx, $0100*WAIT_SCALE
    mov dx, DiskCommand
    ;; Also: WQ_1 (PCAT86)
    Wait:
    in al, dx
    test al, DISK_DATA_WANTED
    jnz Ready
    loop Wait
    mov byte [DiskStatus], ERROR_TIME_OUT
    stc
    ret
    ;; Also: WQ_OK (PCAT86)
    Ready:
    clc
    ret
.endproc

;; Turns the controller's status and error into <DiskStatus>.
;; Out: zero = clear after an error
;; Also: CHECK_STATUS (PCAT86)
.proc CheckDisk
    call CheckDiskState
    jnz Done
    test al, DISK_FAILED
    jz Done
    call CheckDiskError
    ;; Also: CHECK_S1 (PCAT86)
    Done:
    cmp byte [DiskStatus], 0
    ret
.endproc

;; Turns the controller's status into <DiskStatus>.
;; Out: AL = the status, AH = <DiskStatus>, zero = set when that is 0 or <ERROR_CORRECTED>
;; Also: CHECK_ST (PCAT86)
.proc CheckDiskState
    mov dx, DiskCommand
    in al, dx
    mov [DiskState], al
    mov ah, 0
    test al, DISK_BUSY
    jnz HaveStatus
    mov ah, ERROR_WRITE_FAULT
    test al, DISK_WRITE_FAULT
    jnz HaveStatus
    mov ah, ERROR_NOT_READY
    test al, DISK_READY
    jz HaveStatus
    mov ah, ERROR_SEEK
    test al, DISK_SEEK_DONE
    jz HaveStatus
    mov ah, ERROR_CORRECTED
    test al, DISK_CORRECTED
    jnz HaveStatus
    mov ah, 0
    ;; Also: CKST_EXIT (PCAT86)
    HaveStatus:
    mov [DiskStatus], ah
    cmp ah, ERROR_CORRECTED
    jz Done
    cmp ah, 0
    ;; Also: CKST_EX1 (PCAT86)
    Done:
    ret
.endproc

;; Turns the controller's error into <DiskStatus>.
;; Out: AH = <DiskStatus>, zero = clear after an error
;; Keeps: BX
;; Also: CHECK_ER (PCAT86)
.proc CheckDiskError
    mov dx, DiskErrors
    in al, dx
    mov [DiskError], al
    push bx
    mov cx, 8
    NextBit:
    shl al, 1
    jc HaveBit
    loop NextBit
    HaveBit:
    mov bx, DiskErrorStatus-ROM_BASE
    add bx, cx
    cs
    mov ah, [bx]
    mov [DiskStatus], ah
    pop bx
    cmp ah, 0
    ret
.endproc

;; The status for each bit of <DiskErrors>, from bit 0, after the one for no bit at all.
;; Also: ERR_TBL (PCAT86)
DiskErrorStatus:
    .byte ERROR_NONE_GIVEN
    .byte ERROR_NO_MARK, ERROR_SEEK, ERROR_COMMAND, ERROR_UNKNOWN
    .byte ERROR_NO_SECTOR, ERROR_UNKNOWN, ERROR_CRC, ERROR_BAD_SECTOR

;; Sees whether the sectors fit in the 64K from ES, which the address counter needs, as with a DMA channel.
;; In: BX = the offset, less than 16
;; Out: carry = set and <DiskStatus> = <ERROR_64K> when they don't
;; Keeps: AX
;; Also: CHECK_DMA (PCAT86)
.proc CheckMemorySize
    push ax
    mov ax, $8000                       ; 128 sectors of 512 bytes, from an offset of 0
.if VERSION >= 2
    test byte [bp+CommandBlock+6], DISK_WITH_CHECK
.else
    test byte [ControllerStatus+6], DISK_WITH_CHECK
.endif
    jz HaveLimit
    mov ax, $7F04                       ; 127 sectors of 516 bytes, from an offset of up to 4
    ;; Also: CKD1 (PCAT86)
    HaveLimit:
.if VERSION >= 2
    cmp ah, [bp+CommandBlock+1]
.else
    cmp ah, [ControllerStatus+1]
.endif
    ja Fits
    jb TooMany
    cmp al, bl
    jb TooMany
    ;; Also: CKDOK (PCAT86)
    Fits:
    clc
    pop ax
    ret
    ;; Also: CKDERR (PCAT86)
    TooMany:
    stc
    mov byte [DiskStatus], ERROR_64K
    pop ax
    ret
.endproc

;; Finds a fixed disk's measures.
;; In: DL = the disk
;; Out: ES:BX = its entry in <DiskTypes>, or in a table of the disk's own
;; Also: GET_VEC (PCAT86)
.proc FindDiskTable
    sub ax, ax
    mov es, ax
    test dl, 1
    jz Disk0
    es
    les bx, [Disk1TableVector]
    jmps Done
    ;; Also: GV_0 (PCAT86)
    Disk0:
    es
    les bx, [Disk0TableVector]
    ;; Also: GV_EXIT (PCAT86)
    Done:
    ret
.endproc

;; Interrupt $76: the fixed disk's controller has ended a command, or is ready for data.
;; Keeps: AX, DS
;; Also: HD_INT (PCAT86)
.proc DiskInterruptService
    push ax
    push ds
.if VERSION >= 2
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    mov byte [DiskInterrupt], $FF
    mov al, END_OF_INTERRUPT
    out SecondInterruptControl, al
    jmps *+2
    out InterruptControl, al
    pop ds
    sti
    mov ax, $9100
    int $15                             ; the task that waits for it may go on
    pop ax
    iret
.endproc

;; The date of these services.
DiskServicesDate:
.if VERSION = 3
    .byte "11/15/85"
.endif
.if VERSION = 2
    .byte "06/10/85"
.endif
.if VERSION = 1
    .byte "1/11/84"
.endif
