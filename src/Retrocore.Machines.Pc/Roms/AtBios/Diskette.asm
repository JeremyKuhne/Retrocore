; retrocore: style=strict

;; The diskette drives' services and their interrupt, in the BIOSes of 1985.

.if VERSION = 3

;; Which media each type of drive takes: the type, as the settings have it, with bit 7 when it isn't the usual medium
;; of the drive, and where the medium's parameters are.
;; Also: DR_TYPE (PCAT86)
DriveMedia:
    .byte 1
    .word Medium360K-ROM_BASE
    .byte 130
    .word Medium360KIn1200K-ROM_BASE
    .byte 2
    .word Medium1200K-ROM_BASE
    .byte 3
    .word Medium720K-ROM_BASE
    .byte 132
    .word Medium720KIn1440K-ROM_BASE
    .byte 4
    .word Medium1440K-ROM_BASE

;; The parameters of the 360K diskette in its own drive: the bytes that <DisketteTableVector> points at, the number of
;; the last track, and the data rate.
;; Also: MD_TBL1 (PCAT86)
Medium360K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 39
    .byte RATE_250K

;; The parameters of the 360K diskette in a 1.2 MB drive.
;; Also: MD_TBL2 (PCAT86)
Medium360KIn1200K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 39
    .byte RATE_300K

;; The parameters of the 1.2 MB diskette.
;; Also: MD_TBL3 (PCAT86)
Medium1200K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 15, $1B
    .byte $FF, $54
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_500K

;; The parameters of the 720K diskette.
;; Also: MD_TBL4 (PCAT86)
Medium720K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_250K

;; The parameters of the 720K diskette in a 1.44 MB drive.
;; Also: MD_TBL5 (PCAT86)
Medium720KIn1440K:
    .byte %11011111, 2
    .byte 37, 2
    .byte 9, $2A
    .byte $FF, $50
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_250K

;; The parameters of the 1.44 MB diskette.
;; Also: MD_TBL6 (PCAT86)
Medium1440K:
    .byte %10101111, 2
    .byte 37, 2
    .byte 18, $1B
    .byte $FF, $6C
    .byte $F6, 15
    .byte 8, 79
    .byte RATE_500K
.endif

;; Interrupt $40, and $13 when there is no fixed disk: the diskettes' services.
;; In: AH = 0 to reset the adapter, 1 to read the last status, 2 to read sectors, 3 to write, 4 to verify, 5 to format a
;;     track, 8 to read a drive's parameters, $15 to read its kind, $16 to see whether the diskette was changed, $17 to
;;     set the kind of diskette to format; in the version of November 15, 1985 also $18 to set the medium to format, AL
;;     = the number of sectors, CH = the track, CL = the first sector, DH = the head, DL = the drive, 0 or 1, ES:BX =
;;     the memory
;; Out: AH = <DisketteStatus>, or the drive's kind for function $15, carry = set after an error, AL = the sectors that
;;     were moved
;; Keeps: SI, BP, DS
;;
;; BX, CX, DX, DI and ES stay too, unless <ReadDriveParameters> or <SetFormatMedium> gives something back in them.
;;
;; Inside, BP points at the caller's CX, BX, DX, DI and BP, in this order, DI is the drive, and SI has the number of
;; sectors in its low byte and the head in its high one.
;; Also: DISKETTE_IO_1 (PCAT86)
.proc DisketteServices
    sti
    push bp
    push di
    push dx
    push bx
    push cx
    mov bp, sp
    push ds
    push si
    call SetDataSegment
.if VERSION = 3
    cmp ah, $19
.else
    cmp ah, $18
.endif
    jb HaveFunction
    mov ah, $14                         ; no function has this number
    ;; Also: OK_FUNC (PCAT86)
    HaveFunction:
    cmp ah, 1
    jbe HaveDrive
    cmp ah, 8
    jz HaveDrive
    cmp dl, 1                           ; not a drive, unless it is a fixed disk's for function 8
    jbe HaveDrive
    mov ah, $14
    ;; Also: OK_DRV (PCAT86)
    HaveDrive:
    mov cl, ah
    xor ch, ch
    shl cl, 1
    mov bx, DisketteFunctions-ROM_BASE
    add bx, cx
    mov ah, dh
    xor dh, dh                          ; only the drive
    mov si, ax
    mov di, dx
    mov ah, [DisketteStatus]            ; for <ReadDisketteStatus>
    mov byte [DisketteStatus], 0
    cs
    call word [bx]
    pop si
    pop ds
    pop cx
    pop bx
    pop dx
    pop di
.if VERSION = 3
    ; The caller's flags become these.
    mov bp, sp
    push ax
    pushf
    pop ax
    mov [bp+6], ax
    pop ax
    pop bp
    iret
.else
    pop bp

    ; It drops the flags that the interrupt saved.
    retf 2
.endif
.endproc

;; What <DisketteServices> calls, by AH.
;; Also: FNC_TAB (PCAT86)
DisketteFunctions:
    .word ResetDiskettes-ROM_BASE
    .word ReadDisketteStatus-ROM_BASE
    .word ReadSectors-ROM_BASE
    .word WriteSectors-ROM_BASE
    .word VerifySectors-ROM_BASE
    .word FormatTrack-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word ReadDriveParameters-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word RefuseFunction-ROM_BASE
    .word ReadDriveKind-ROM_BASE
    .word ReadChanged-ROM_BASE
    .word SetFormatKind-ROM_BASE
.if VERSION = 3
    .word SetFormatMedium-ROM_BASE
.endif

;; Function 0: resets the diskette adapter. Each drive's head goes to track 0 before its next use.
;; <DisketteServices> says what comes back.
;; Keeps: DI
;; Also: DISK_RESET (PCAT86)
.proc ResetDiskettes
    mov dx, DisketteControl
    cli
    mov al, [MotorsOn]
    and al, %00111111                   ; the motors, without <WRITING>
    rol al, 4                           ; as <DisketteControl> wants them: the drive low, the motors high
    or al, %00001000                    ; interrupts and DMA on, and the reset, as bit 2 is 0
    out dx, al
    mov byte [DrivesAtHome], 0
    jmps *+2
.if VERSION = 3
    jmps *+2
.endif
    or al, %00000100                    ; and off
    out dx, al
    sti
    call WaitForDiskette
    jc Fail

    ; The controller tells of an interrupt for each of its four drives.
    mov cx, %11000000
    ;; Also: NXT_DRV (PCAT86)
    NextDrive:
    push cx
    mov ax, PopAndFail-ROM_BASE         ; where <SendToDiskette> goes on after an error
    push ax
    mov ah, 8
    call SendToDiskette
    pop ax
    call ReadResults
    pop cx
    jc Fail
    cmp cl, [ControllerStatus]          ; the drive's number after a reset
    jnz Fail
    inc cl
    cmp cl, %11000011
    jbe NextDrive
.if VERSION = 3
    call SendSpecify
.else
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax
    mov ah, 3
    call SendToDiskette
    sub dl, dl
    call ReadTableByte
    call SendToDiskette
    mov dl, 1
    call ReadTableByte
    call SendToDiskette
    pop ax
.endif
    ;; Also: RESBAC (PCAT86)
    Done:
    call EndService
    mov bx, si                          ; the caller's AL
    mov al, bl
    ret
    ;; Also: DR_POP_ERR (PCAT86)
    PopAndFail:
    pop cx
    ;; Also: DR_ERR (PCAT86)
    Fail:
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Done
.endproc

;; Function 1: gives the status of the last operation.
;; Also: DISK_STATUS (PCAT86)
.proc ReadDisketteStatus
    mov [DisketteStatus], ah
    call EndService
    mov bx, si
    mov al, bl
    ret
.endproc

;; Function 2.
.proc ReadSectors
    and byte [MotorsOn], %01111111
    mov ax, $E646                       ; the controller's command, and the DMA controller's mode
    call MoveSectors
    ret
.endproc

;; Function 3.
.proc WriteSectors
    mov ax, $C54A                       ; the controller's command, and the DMA controller's mode
    or byte [MotorsOn], %10000000
    call MoveSectors
    ret
.endproc

;; Function 4: reads sectors, and drops the data.
;; Also: DISK_VERF (PCAT86)
.proc VerifySectors
    and byte [MotorsOn], %01111111
    mov ax, $E642                       ; the controller's command, and the DMA controller's mode
    call MoveSectors
    ret
.endproc

;; Function 5. The memory has four bytes for each sector of the track: its track, head, number, and size.
.proc FormatTrack
    call UnpackState
    call ChooseFormatRate
    or byte [MotorsOn], %10000000
    call CheckChange
    jc Done
.if VERSION = 3
    call SendSpecify
    call IsRateSet
    jz RateGood
    call SendRate
    ;; Also: FM_WR (PCAT86)
    RateGood:
.else
    call SendRate
.endif
    mov al, $4A                         ; the DMA controller's mode
    call SetUpDma
    jc Done
    mov ah, $4D                         ; the controller's command
    call StartCommand
.if VERSION = 3
    jc Done
.endif
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax

    ; The sectors' size, their number, the gap between them, and the byte to fill them with.
    mov dl, 3
    call ReadTableByte
    call SendToDiskette
    mov dl, 4
    call ReadTableByte
    call SendToDiskette
    mov dl, 7
    call ReadTableByte
    call SendToDiskette
    mov dl, 8
    call ReadTableByte
    call SendToDiskette
    pop ax
    call EndCommand
    ;; Also: FM_DON (PCAT86)
    Done:
    call PackState
    call EndService
    mov bx, si
    mov al, bl
    ret
.endproc

;; There is no such function.
;; Also: FNC_ERR (PCAT86)
.proc RefuseFunction
    mov ax, si
    mov ah, ERROR_COMMAND
    mov [DisketteStatus], ah
    stc
    ret
.endproc

;; Function 8.
;; Out: AX = 0, BL = the drive's type, or 0 when the settings don't have one, CH = the last track, CL = the sectors of a
;;     track, DH = the last head, DL = the number of drives, ES:DI = the parameters for <DisketteTableVector>; all but
;;     DL 0 when the drive isn't there
;;
;; A fixed disk's number is an error.
;; Also: DISK_PARMS (PCAT86)
.proc ReadDriveParameters
.if VERSION = 2
    cmp di, $0080
    jb IsDiskette
    mov ax, si
    mov ah, ERROR_COMMAND
    stc
    ret
    ;; Also: DISK_P2 (PCAT86)
    IsDiskette:
.endif
    call UnpackState
    mov word [bp+2], 0
    mov ax, [Equipment]
    and al, %11000001
    mov dl, 2
    cmp al, %01000001                   ; two drives
.if VERSION = 3
    jz KeepCount
.else
    jz HaveCount
.endif
    dec dl
    cmp al, %00000001                   ; one drive
.if VERSION = 3
    jnz NoDrives
    ;; Also: STO_DL (PCAT86)
    KeepCount:
.else
    jnz NoDrives
    ;; Also: DISK_P3 (PCAT86)
    HaveCount:
.endif
    mov [bp+4], dl
    cmp di, 1
.if VERSION = 3
    ja NotThere
.else
    ja NotThere
.endif
    mov byte [bp+5], 1                  ; two heads
    call ReadDriveType
.if VERSION = 3
    jc TryState
    or al, al
    jz TryState
    call FindMedium
    jc TryState
    mov [bp+2], al
    cs
    mov cl, [bx+MediaSectors]
    cs
    mov ch, [bx+MediaLastTrack]
    jmps KeepSize

    ; The settings don't say what the drive is, so go by what is known of the diskette in it.
    ;; Also: CHK_EST (PCAT86)
    TryState:
    mov ah, [di+DriveStates]
    test ah, MEDIUM_KNOWN
    jz NotThere
    ;; Also: USE_EST (PCAT86)
    UseState:
    and ah, RATE_BITS
    cmp ah, RATE_250K
    jne HighRate
    mov al, 1
    call FindMedium
    cs
    mov cl, [bx+MediaSectors]
    cs
    mov ch, [bx+MediaLastTrack]
    test byte [di+DriveStates], DRIVE_80_TRACKS
    jz KeepSize
    ;; Also: PARM144 (PCAT86)
    Use1440K:
    mov al, 4
    call FindMedium
    cs
    mov cl, [bx+MediaSectors]
    cs
    mov ch, [bx+MediaLastTrack]
    ;; Also: STO_CX (PCAT86)
    KeepSize:
    mov [bp+0], cx
    ;; Also: ES_DI (PCAT86)
    KeepTable:
    mov [bp+6], bx
    mov ax, cs
    mov es, ax
    ;; Also: DP_OUT (PCAT86)
    Done:
.else
    jc TryState
    or al, al
    jz TryState
    cmp al, 3
    ja TryState
    mov [bp+2], al
    dec al
    shl al, 1
    mov bl, al
    xor bh, bh
    cs
    mov cx, [bx+DriveSizes-ROM_BASE]

    ; What is known of the diskette counts more than the drive's type.
    ;; Also: DISK_P4 (PCAT86)
    TryState:
    mov al, [di+DriveStates]
    test al, MEDIUM_KNOWN
    jnz UseState
    cmp byte [bp+2], 0
    jz NotThere
    jmps KeepSize
    ;; Also: DISK_P5 (PCAT86)
    UseState:
    and al, RATE_BITS
    cs
    mov cx, [DriveSizes-ROM_BASE+2]
    cmp al, RATE_250K
    jne KeepSize
    cs
    mov cx, [DriveSizes-ROM_BASE]
    test byte [di+DriveStates], DRIVE_80_TRACKS
    jz KeepSize
    cs
    mov cx, [DriveSizes-ROM_BASE+4]
    ;; Also: DISK_P6 (PCAT86)
    KeepSize:
    mov [bp+0], cx
    lea ax, [DisketteParameters-ROM_BASE]
    mov [bp+6], ax
    mov ax, cs
    ;; Also: DISK_P7 (PCAT86)
    Done:
    mov es, ax
.endif
    call PackState
    xor ax, ax
    clc
    ret
.if VERSION = 3
    ;; Also: NON_DRV (PCAT86)
    NoDrives:
    mov byte [bp+4], 0
    ;; Also: NON_DRV1 (PCAT86)
    NotThere:
    cmp di, $0080
    jb GiveZeros
    call PackState
    mov ax, si
    mov ah, ERROR_COMMAND
    stc
    ret
    ;; Also: NON_DRV2 (PCAT86)
    GiveZeros:
.else
    ;; Also: DISK_P8 (PCAT86)
    NoDrives:
    mov byte [bp+4], 0
    ;; Also: DISK_P9 (PCAT86)
    NotThere:
.endif
    xor ax, ax
    mov [bp+0], ax
    mov [bp+5], ah
    mov [bp+6], ax
.if VERSION = 3
    mov es, ax
    jmps Done
    ;; Also: USE_EST2 (PCAT86)
    HighRate:
    mov al, 2
    call FindMedium
    cs
    mov cl, [bx+MediaSectors]
    cs
    mov ch, [bx+MediaLastTrack]
    cmp ah, RATE_300K
    je KeepSize
    jmps Use1440K
.else
    jmps Done
.endif
.endproc

.if VERSION = 2

;; The sectors of a track and the number of the last track, for a drive's type, from 1.
;; Also: DR_PT (PCAT86)
DriveSizes:
    .byte $09, $27
    .byte $0F, $4F
    .byte $09, $4F
.endif

;; Function $15.
;; Out: AH = 0 when there is no such drive, 1 for one that doesn't know that its diskette was changed, 2 for one that
;;     does
;; Also: DISK_TYPE (PCAT86)
.proc ReadDriveKind
    call UnpackState
    mov al, [di+DriveStates]
    or al, al
    jz NoDrive
    mov ah, 1
    test al, DRIVE_80_TRACKS
    jz Done
    mov ah, 2
    ;; Also: DT_BACK (PCAT86)
    Done:
    push ax
    call PackState
    pop ax
    clc
    mov bx, si
    mov al, bl
    ret
    ;; Also: NO_DRV (PCAT86)
    NoDrive:
    xor ah, ah
    jmps Done
.endproc

;; Function $16: sees whether the diskette was changed, which a drive with 40 tracks can't say, so that it always was.
;; Also: DISK_CHANGE (PCAT86)
.proc ReadChanged
    call UnpackState
    mov al, [di+DriveStates]
    or al, al
    jz NoDrive
    test al, DRIVE_80_TRACKS
    jz Changed
    call ReadChange
    jz Done
    ;; Also: SETIT (PCAT86)
    Changed:
    mov byte [DisketteStatus], ERROR_CHANGED
    ;; Also: FINIS (PCAT86)
    Done:
    call PackState
    call EndService
    mov bx, si
    mov al, bl
    ret
    ;; Also: DC_NON (PCAT86)
    NoDrive:
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmps Done
.endproc

;; Function $17: says what diskette is to be formatted, and in what drive.
;; In: AL = 1 for 360K in a 360K drive, 2 for 360K in a 1.2 MB drive, 3 for 1.2 MB, 4 for 720K
;; Also: FORMAT_SET (PCAT86)
.proc SetFormatKind
    call UnpackState
    push si
    mov ax, si
    xor ah, ah
    mov si, ax
    and byte [di+DriveStates], $0F
    dec si
    jnz TryMixed
    or byte [di+DriveStates], MEDIUM_KNOWN+RATE_250K
    jmps Done
    ;; Also: NOT_320 (PCAT86)
    TryMixed:
    call CheckChange
    cmp byte [DisketteStatus], ERROR_TIME_OUT
    jz Done
    dec si
    jnz Try1200K
    or byte [di+DriveStates], MEDIUM_KNOWN+DOUBLE_STEP+RATE_300K
    jmps Done
    ;; Also: NOT_320_12 (PCAT86)
    Try1200K:
    dec si
    jnz Try720K
    or byte [di+DriveStates], MEDIUM_KNOWN+RATE_500K
    jmps Done
    ;; Also: NOT_12 (PCAT86)
    Try720K:
    dec si
    jnz Refuse
    test byte [di+DriveStates], DRIVE_KNOWN
    jz At250K
    mov al, MEDIUM_KNOWN+RATE_300K
    test byte [di+DriveStates], DRIVE_HIGH_CAPACITY
    jnz KeepState
    ;; Also: ASSUME (PCAT86)
    At250K:
    mov al, MEDIUM_KNOWN+RATE_250K
    ;; Also: OR_IT_IN (PCAT86)
    KeepState:
    or [di+DriveStates], al
    Done:
    call PackState
    call EndService
    pop bx
    mov al, bl
    ret
    ;; Also: FS_ERR (PCAT86)
    Refuse:
    mov byte [DisketteStatus], ERROR_COMMAND
    jmps Done
.endproc

.if VERSION = 3

;; Function $18: finds the medium for a drive by its size, for the format that follows.
;; In: CH = the last track, CL = the sectors of a track
;; Out: ES:DI = the parameters for <DisketteTableVector>, as they were when no medium fits
;; Also: SET_MEDIA (PCAT86)
.proc SetFormatMedium
    call UnpackState
    call ReadDriveType
    jc Begin360K
    or al, al
    jz Done
    call FindMedium
    jc Begin360K
    push di
    xor bx, bx                          ; three bytes for each
    mov cx, 6
    ;; Also: DR_SEARCH (PCAT86)
    NextMedium:
    cs
    mov ah, [bx+DriveMedia-ROM_BASE]
    and ah, $7F
    cmp al, ah
    jne TryNext
    ;; Also: DR_FND (PCAT86)
    HaveTable:
    cs
    mov di, [bx+DriveMedia-ROM_BASE++1]
    cs
    mov ah, [di+MediaSectors]
    cmp [bp+0], ah
    jne TryNext                         ; other sectors
    cs
    mov ah, [di+MediaLastTrack]
    cmp [bp+1], ah
    je Found
    ;; Also: NXT_MD (PCAT86)
    TryNext:
    add bx, 3
    loop NextMedium
    mov byte [DisketteStatus], ERROR_MEDIUM
    pop di
    jmps Done
    ;; Also: SM_ASSUME (PCAT86)
    Begin360K:
    mov cx, 6
    xor bx, bx
    push di
    jmps HaveTable
    ;; Also: MD_FND (PCAT86)
    Found:
    cs
    mov al, [di+MediaRate]
    cmp al, RATE_300K                   ; it is the 360K diskette in a 1.2 MB drive
    jne HaveRate
    or al, DOUBLE_STEP
    ;; Also: MD_SET (PCAT86)
    HaveRate:
    mov [bp+6], di
    or al, MEDIUM_KNOWN
    pop di
    and byte [di+DriveStates], $0F
    or [di+DriveStates], al
    mov ax, cs
    mov es, ax
    ;; Also: SM_RTN (PCAT86)
    Done:
    call PackState
    call EndService
    ret
.endproc

;; Finds the usual medium of a type of drive.
;; In: AL = the type
;; Out: BX = the medium's parameters, carry = set when there is no such type
;; Keeps: AX, CX
;; Also: DR_TYPE_CHECK (PCAT86)
.proc FindMedium
    push ax
    push cx
    xor bx, bx
    mov cx, 6
    ;; Also: TYPE_CHK (PCAT86)
    NextType:
    cs
    mov ah, [bx+DriveMedia-ROM_BASE]
    cmp al, ah
    je Found
    add bx, 3
    loop NextType
    stc
    jmps Done
    ;; Also: DR_TYPE_VALID (PCAT86)
    Found:
    cs
    mov bx, [bx+DriveMedia-ROM_BASE++1]
    ;; Also: TYPE_RTN (PCAT86)
    Done:
    pop cx
    pop ax
    ret
.endproc

;; Gives the diskette controller the times for the head, from the table at <DisketteTableVector>.
;; Keeps: AX
;; Also: SEND_SPEC (PCAT86)
.proc SendSpecify
    push ax
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax
    mov ah, 3
    call SendToDiskette
    sub dl, dl
    call ReadTableByte
    call SendToDiskette
    mov dl, 1
    call ReadTableByte
    call SendToDiskette
    pop ax
    ;; Also: SPECBAC (PCAT86)
    Done:
    pop ax
    ret
.endproc

;; Gives the diskette controller the times for the head, from a medium's parameters.
;; In: CS:BX = the parameters
;; Keeps: AX
;; Also: SEND_SPEC_MD (PCAT86)
.proc SendMediumSpecify
    push ax
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax
    mov ah, 3
    call SendToDiskette
    cs
    mov ah, [bx]
    call SendToDiskette
    cs
    mov ah, [bx+MediaSpecify2]
    call SendToDiskette
    pop ax
    ;; Also: SPEC_ESBAC (PCAT86)
    Done:
    pop ax
    ret
.endproc
.endif

;; Changes a drive's byte in <DriveStates> from what programs see to what the services use, whose bits 0 to 2 are from
;; <DriveKinds>. Finds out what the drive is when nothing is known.
;; In: DI = the drive
;; Also: XLAT_NEW (PCAT86)
.proc UnpackState
    cmp di, 1
    ja Done
    cmp byte [di+DriveStates], 0
    jz Detect
    mov cx, di
    shl cl, 2                           ; four bits for each drive
    mov al, [DriveKinds]
    ror al, cl
    and al, DRIVE_KNOWN+DRIVE_HIGH_CAPACITY+DRIVE_80_TRACKS
    and byte [di+DriveStates], $F8
    or [di+DriveStates], al
    ;; Also: XN_OUT (PCAT86)
    Done:
    ret
    ;; Also: DO_DET (PCAT86)
    Detect:
    call DetectDrive
    ret
.endproc

;; Changes a drive's byte in <DriveStates> back to what programs see, and keeps what the drive is in <DriveKinds>.
;; In: DI = the drive
;; Keeps: DI
;; Also: XLAT_OLD (PCAT86)
.proc PackState
    cmp di, 1
    ja Done
    cmp byte [di+DriveStates], 0
    jz Done
    mov cx, di
    shl cl, 2
    mov ah, DRIVE_HIGH_CAPACITY
    ror ah, cl
    test [DriveKinds], ah               ; known already to have more than one rate
    jnz HaveKind
    mov ah, DRIVE_KNOWN+DRIVE_HIGH_CAPACITY+DRIVE_80_TRACKS
    ror ah, cl
    not ah
    and [DriveKinds], ah
    mov al, [di+DriveStates]
    and al, DRIVE_KNOWN+DRIVE_HIGH_CAPACITY+DRIVE_80_TRACKS
    ror al, cl
    or [DriveKinds], al
    ;; Also: SAVE_SET (PCAT86)
    HaveKind:
    mov ah, [di+DriveStates]
    mov bh, ah
    and ah, RATE_BITS
.if VERSION = 3
    cmp ah, RATE_500K
    jz At500K
.else
    mov al, SHOWN_1200K_UNKNOWN
    cmp ah, RATE_500K
    jz IsKnown
.endif
    mov al, SHOWN_360K_IN_1200K_UNKNOWN
    cmp ah, RATE_300K
    jnz At250K
    test bh, DOUBLE_STEP
    jnz IsKnown
    ;; Also: UNKNO (PCAT86)
    Other:
    mov al, SHOWN_OTHER
    jmps Keep
.if VERSION = 3
    ;; Also: CHK_144 (PCAT86)
    At500K:
    call ReadDriveType
    jc Other
    cmp al, 2                           ; a 1.2 MB drive
    jne Other
    mov al, SHOWN_1200K_UNKNOWN
    jmps IsKnown
.endif
    ;; Also: CHK_250 (PCAT86)
    At250K:
    mov al, SHOWN_360K_UNKNOWN
    cmp ah, RATE_250K
    jnz Other
    test bh, DRIVE_80_TRACKS
    jnz Other
    ;; Also: TST_DET (PCAT86)
    IsKnown:
    test bh, MEDIUM_KNOWN
    jz Keep
    add al, 3                           ; the same three, but known
    ;; Also: AL_SET (PCAT86)
    Keep:
    and byte [di+DriveStates], $F8
    or [di+DriveStates], al
    ;; Also: XO_OUT (PCAT86)
    Done:
    ret
.endproc

;; Reads, writes or verifies sectors, and tries the diskette's data rates in turn until one works. <DisketteServices>
;; says what comes back.
;; In: AH = the controller's command, AL = the DMA controller's mode
;; Also: RD_WR_VF (PCAT86)
.proc MoveSectors
    push ax
    call UnpackState
    call ChooseFirstRate
    pop ax
    ;; Also: DO_AGAIN (PCAT86)
    TryAgain:
    push ax
    call CheckChange
    pop ax
.if VERSION = 3
    jnc SameDiskette
    jmp Finish
    ;; Also: RWV (PCAT86)
    SameDiskette:
    push ax
    mov dh, [di+DriveStates]
    and dh, RATE_BITS
    call ReadDriveType
    jc Assume

    ; The settings' type counts only when it has as many tracks as the drive showed to have.
    cmp al, 1
    jne NotType1
    test byte [di+DriveStates], DRIVE_80_TRACKS
    jz HaveType
    mov al, 2
    jmps HaveType
    ;; Also: RWV_1 (PCAT86)
    NotType1:
    jb HaveType
    test byte [di+DriveStates], DRIVE_80_TRACKS
    jnz HaveType
    mov al, 1
    ;; Also: RWV_2 (PCAT86)
    HaveType:
    or al, al
    jz Assume
    call FindMedium
    jc Assume

    ; The drive's medium with the rate to try.
    push di
    xor bx, bx
    mov cx, 6
    ;; Also: RWV_DR_SEARCH (PCAT86)
    NextMedium:
    cs
    mov ah, [bx+DriveMedia-ROM_BASE]
    and ah, $7F
    cmp al, ah
    jne TryNext
    ;; Also: RWV_DR_FND (PCAT86)
    HaveTable:
    cs
    mov di, [bx+DriveMedia-ROM_BASE++1]
    cs
    cmp dh, [di+MediaRate]
    je Found
    ;; Also: RWV_NXT_MD (PCAT86)
    TryNext:
    add bx, 3
    loop NextMedium
    pop di
    ;; Also: RWV_ASSUME (PCAT86)
    Assume:
    mov bx, Medium360K-ROM_BASE
    test byte [di+DriveStates], DRIVE_80_TRACKS
    jz HaveMedium
    mov bx, Medium1200K-ROM_BASE
    jmps HaveMedium
    nop
    ;; Also: RWV_MD_FND (PCAT86)
    Found:
    mov bx, di
    pop di
    ;; Also: RWV_MD_FND1 (PCAT86)
    HaveMedium:
    call SendMediumSpecify
    call IsRateSet
    jz RateGood
    call SendRate
    ;; Also: RWV_DBL (PCAT86)
    RateGood:
    push bx
    call CheckTracks
    pop bx
.else
    jc Finish
    push ax
    call SendRate
    call CheckTracks
.endif
    jc Ended
    pop ax
    push ax
.if VERSION = 3
    push bx
    call SetUpDma
    pop bx
.else
    call SetUpDma
.endif
    pop ax
    jc Done
    push ax
.if VERSION = 3
    push bx
    call StartCommand
    pop bx
    jc Ended
    call SendSectorCommand
    jc Ended
.else
    call StartCommand
    call SendSectorCommand
.endif
    call EndCommand
    ;; Also: CHK_RET (PCAT86)
    Ended:
    call TryNextRate
    pop ax
.if VERSION = 3
    jnc Finish
    jmp TryAgain
.else
    jc TryAgain
.endif
    ;; Also: RWV_END (PCAT86)
    Finish:
    call KeepWhatWorked
    call CountSectors
    ;; Also: RWV_BAC (PCAT86)
    Done:
    push ax
    call PackState
    pop ax
    call EndService
    ret
.endproc

;; Chooses the data rate to try first, and the one to end with, when the diskette isn't known.
;; In: DI = the drive
;; Also: SETUP_STATE (PCAT86)
.proc ChooseFirstRate
    test byte [di+DriveStates], MEDIUM_KNOWN
    jnz Done
    mov ax, RATE_300K*HIGH+RATE_250K
    test byte [di+DriveStates], DRIVE_KNOWN
    jz Keep
.if VERSION = 2
    mov al, RATE_500K
.endif
    test byte [di+DriveStates], DRIVE_HIGH_CAPACITY
    jnz Keep
    mov ax, RATE_250K*BOTH              ; a drive with one rate
    ;; Also: AX_SET (PCAT86)
    Keep:
    and byte [di+DriveStates], $1F
    or [di+DriveStates], ah
    and byte [LastDataRate], <(~LAST_RATE_BITS)
    ror al, 4                           ; to bits 2 and 3, <LAST_RATE_BITS>
    or [LastDataRate], al
    Done:
    ret
.endproc

;; Chooses the data rate for a format by the drive's type, unless the diskette is known already.
;; In: DI = the drive
;; Also: FMT_INIT (PCAT86)
.proc ChooseFormatRate
    test byte [di+DriveStates], MEDIUM_KNOWN
    jnz Done
    call ReadDriveType
    jc BadType
    dec al
    js BadType                          ; no drive
    mov ah, [di+DriveStates]
    and ah, $0F
    or al, al
    jnz Try1200K
    or ah, MEDIUM_KNOWN+RATE_250K
    jmps Keep
    ;; Also: N_360 (PCAT86)
    Try1200K:
    dec al
    jnz Try720K
.if VERSION = 3
    ;; Also: F1_RATE (PCAT86)
    At500K:
.endif
    or ah, MEDIUM_KNOWN+RATE_500K
    jmps Keep
    ;; Also: N_12 (PCAT86)
    Try720K:
    dec al
.if VERSION = 3
    jnz Try1440K
.else
    jnz BadType
.endif
    test ah, DRIVE_KNOWN
    jz At250K
    test ah, DRIVE_HIGH_CAPACITY
    jz At250K
    or ah, MEDIUM_KNOWN+RATE_300K
    jmps Keep
.if VERSION = 3
    ;; Also: N_720 (PCAT86)
    Try1440K:
    dec al
    jnz BadType
    jmps At500K
.endif
    ;; Also: ISNT_12 (PCAT86)
    At250K:
    or ah, MEDIUM_KNOWN+RATE_250K
    ;; Also: SKP_STATE (PCAT86)
    Keep:
    mov [di+DriveStates], ah
    ;; Also: F1_OUT (PCAT86)
    Done:
    ret
    ;; Also: CL_DRV (PCAT86)
    BadType:
    xor ah, ah
    jmps Keep
.endproc

;; Sees whether the diskette was changed. If so nothing is known of it, and the drive is made to forget the change,
;; which takes a step of its head.
;; In: DI = the drive
;; Out: carry = set when it was changed, and <DisketteStatus> = <ERROR_CHANGED>, or <ERROR_TIME_OUT> when there is no
;;     diskette
;; Also: MED_CHANGE (PCAT86)
.proc CheckChange
    call ReadChange
.if VERSION = 3
    jz Same
.else
    jz Same
.endif
    and byte [di+DriveStates], <(~MEDIUM_KNOWN)
    mov cx, di
    mov al, 1
    shl al, cl
    not al
    cli
    and [MotorsOn], al                  ; so that <StartMotor> waits for the speed again
    sti
    call StartMotor
    call ResetDiskettes
    mov ch, 1
    call MoveHead
    xor ch, ch
    call MoveHead
    mov byte [DisketteStatus], ERROR_CHANGED
.if VERSION = 3
    call ReadChange
    jz Changed
    ;; Also: OK_4 (PCAT86)
    NoDiskette:
    mov byte [DisketteStatus], ERROR_TIME_OUT
    ;; Also: OK_2 (PCAT86)
    Changed:
.else
    call ReadChange
    jz Changed
    mov byte [DisketteStatus], ERROR_TIME_OUT
    ;; Also: MED_C8 (PCAT86)
    Changed:
.endif
    stc
    ret
.if VERSION = 3
    ;; Also: MC_OUT (PCAT86)
    Same:
.else
    ;; Also: MED_C9 (PCAT86)
    Same:
.endif
    clc
    ret
.endproc

;; Sets the diskettes' data rate to the drive's.
;; In: DI = the drive
;; Keeps: DI
;; Also: SEND_RATE (PCAT86)
.proc SendRate
.if VERSION = 3
    push ax
    and byte [LastDataRate], <(~RATE_BITS)
    mov al, [di+DriveStates]
    and al, RATE_BITS
.else
    mov ah, [LastDataRate]
    mov al, [di+DriveStates]
    and ax, RATE_BITS*BOTH
    cmp al, ah
    je Done
    and byte [LastDataRate], <(~RATE_BITS)
.endif
    or [LastDataRate], al
    rol al, 2                           ; bits 6 and 7 to 0 and 1
    mov dx, DisketteRate
    out dx, al
.if VERSION = 3
    pop ax
.else
    ;; Also: C_S_OUT (PCAT86)
    Done:
.endif
    ret
.endproc

.if VERSION = 3

;; Sees whether the data rate is the drive's already.
;; In: DI = the drive
;; Out: zero = set when it is
;; Keeps: AX
;; Also: CHK_LASTRATE (PCAT86)
.proc IsRateSet
    push ax
    mov ah, [LastDataRate]
    mov al, [di+DriveStates]
    and ax, RATE_BITS*BOTH
    cmp al, ah
    pop ax
    ret
.endproc
.endif

;; Sets up the DMA controller for the sectors.
;; In: AL = the mode, as <DMA_DISKETTE_READ>
;; Out: carry = set when the memory crosses an address of whole 64K, which a DMA channel can't, interrupt = set
;; Also: DMA_SETUP (PCAT86)
.proc SetUpDma
    cli
    out DmaByteOrder, al                ; any value makes the next byte the low one
    jmps *+2
    out DmaMode, al
.if VERSION = 3
    cmp al, $42
    jne NotVerify
    xor ax, ax
    jmps HaveAddress                    ; a verify needs no memory
    ;; Also: NOT_VERF (PCAT86)
    NotVerify:
.endif
    mov ax, es
    rol ax, 4
    mov ch, al
    and al, %11110000
    add ax, [bp+2]
    jnc HaveAddress
    inc ch                              ; the carry goes to bits 16 to 19
    HaveAddress:
    push ax
    out DmaAddress2, al
    jmps *+2
    mov al, ah
    out DmaAddress2, al
    mov al, ch
    jmps *+2
    and al, %00001111
    out DmaPage2, al
    mov ax, si                          ; the sectors
    xchg al, ah
    sub al, al                          ; times 256, and half of it, for 128 bytes
    shr ax, 1
    push ax
    mov dl, 3
    call ReadTableByte
    mov cl, ah                          ; the size: 0 for 128 bytes, 2 for 512
    pop ax
    shl ax, cl
    dec ax
    push ax
    out DmaCount2, al
    jmps *+2
    mov al, ah
    out DmaCount2, al
    sti
    pop cx

    ; The last byte's address.
    pop ax
    add ax, cx
    mov al, 2                           ; turns channel 2 on
.if VERSION = 3
    jmps *+2
.endif
    out DmaMask, al
    jnc Done
    mov byte [DisketteStatus], ERROR_64K
    ;; Also: NO_BAD (PCAT86)
    Done:
    ret
.endproc

;; Starts the motor, moves the head, and sends the first two bytes of a command.
;; In: AH = the command
;; Out: carry = set after an error
;; Also: NEC_INIT (PCAT86)
.proc StartCommand
    push ax
    call StartMotor
    mov ch, [bp+1]
    call MoveHead
    pop ax
    jc Done
    mov bx, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push bx
    call SendToDiskette
    mov ax, si
    mov bx, di
    shl ah, 2                           ; the head, in bit 2, with the drive in bits 0 and 1
    and ah, %00000100
    or ah, bl
    call SendToDiskette
    pop bx
    ;; Also: ER_1 (PCAT86)
    Done:
    ret
.endproc

;; Sends the rest of a command to read or write: the track, head, sector, size, the track's last sector, the gap, and
;; the data's length for sectors of 128 bytes.
;; In: CS:BX = the medium's parameters, in the version of November 15, 1985
;; Out: carry = set after an error
;; Also: RWV_COM (PCAT86)
.proc SendSectorCommand
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax
    mov ah, [bp+1]
    call SendToDiskette
    mov ax, si
    call SendToDiskette
    mov ah, [bp+0]
    call SendToDiskette
    mov dl, 3
    call ReadTableByte
    call SendToDiskette
    mov dl, 4
    call ReadTableByte
    call SendToDiskette
.if VERSION = 3
    cs
    mov ah, [bx+MediaGap]
.else
    mov al, [di+DriveStates]

    ; The gap for 500,000 bits a second, and for the others. The one that was meant for 300,000 is never taken, as the
    ; rate is in bits 6 and 7, so that it isn't 1.
    mov ah, $1B
    and al, RATE_BITS
    jz SendGap
    mov ah, $23
    dec al
    jz SendGap
    mov ah, $2A
.endif
    ;; Also: R15 (PCAT86)
    SendGap:
    call SendToDiskette
    mov dl, 6
    call ReadTableByte
    call SendToDiskette
    pop ax
    ;; Also: ER_2 (PCAT86)
    Done:
    ret
.endproc

;; Waits for the end of a command, reads its results, and turns them into <DisketteStatus>.
;; Out: carry = set after an error
;; Also: NEC_TERM (PCAT86)
.proc EndCommand
    push si
    call WaitForDiskette
    pushf
    call ReadResults
    jc PopAndEnd
    popf
    jc Done
    cld
    mov si, ControllerStatus
    lodsb
    and al, %11000000                   ; how the command ended
    jz Done
    cmp al, %01000000                   ; not by the controller's own fault
    jnz Other

    ; The second byte's bits, from the left: no sector after the last one, a wrong check, data that came too late, no
    ; such sector, write-protected, and no address mark.
    lodsb
    shl al, 1
    mov ah, ERROR_NO_SECTOR
    jc Failed
    shl al, 2
    mov ah, ERROR_CRC
    jc Failed
    shl al, 1
    mov ah, ERROR_DMA
    jc Failed
    shl al, 2
    mov ah, ERROR_NO_SECTOR
    jc Failed
    shl al, 1
    mov ah, ERROR_WRITE_PROTECT
    jc Failed
    shl al, 1
    mov ah, ERROR_NO_MARK
    jc Failed
    Other:
    mov ah, ERROR_CONTROLLER
    Failed:
    or [DisketteStatus], ah
    ;; Also: SET_END (PCAT86)
    Done:
    cmp byte [DisketteStatus], 1
    cmc
    pop si
    ret
    ;; Also: SET_END_POP (PCAT86)
    PopAndEnd:
    popf
    jmps Done
.endproc

;; Keeps, after an operation without an error, that the diskette is known, and the drive by the rate that worked.
;; In: DI = the drive
;; Also: DSTATE (PCAT86)
.proc KeepWhatWorked
    cmp byte [DisketteStatus], 0
    jnz Done
    or byte [di+DriveStates], MEDIUM_KNOWN
    test byte [di+DriveStates], DRIVE_KNOWN
    jnz Done
    mov al, [di+DriveStates]
    and al, RATE_BITS
    cmp al, RATE_250K                   ; only a drive with one rate
    jne ManyRates
.if VERSION = 3
    call ReadDriveType
    jc ManyRates
    cmp al, 4                           ; a 1.44 MB drive has this rate too
    je ManyRates
.endif
    and byte [di+DriveStates], <(~DRIVE_HIGH_CAPACITY)
    or byte [di+DriveStates], DRIVE_KNOWN
    jmps Done
    ;; Also: M_12 (PCAT86)
    ManyRates:
    or byte [di+DriveStates], DRIVE_KNOWN+DRIVE_HIGH_CAPACITY
    ;; Also: SETBAC (PCAT86)
    Done:
    ret
.endproc

;; After an error with a diskette that isn't known, chooses the next data rate.
;; In: DI = the drive
;; Out: carry = set when there is one to try
;; Also: RETRY (PCAT86)
.proc TryNextRate
    cmp byte [DisketteStatus], 0
    jz GiveUp
    cmp byte [DisketteStatus], ERROR_TIME_OUT
    jz GiveUp
    mov ah, [di+DriveStates]
    test ah, MEDIUM_KNOWN
    jnz GiveUp
    and ah, RATE_BITS
    mov ch, [LastDataRate]
    rol ch, 4
    and ch, RATE_BITS
    cmp ch, ah                          ; all were tried
    je GiveUp

    ; 250,000 bits a second after 500,000, then 300,000, and 500,000 again.
    cmp ah, RATE_500K+1
    rcr ah, 1
    and ah, RATE_BITS
    and byte [di+DriveStates], $1F
    or [di+DriveStates], ah
    mov byte [DisketteStatus], 0
    stc
    ret
    ;; Also: NO_RETRY (PCAT86)
    GiveUp:
    clc
    ret
.endproc

;; Counts the sectors that were moved, by where the controller stopped.
;; Out: AL = the number, 0 after an error
;; Also: NUM_TRANS (PCAT86)
.proc CountSectors
    xor al, al
    cmp byte [DisketteStatus], 0
    jnz Done
    mov dl, 4
    call ReadTableByte
    mov bl, [ControllerStatus+5]
    mov cx, si
    cmp ch, [ControllerStatus+4]
    jnz OneTrackMore
    mov ch, [ControllerStatus+3]
    cmp ch, [bp+1]
    jz Subtract
    add bl, ah
    ;; Also: DIF_HD (PCAT86)
    OneTrackMore:
    add bl, ah
    ;; Also: SAME_TRK (PCAT86)
    Subtract:
    sub bl, [bp+0]
    mov al, bl
    ;; Also: NT_OUT (PCAT86)
    Done:
    ret
.endproc

;; Sets how long the motor stays on, and gives the status.
;; Out: AH = <DisketteStatus>, AL = 0 after an error, carry = set after an error
;; Also: SETUP_END (PCAT86)
.proc EndService
    mov dl, 2
    push ax
    call ReadTableByte
    mov [MotorCount], ah
    pop ax
    mov ah, [DisketteStatus]
    or ah, ah
    jz NoError
    xor al, al
    ;; Also: NUN_ERR (PCAT86)
    NoError:
    cmp ah, 1
    cmc
    ret
.endproc

;; Finds out, when the diskette isn't known, whether it has 40 tracks in a drive of 80: reads the track's number in a
;; sector's mark, and compares it with where the head is.
;; In: DI = the drive
;; Out: carry = set after an error
;; Also: SETUP_DBL (PCAT86)
.proc CheckTracks
    mov ah, [di+DriveStates]
    test ah, MEDIUM_KNOWN
    jnz Done
    mov byte [DrivesAtHome], 0
    call StartMotor
    mov ch, 0
    call MoveHead
    call ReadSectorMark
    jc Fail

    ; CH counts sides of tracks, from track 2 to track 39, or to 79 if the drive has them.
    mov cx, $0450
    test byte [di+DriveStates], DRIVE_80_TRACKS
    jz NextSide
    mov cl, $A0
    ;; Also: CNT_OK (PCAT86)
    NextSide:
    push cx
    mov byte [DisketteStatus], 0
    xor ax, ax
    shr ch, 1                           ; the track, with the side in the carry
    rcl al, 3                           ; to bit 2, as the controller wants the head
    push ax
    call MoveHead
    pop ax
    or di, ax
    call ReadSectorMark
    pushf
    and di, %11111011
    popf
    pop cx
    jnc Found                           ; found a mark
    inc ch
    cmp ch, cl
    jnz NextSide
    ;; Also: SD_ERR (PCAT86)
    Fail:
    stc
    ret
    ;; Also: DO_CHK (PCAT86)
    Found:
    mov cl, [ControllerStatus+3]        ; the track in the mark
    mov [di+DriveTracks], cl
    shr ch, 1
    cmp ch, cl
    jz Done
    or byte [di+DriveStates], DOUBLE_STEP
    ;; Also: NO_DBL (PCAT86)
    Done:
    clc
    ret
.endproc

;; Reads the next sector's mark at the head: its track, head, number and size, to the end of <ControllerStatus>.
;; In: DI = the drive, and the head in bit 2
;; Out: carry = set after an error
;; Also: READ_ID (PCAT86)
.proc ReadSectorMark
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax
    mov ah, $4A
    call SendToDiskette
    mov ax, di
    mov ah, al
    call SendToDiskette
    call EndCommand
    pop ax
    ;; Also: ER_3 (PCAT86)
    Done:
    ret
.endproc

;; Reads a diskette drive's type from the settings.
;; In: DI = the drive
;; Out: AL = the type: 0 for no drive, 1 for 360K, 2 for 1.2 MB, 3 for 720K, 4 for 1.44 MB, carry = set when the
;;     settings are bad
;; Also: CMOS_TYPE (PCAT86)
.proc ReadDriveType
    mov al, CmosDiagnostics
    call ReadCmos
    test al, CMOS_POWER_LOST+CMOS_BAD_SUM
    stc
.if VERSION = 3
    jnz Done
.else
    jnz Done
.endif
    mov al, CmosDiskettes
    call ReadCmos
    or di, di
.if VERSION = 3
    jnz IsLow
    ror al, 4                           ; the first drive's is in the high half
    ;; Also: TB (PCAT86)
    IsLow:
    and al, $0F
    ;; Also: BAD_CM (PCAT86)
    Done:
.else
    jnz IsLow
    ror al, 4                           ; the first drive's is in the high half
    ;; Also: CMOS_T5 (PCAT86)
    IsLow:
    and al, $0F
    ;; Also: CMOS_T9 (PCAT86)
    Done:
.endif
    ret
.endproc

;; Reads a byte of the table that <DisketteTableVector> points at: 0 and 1, the head's times; 2, how long the motor
;; stays on; 3, the sectors' size; 4, their number in a track; 5, the gap; 6, the data's length; 7, the gap for a
;; format; 8, the byte that fills it; 9, the time for the head to settle; 10, the time for the motor to start.
;; In: DL = the byte's number
;; Out: AH = the byte, AL = 0, DH = 0
;; Keeps: BX, CX, DL
;; Also: GET_PARM (PCAT86)
.proc ReadTableByte
    push ds
    push si
    sub ax, ax
    mov ds, ax
    xchg dx, bx
    sub bh, bh
    lds si, [DisketteTableVector]
    mov ah, [bx+si]
    xchg dx, bx
    pop si
    pop ds
    ret
.endproc

;; Turns a drive's motor on, and waits for its speed when it was off.
;; In: DI = the drive
;; Also: MOTOR_ON (PCAT86)
.proc StartMotor
.if VERSION = 3
    push bx
.endif
    call TurnMotorOn
    jc Done
    call PackState
    mov ax, $90FD                       ; another task may run meanwhile, and does the waiting then
    int $15
    pushf
    call UnpackState
    popf
    jnc WaitForSpeed
    call TurnMotorOn                    ; it may have been turned off since
    jc Done
    ;; Also: M_WAIT (PCAT86)
    WaitForSpeed:
    mov dl, 10
    call ReadTableByte
    mov al, ah
    xor ah, ah
    cmp al, 8                           ; at least a second, in eighths
    jae HaveTime
    mov al, 8
    HaveTime:
    push ax
    mov dx, 62500                       ; half an eighth of a second in microseconds
    mul dx
    mov cx, dx
    mov dx, ax
    clc
    rcl dx, 1                           ; and twice that
    rcl cx, 1
    mov ah, $86
    int $15
    pop ax
    jnc Done                            ; the clock did the waiting
    NextEighth:
    mov cx, 8286                        ; refreshes of 15 microseconds: an eighth of a second
    call WaitForRefreshes
    dec al
    jnz NextEighth
    ;; Also: MOT_IS_ON (PCAT86)
    Done:
.if VERSION = 3
    pop bx
.endif
    ret
.endproc

;; Turns a drive's motor on, and chooses the drive.
;; In: DI = the drive
;; Out: carry = clear when the motor was off, so that it needs time
;; Also: TURN_ON (PCAT86)
.proc TurnMotorOn
    mov bx, di
    mov cl, bl
    rol bl, 4
    cli
    mov byte [MotorCount], $FF          ; the timer's interrupt shall not turn it off
    mov al, [MotorsOn]
    and al, %00110000
    mov ah, 1
    shl ah, cl
    cmp al, bl
    jnz TurnOn
    test [MotorsOn], ah
    jnz IsOn
    ;; Also: TURN_IT_ON (PCAT86)
    TurnOn:
    or ah, bl
    mov bh, [MotorsOn]
    and bh, %00001111
    and byte [MotorsOn], %11001111
    or [MotorsOn], ah
    mov al, [MotorsOn]
    mov bl, al
    and bl, %00001111
    sti
    and al, %00111111                   ; as <DisketteControl> wants it, with no reset, and interrupts and DMA on
    rol al, 4
    or al, %00001100
    mov dx, DisketteControl
    out dx, al
    cmp bl, bh                          ; the same motors were on
    jz IsOn
    clc
    ret
    ;; Also: NO_MOT_WAIT (PCAT86)
    IsOn:
    stc
    sti
    ret
.endproc

;; Waits for the head to settle after a move. For writing, a time of 0 in the table counts as 15 milliseconds, or 20
;; at 250,000 bits a second.
;; In: DI = the drive
;; Also: HD_WAIT (PCAT86)
.proc WaitForHead
    mov dl, 9
    call ReadTableByte
    test byte [MotorsOn], %10000000
    jz Reading
    or ah, ah
    jnz Wait
    mov ah, $0F
    mov al, [di+DriveStates]
    and al, RATE_BITS
    cmp al, RATE_250K
    jnz Wait
    mov ah, $14
    jmps Wait
    ;; Also: ISNT_WRITE (PCAT86)
    Reading:
    or ah, ah
    jz Done
    ;; Also: DO_WAT (PCAT86)
    Wait:
    mov al, ah
    xor ah, ah
    push ax
    mov dx, 1000
    mul dx
    mov cx, dx
    mov dx, ax
    mov ah, $86
    int $15
    pop ax
    jnc Done                            ; the clock did the waiting
    NextMillisecond:
    mov cx, 66                          ; refreshes of 15 microseconds: a millisecond
    call WaitForRefreshes
    dec al
    jnz NextMillisecond
    ;; Also: HW_DONE (PCAT86)
    Done:
    ret
.endproc

;; Sends a byte to the diskette controller. After a time out it doesn't return to its caller, but to the address that
;; the caller has on the stack.
;; In: AH = the byte
;; Out: carry = set after a time out, and <DisketteStatus> = <ERROR_TIME_OUT>, AH = changed after a time out
;; Also: NEC_OUTPUT (PCAT86)
.proc SendToDiskette
.if VERSION = 3
    push bx
.endif
    mov dx, DisketteState
    mov bl, 2
    xor cx, cx
    Wait:
    in al, dx
    and al, %11000000
    cmp al, %10000000                   ; ready, and it wants a byte
    jz Ready
    loop Wait
    dec bl
    jnz Wait
    or byte [DisketteStatus], ERROR_TIME_OUT
.if VERSION = 3
    pop bx
.endif
    pop ax                              ; the caller's address
    stc
    ret
    Ready:
    mov al, ah
    inc dx
    out dx, al
.if VERSION = 3
    pushf
    mov cx, 3                           ; refreshes: 45 microseconds
    call WaitForRefreshes
    popf
    pop bx
.endif
    ret
.endproc

;; Moves a drive's head to a track, by way of track 0 the first time.
;; In: DI = the drive, CH = the track
;; Out: carry = set after an error
;; Also: SEEK (PCAT86)
.proc MoveHead
    mov bx, di
.if VERSION = 2
    mov dx, Failed-ROM_BASE             ; where <SendToDiskette> goes on after an error
    push dx
.endif
    mov al, 1
    xchg cl, bl
    rol al, cl
    xchg cl, bl
    test [DrivesAtHome], al
    jnz KnowsTrack
    or [DrivesAtHome], al
    call GoHome                         ; a drive of 80 tracks may need it twice
    jnc IsHome
    mov byte [DisketteStatus], 0
    call GoHome
    jc Done
    ;; Also: AFT_RECAL (PCAT86)
    IsHome:
    mov byte [di+DriveTracks], 0
    or ch, ch
    jz Settle
    KnowsTrack:
    test byte [di+DriveStates], DOUBLE_STEP
    jz HaveTrack
    shl ch, 1
    ;; Also: R7 (PCAT86)
    HaveTrack:
    cmp ch, [di+DriveTracks]
    je Done                             ; it is there already
.if VERSION = 3
    mov dx, Failed-ROM_BASE             ; where <SendToDiskette> goes on after an error
    push dx
.endif
    mov [di+DriveTracks], ch
    mov ah, $0F                         ; the controller's command
    call SendToDiskette
    mov bx, di
    mov ah, bl
    call SendToDiskette
    mov ah, [di+DriveTracks]
    call SendToDiskette
    call EndMove
    ;; Also: DO_WAIT (PCAT86)
    Settle:
    pushf
    call WaitForHead
    popf
    ;; Also: RB (PCAT86)
    Done:
.if VERSION = 2
    pop ax
.endif
    ;; Also: NEC_ERR (PCAT86)
    Failed:
    ret
.endproc

;; Moves a drive's head to track 0.
;; In: DI = the drive
;; Out: carry = set after an error
;; Keeps: CX
;; Also: RECAL (PCAT86)
.proc GoHome
    push cx
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax
    mov ah, 7
    call SendToDiskette
    mov bx, di
    mov ah, bl
    call SendToDiskette
    call EndMove
    pop ax
    ;; Also: RC_BACK (PCAT86)
    Done:
    pop cx
    ret
.endproc

;; Waits for the head to arrive, and asks the controller whether it did.
;; Out: carry = set after an error
;; Also: CHK_STAT_2 (PCAT86)
.proc EndMove
    mov ax, Done-ROM_BASE               ; where <SendToDiskette> goes on after an error
    push ax
    call WaitForDiskette
    jc PopAndEnd
    mov ah, 8
    call SendToDiskette
    call ReadResults
    jc PopAndEnd
    mov al, [ControllerStatus]
    and al, %01100000                   ; an end that isn't a good one, after a move
    cmp al, %01100000
    jz BadMove
    clc
    PopAndEnd:
    pop ax
    ;; Also: CS_BACK (PCAT86)
    Done:
    ret
    BadMove:
    or byte [DisketteStatus], ERROR_SEEK
    stc
    jmps PopAndEnd
.endproc

;; Waits up to about a second for the diskette's interrupt.
;; Out: carry = set after a time out
;; Also: WAIT_INT (PCAT86)
.proc WaitForDiskette
    sti
    clc
    mov ax, $9001                       ; another task may run until it comes
    int $15
    jc TimeOut
    mov bl, 4*WAIT_SCALE
    xor cx, cx
    Wait:
    test byte [DrivesAtHome], DISKETTE_INTERRUPT
    jnz Done
    loop Wait
    dec bl
    jnz Wait
    TimeOut:
    or byte [DisketteStatus], ERROR_TIME_OUT
    stc
    Done:
    pushf
    and byte [DrivesAtHome], <(~DISKETTE_INTERRUPT)
    popf
    ret
.endproc

;; Reads the diskette controller's results to <ControllerStatus>.
;; Out: carry = set after an error
;; Keeps: DI
;; Also: RESULTS (PCAT86)
.proc ReadResults
    push di
    mov di, ControllerStatus
    mov bl, 7                           ; bytes at most
    mov dx, DisketteState
    ;; Also: R10 (PCAT86)
    NextByte:
    mov bh, 2
    xor cx, cx
    Wait:
    in al, dx
    and al, %11000000
    cmp al, %11000000                   ; ready, and it has a byte
    jz Ready
    loop Wait
    dec bh
    jnz Wait
    or byte [DisketteStatus], ERROR_TIME_OUT
    stc
    jmps Done
    Ready:
    inc dx
    in al, dx
    mov [di], al
    inc di
.if VERSION = 3
    mov cx, 3                           ; refreshes: 45 microseconds
.else
    mov cx, 2
.endif
    call WaitForRefreshes
    dec dx
    in al, dx
    test al, %00010000                  ; it has no more
    jz Done
    dec bl
    jnz NextByte
    or byte [DisketteStatus], ERROR_CONTROLLER
    stc
    ;; Also: POPRES (PCAT86)
    Done:
    pop di
    ret
.endproc

;; Reads the line that a drive has for a change of its diskette.
;; In: DI = the drive
;; Out: zero = clear when it was changed
;; Also: READ_DSKCHNG (PCAT86)
.proc ReadChange
    call StartMotor
    mov dx, DisketteRate
    in al, dx
    test al, DISKETTE_CHANGED
    ret
.endproc

;; Finds out whether a drive has 40 tracks or 80. Moves the head from track 0 to <STOP_TRACK>, which one with 40 doesn't
;; reach, and back to <SLOW_TRACK>, and then a track at a time. It is at home too early if it had fewer.
;; In: DI = the drive
;; Also: DRIVE_DET (PCAT86)
.proc DetectDrive
    call StartMotor
    call GoHome
    jc Done
    mov ch, STOP_TRACK
    call MoveHead
    jc Done
    mov ch, SLOW_TRACK+1
    ;; Also: SK_GIN (PCAT86)
    NextTrack:
    dec ch
    push cx
    call MoveHead
    jc PopAndEnd
.if VERSION = 3
    mov ax, PopAndEnd-ROM_BASE          ; where <SendToDiskette> goes on after an error
.else
    mov ax, Done-ROM_BASE
.endif
    push ax
    mov ah, 4
    call SendToDiskette
    mov ax, di
    mov ah, al
    call SendToDiskette
    call ReadResults
    pop ax
    pop cx
    test byte [ControllerStatus], DRIVE_AT_HOME
    jz NextTrack
    or ch, ch                           ; home only at track 0
    jz Has80Tracks
    or byte [di+DriveStates], DRIVE_KNOWN+MEDIUM_KNOWN+RATE_250K
    ret
    ;; Also: IS_80 (PCAT86)
    Has80Tracks:
    or byte [di+DriveStates], DRIVE_80_TRACKS
    ;; Also: DD_BAC (PCAT86)
    Done:
    ret
    ;; Also: POP_BAC (PCAT86)
    PopAndEnd:
    pop cx
    ret
.endproc

;; Interrupt $0E: the diskette controller has ended a command.
;; Keeps: AX, DS
;; Also: DISK_INT_1 (PCAT86)
.proc DisketteInterrupt
.if VERSION = 2
    sti
.endif
    push ax
    push ds
    call SetDataSegment
    or byte [DrivesAtHome], DISKETTE_INTERRUPT
    pop ds
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
.if VERSION = 3
    sti
.endif
    mov ax, $9101                       ; the task that waits for it may go on
    int $15
    pop ax
    iret
.endproc

;; Finds out what the two diskette drives are, for the startup.
;; Keeps: AX, BX, CX, DX, DI, DS
;; Also: DSKETTE_SETUP (PCAT86)
.proc SetUpDiskettes
    push ax
    push bx
    push cx
    push dx
    push di
    push ds
    call SetDataSegment
    or byte [WaitState], 1              ; no waits by the clock, whose interrupt doesn't work yet
    xor di, di
    mov word [DriveStates], 0
    and byte [LastDataRate], $33
    or byte [LastDataRate], RATE_BITS   ; a rate that is none, so that the first one is sent
    mov byte [DrivesAtHome], 0
    mov byte [MotorCount], 0
    mov byte [MotorsOn], 0
    mov byte [DisketteStatus], 0
    ;; Also: SUP0 (PCAT86)
    NextDrive:
    call DetectDrive
    call PackState
    inc di
    cmp di, 2
    jnz NextDrive
    mov byte [DrivesAtHome], 0
    and byte [WaitState], $FE
    call EndService
    pop ds
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret
.endproc
