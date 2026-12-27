; retrocore: style=strict

;; The diskette drives' services and their interrupt, in the BIOS of January 10, 1984.

;; Interrupt $40, and $13 when there is no fixed disk: the diskettes' services.
;; In: AH = 0 to reset the adapter, 1 to read the last status, 2 to read sectors, 3 to write, 4 to verify, 5 to format a
;;     track, $15 to read a drive's kind, $16 to see whether the diskette was changed, $17 to set the kind of diskette
;;     to format, AL = the number of sectors, CH = the track, CL = the first sector, DH = the head, DL = the drive, 0 or
;;     1, ES:BX = the memory
;; Out: AH = <DisketteStatus>, or the drive's kind, carry = set after an error, AL = the sectors that were moved, if the
;;     controller gave its results
;; Keeps: BX, CX, DX, SI, DI, BP, DS
;;
;; Inside, BP points at the caller's DX, with BP, DI, SI, DS, CX and BX after it.
;; Also: DISKETTE_IO_1 (PCAT86)
.proc DisketteServices
    sti
    push bx
    push cx
    push ds
    push si
    push di
    push bp
    push dx
    mov bp, sp
    mov si, BIOS_DATA
    mov ds, si
    cmp ah, 1                           ; a reset and the status need no drive
    jbe TryAgain
    cmp dl, 1
    jbe TryAgain
    ;; Also: R5 (PCAT86)
    Refuse:
    mov byte [DisketteStatus], ERROR_COMMAND
    mov si, 0
    jmps Finish
    ;; Also: R4 (PCAT86)
    TryAgain:
    push ax
    call DoDisketteFunction
    pop si                              ; the function goes to DH
    mov dx, si
    cmp dh, 1
    jbe Finish
    test byte [DriveKinds], COMBINED_ADAPTER
    jz Finish
    cmp dh, $15
    jae Finish
    mov dx, [bp+0]
    xor bh, bh
    mov bl, dl
    mov ah, [DisketteStatus]
    or ah, ah
    jnz NextRate

    ; It worked, so what was tried is what the diskette is.
    mov ah, [bx+DriveStates]
    test ah, MEDIUM_KNOWN
    jnz KnowsMedium
    mov cl, ah
    and cl, STATE_BITS
    add cl, 3                           ; the known states follow the tried ones
    and ah, KEPT_BITS
    or ah, cl
    or ah, MEDIUM_KNOWN
    mov [bx+DriveStates], ah
    KnowsMedium:
    mov byte [bx+DriveStates++2], 0     ; how the next operation begins isn't known
    ;; Also: OK (PCAT86)
    Finish:
    mov bx, 4                           ; how long the motor stays on
    mov dx, si
    push ax
    call ReadTableByte
    mov [MotorCount], ah
    pop ax
    cmp dh, $15                         ; a drive's kind is in AL
    jne NotKind
    xchg ah, al
    clc
    jmps Done
    NotKind:
    mov ah, [DisketteStatus]
    cmp ah, 1
    cmc                                 ; carry = set when AH isn't 0
    Done:
    pop dx
    pop bp
    pop di
    pop si
    pop ds
    pop cx
    pop bx
    retf 2                              ; drops the flags that the interrupt saved

    ; The operation failed. Another state may do when the diskette isn't known.
    ;; Also: RETRY (PCAT86)
    NextRate:
    cmp byte [DisketteStatus], ERROR_CHANGED
    je WasChanged
    mov ah, [bx+DriveStates]
    and ah, STATE_BITS
    cmp ah, 3
    jae KnowsMedium
    inc ah
    cmp ah, 3
    jne HaveState
    mov ah, 0
    ;; Also: R2 (PCAT86)
    HaveState:
    mov ch, [bx+DriveStates++2]         ; all were tried when it is the first one again
    and ch, STATE_BITS
    cmp ch, ah
    je GiveUp

    ; The rates go 250,000, 300,000, and 500,000 bits a second.
    mov ch, [bx+DriveStates]
    rol ch, 1
    rol ch, 1
    and ch, RATE_LOW_BITS
    dec ch
    cmp ch, $FF
    jne HaveRate
    mov ch, RATE_250K_LOW
    ;; Also: R3 (PCAT86)
    HaveRate:
    ror ch, 1
    ror ch, 1
    cmp ah, 1                           ; a 360K diskette in a 1.2 MB drive
    jne KeepState
    or ch, DOUBLE_STEP
    ;; Also: R9 (PCAT86)
    KeepState:
    or ah, ch
    mov [bx+DriveStates], ah
    mov dx, [bp+0]                      ; the caller's registers again, and the function
    mov cx, [bp+10]
    mov bx, [bp+12]
    mov ax, si
    jmp TryAgain
    WasChanged:
    mov dx, [bp+0]
    call ReadChange                     ; it still says so when no diskette is in it
    jnz NoDiskette
    jmp KnowsMedium
    NoDiskette:
    mov byte [DisketteStatus], ERROR_TIME_OUT
    jmp KnowsMedium
    GiveUp:
    mov byte [bx+DriveStates], STATE_GUESS_360K
    jmp KnowsMedium
.endproc

;; Does a function of <DisketteServices>.
;; In: AH, AL, CX, DL, ES and BX as for <DisketteServices>, BP = where DX is on the stack
;; Out: <DisketteStatus>, AL = the number of sectors that were moved, if the controller gave its results
;; Also: J1 (PCAT84)
.proc DoDisketteFunction
    cmp ah, 1
    jbe ChooseFunction
    test byte [DriveKinds], COMBINED_ADAPTER
    jz NoRate
    cmp ah, $15
    jae ChooseFunction
    push ax
    push bx
    push cx
    push dx
    call ReadChange
    jz SameDiskette
    jmp ForgetDiskette                  ; the diskette was changed
    NoRate:
    push ax
    push bx
    push cx
    push dx
    call ReadChange
    jmps Restore
    SameDiskette:
    mov al, [bx+DriveStates]
    or al, al
    jnz HaveState
    mov al, STATE_GUESS_360K
    mov [bx+DriveStates], al
    HaveState:
    cmp al, STATE_START_1200K
    jne KeepStart
    mov cx, [bp+10]                     ; only a 1.2 MB diskette has track 40 and more
    cmp ch, 40
    jb KeepStart
    mov byte [bx+DriveStates], 2
    mov al, 2
    mov dh, [bx+DriveStates++2]
    or dh, dh
    jnz SetRate
    mov byte [bx+DriveStates++2], STATE_START_1200K
    jmps SetRate
    KeepStart:
    mov dl, [bx+DriveStates++2]         ; how the operation begins, for <DisketteServices>
    or dl, dl
    jnz SetRate
    mov [bx+DriveStates++2], al
    SetRate:
    mov cl, [LastDataRate]
    cmp al, cl
    je Restore
    mov [LastDataRate], al
    rol al, 1                           ; bits 6 and 7 to 0 and 1
    rol al, 1
    and al, RATE_LOW_BITS
    mov dx, DisketteRate
    out dx, al
    Restore:
    pop dx
    pop cx
    pop bx
    pop ax
    ChooseFunction:
    mov dh, al                          ; the number of sectors
    and byte [MotorsOn], $7F
    or ah, ah
    jz ResetDiskettes
    dec ah
    jz ReadDisketteStatus
    mov byte [DisketteStatus], 0
    dec ah
    jz ReadSectors
    dec ah
    jnz TryVerify
    jmp WriteSectors
    TryVerify:
    dec ah
    jz VerifySectors
    dec ah
    jz FormatTrack
    sub ah, $10
    jnz TryChange
    jmp ReadDriveKind
    TryChange:
    dec ah
    jnz TryFormatKind
    jmp ReadChanged
    TryFormatKind:
    dec ah
    jnz BadFunction
    jmp SetFormatKind
    BadFunction:
    mov byte [DisketteStatus], ERROR_COMMAND
    ret
.endproc

;; Function 0: resets the diskette adapter. Each drive's head goes to track 0 before its next use.
;; Also: DISK_RESET (PCAT86)
.proc ResetDiskettes
    mov dx, DisketteControl
    cli
    mov al, [MotorsOn]
    and al, $3F                         ; the motors, without <WRITING>
    mov cl, 4
    rol al, cl                          ; as <DisketteControl> wants them: the drive low, the motors high
    or al, 8                            ; interrupts and DMA on, and the reset, as bit 2 is 0
    out dx, al
    mov byte [DrivesAtHome], 0
    mov byte [DisketteStatus], 0
    jmps *+2
    or al, 4                            ; and off
    out dx, al
    sti
    call EndMove
    mov al, [ControllerStatus]
    cmp al, $C0                         ; the first drive, whose state changed
    jz Specify
    or byte [DisketteStatus], ERROR_CONTROLLER
    ret
    Specify:
    mov ah, 3
    call SendToDiskette
    mov bx, 1                           ; twice the number of the table's byte, and 1 to send it
    call ReadTableByte
    mov bx, 3
    call ReadTableByte
    ret
.endproc

;; Function 1: gives the status of the last operation, which <DisketteServices> does.
;; Also: DISK_STATUS (PCAT86)
.proc ReadDisketteStatus
    ret
.endproc

;; Function 2.
.proc ReadSectors
    mov al, $46                         ; the DMA controller's mode
    StartRead:
    call SetUpDma
    mov ah, $E6                         ; the controller's command
    jmps StartOperation
.endproc

;; Function 4: reads sectors, and drops the data.
;; Also: DISK_VERF (PCAT86)
.proc VerifySectors
    mov al, $42                         ; the DMA controller's mode: it moves nothing
    jmps ReadSectors::StartRead
.endproc

;; Function 5. The memory has four bytes for each sector of the track: its track, head, number, and size.
.proc FormatTrack
    or byte [MotorsOn], $80
    mov al, $4A                         ; the DMA controller's mode
    call SetUpDma
    mov ah, $4D                         ; the controller's command
    jmps StartOperation

    ; The sectors' size, their number, the gap between them, and the byte to fill them with.
    SendFormat:
    mov bx, 7
    call ReadTableByte
    mov bx, 9
    call ReadTableByte
    mov bx, 15
    call ReadTableByte
    mov bx, 17
    jmp StartOperation::SendLast
.endproc

;; Function 3.
.proc WriteSectors
    or byte [MotorsOn], $80
    mov al, $4A                         ; the DMA controller's mode
    call SetUpDma
    mov ah, $C5                         ; the controller's command
    ; Falls into <StartOperation>.
.endproc

;; Starts the motor, moves the head, gives the controller its command, and waits for the end.
;; In: AH = the command, CX = the track and the sector, DL = the drive, BP = where the caller's DX is, carry = set when
;;     <SetUpDma> failed
;; Out: <DisketteStatus>, AL = the number of sectors that were moved, if the controller gave its results
;; Also: RW_OPN (PCAT84)
.proc StartOperation
    jnc SelectDrive
    mov byte [DisketteStatus], ERROR_64K
    mov al, 0
    ret
    SelectDrive:
    push ax
    push cx
    mov cl, dl
    mov al, 1
    shl al, cl
    cli
    test [MotorsOn], al                 ; is its motor on?
    jz TurnOn
    cmp byte [MotorCount], $EC          ; on, but turned on about a second ago at most
    mov byte [MotorCount], $FF
    jb MotorOn                          ; it has its speed
    ;; Also: R13 (PCAT86)
    TurnOn:
    or [MotorsOn], al
    mov cl, 4
    and byte [MotorsOn], $CF            ; choose the drive too
    rol dl, cl
    or [MotorsOn], dl
    ror dl, cl
    sti
    mov al, [MotorsOn]
    and al, $3F
    rol al, cl
    or al, $0C                          ; with no reset, and interrupts and DMA on
    push dx
    mov dx, DisketteControl
    out dx, al
    pop dx
    clc
    mov ax, $90FD                       ; another task may run meanwhile, and does the waiting then
    int $15
    jc MotorOn
    mov bx, 20                          ; the time for the motor to start, in eighths of a second
    call ReadTableByte
    or ah, ah
    NextWait:
    jz MotorOn
    sub cx, cx
    Wait1:
    loop Wait1
    mov cx, $6D06
    ;; Also: R18 (PCAT86)
    Wait2:
    loop Wait2
    dec ah
    jnz NextWait
    MotorOn:
    sti
    pop cx
    call MoveHead
    pop ax
    mov bh, ah
    mov dh, 0
    jc Ended
    mov si, Ended-ROM_BASE              ; where <SendToDiskette> goes on after an error
    push si
    call SendToDiskette
    mov ah, [bp+1]                      ; the head, in bit 2, with the drive in bits 0 and 1
    shl ah, 1
    shl ah, 1
    and ah, 4
    or ah, dl
    call SendToDiskette
    cmp bh, $4D                         ; a format?
    jne SendSector
    jmp FormatTrack::SendFormat

    ; The track, the head, the sector, the size, and the track's last sector.
    SendSector:
    mov ah, ch
    call SendToDiskette
    mov ah, [bp+1]
    call SendToDiskette
    mov ah, cl
    call SendToDiskette
    mov bx, 7
    call ReadTableByte
    mov bx, 9
    call ReadTableByte

    ; The gap for 250,000, 300,000 and 500,000 bits a second.
    mov bx, [bp+0]
    xor bh, bh
    mov ah, [bx+DriveStates]
    test ah, MEDIUM_KNOWN
    jz HaveMedium
    and ah, 7
    sub ah, 3
    HaveMedium:
    and ah, 7
    cmp ah, 0
    jne Not360K
    mov ah, $2A
    jmps SendGap
    ;; Also: R16 (PCAT86)
    Not360K:
    cmp ah, 1
    jne Is1200K
    mov ah, $23
    jmps SendGap
    ;; Also: R17 (PCAT86)
    Is1200K:
    mov ah, $1B
    ;; Also: R15 (PCAT86)
    SendGap:
    call SendToDiskette
    mov bx, 13                          ; the data's length, for sectors of 128 bytes
    SendLast:
    call ReadTableByte
    pop si                              ; drops the address for an error
    call WaitForDiskette
    Ended:
    jc NoInterrupt
    call ReadResults
    jc Done
    cld
    mov si, ControllerStatus
    lodsb
    and al, $C0                         ; how the command ended
    jz Good
    cmp al, $40                         ; not by the controller's own fault
    jnz Other

    ; The second byte's bits, from the left: no sector after the last one, a wrong check, data that came too late, no
    ; such sector, write-protected, and no address mark.
    lodsb
    shl al, 1
    mov ah, ERROR_NO_SECTOR
    jc Failed
    shl al, 1
    shl al, 1
    mov ah, ERROR_CRC
    jc Failed
    shl al, 1
    mov ah, ERROR_DMA
    jc Failed
    shl al, 1
    shl al, 1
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
    call CountSectors
    Done:
    ret
    NoInterrupt:
    call ReadResults
    ret
    Good:
    call CountSectors
    xor ah, ah
    ret
.endproc

;; Reads a byte of the table that <DisketteTableVector> points at: 0 and 1, the head's times; 2, how long the motor
;; stays on; 3, the sectors' size; 4, their number in a track; 5, the gap; 6, the data's length; 7, the gap for a
;; format; 8, the byte that fills it; 9, the time for the head to settle; 10, the time for the motor to start.
;; In: BX = twice the byte's number, and 1 more to send it to the diskette controller, BP = where the caller's DX is
;; Out: AH = the byte, BX = the byte's number
;; Also: GET_PARM (PCAT86)
.proc ReadTableByte
    push ds
    push si
    sub ax, ax
    mov ds, ax
    lds si, [DisketteTableVector]
    shr bx, 1                           ; the carry says whether to send it
    mov ah, [bx+si]
    pop si
    pop ds
    pushf

    ; The motor needs a second to write, in eighths, and five eighths to read.
    cmp bx, 10
    jne TryHead
    test byte [MotorsOn], $80
    jz Reading
    cmp ah, 8
    jae HaveByte
    mov ah, 8
    jmps HaveByte
    Reading:
    cmp ah, 5
    jae HaveByte
    mov ah, 5
    jmps HaveByte

    ; The head needs 20 milliseconds to write to a 360K drive or at its rate, and 15 otherwise.
    TryHead:
    cmp bx, 9
    jne HaveByte
    test byte [MotorsOn], $80
    jz HaveByte
    or ah, ah
    jnz HaveByte
    push dx
    push bx
    mov dx, [bp+0]
    xor bh, bh
    mov bl, dl
    mov ah, $0F
    mov al, [bx+DriveStates]
    pop bx
    pop dx
    and al, STATE_BITS
    jnz KnowsMedium
    Slow:
    mov ah, $14
    jmps HaveByte
    KnowsMedium:
    cmp al, 3
    je Slow
    HaveByte:
    popf
    jc SendToDiskette
    ret
.endproc

;; Sends a byte to the diskette controller. After a time out it doesn't return to its caller, but to the address that
;; the caller has on the stack.
;; In: AH = the byte
;; Out: carry = set after a time out, and <DisketteStatus> = <ERROR_TIME_OUT>
;; Keeps: BX, CX, DX
;; Also: NEC_OUTPUT (PCAT86)
.proc SendToDiskette
    push dx
    push cx
    push bx
    mov dx, DisketteState
    mov bl, 2
    ;; Also: R11 (PCAT86)
    WaitForInput:
    xor cx, cx
    Wait:
    in al, dx
    test al, $40                        ; does it want a byte?
    jz CanTake
    loop Wait
    dec bl
    jnz WaitForInput
    TimeOut:
    or byte [DisketteStatus], ERROR_TIME_OUT
    pop bx
    pop cx
    pop dx
    pop ax                              ; the caller's address
    stc
    ret
    ;; Also: R12 (PCAT86)
    CanTake:
    mov bl, 2
    WaitForReady:
    xor cx, cx
    NextLook:
    in al, dx
    test al, $80                        ; is it ready?
    jnz Ready
    loop NextLook
    dec bl
    jnz WaitForReady
    jmps TimeOut
    Ready:
    mov al, ah
    mov dl, $F5
    out dx, al
    pop bx
    pop cx
    pop dx
    ret
.endproc

;; Moves a drive's head to a track, by way of track 0 the first time.
;; In: DL = the drive, CH = the track
;; Out: carry = set when track 0 wasn't found, or when the controller didn't take the command; only <DisketteStatus>
;;     tells of an error at the seek's end
;; Keeps: CL
;;
;; CH stays too, unless the controller doesn't take the command for a drive that steps twice.
;; Also: SEEK (PCAT86)
.proc MoveHead
    mov al, 1
    push cx
    mov cl, dl
    rol al, cl
    pop cx
    test [DrivesAtHome], al
    jnz KnowsTrack
    or [DrivesAtHome], al
    mov ah, 7
    call SendToDiskette
    mov ah, dl
    call SendToDiskette
    call EndMove                        ; a drive of 80 tracks may need it twice
    jnc IsHome
    mov byte [DisketteStatus], 0
    mov ah, 7
    call SendToDiskette
    mov ah, dl
    call SendToDiskette
    call EndMove
    jc Done
    IsHome:
    test byte [DriveKinds], COMBINED_ADAPTER
    jz KnowsTrack
    xor bh, bh
    mov bl, dl
    mov byte [bx+DriveTracks], 0
    KnowsTrack:
    xor bh, bh
    mov bl, dl
    test byte [DriveKinds], COMBINED_ADAPTER
    jz HaveTrack
    test byte [bx+DriveStates], DOUBLE_STEP
    jz HaveTrack
    shl ch, 1                           ; two steps for each track
    ;; Also: R7 (PCAT86)
    HaveTrack:
    cmp ch, [bx+DriveTracks]
    je IsThere
    mov [bx+DriveTracks], ch
    mov ah, $0F
    call SendToDiskette
    mov ah, dl
    call SendToDiskette
    mov ah, ch
    call SendToDiskette
    call EndMove
    test byte [DriveKinds], COMBINED_ADAPTER
    jz Settle
    test byte [bx+DriveStates], DOUBLE_STEP
    jz Settle
    shr ch, 1                           ; the caller's track again
    ;; Also: RA (PCAT84)
    Settle:
    pushf
    mov bx, 18                          ; the time for the head to settle, in milliseconds
    call ReadTableByte
    push cx
    NextMillisecond:
    mov cx, 800
    or ah, ah
    jz Settled
    Wait:
    loop Wait
    dec ah
    jmps NextMillisecond
    Settled:
    pop cx
    popf
    ret
    IsThere:
    test byte [DriveKinds], COMBINED_ADAPTER
    jz Done
    test byte [bx+DriveStates], DOUBLE_STEP
    jz Done
    shr ch, 1                           ; the caller's track again
    ;; Also: RB (PCAT86)
    Done:
    ret
.endproc

;; Sets up the DMA controller for the sectors.
;; In: AL = the mode, as <DMA_DISKETTE_READ>, DH = the number of sectors, ES:BX = the memory
;; Out: carry = set when the memory crosses an address of whole 64K, which a DMA channel can't
;; Keeps: CX
;; Also: DMA_SETUP (PCAT86)
.proc SetUpDma
    push cx
    cli
    out DmaByteOrder, al                ; any value makes the next byte the low one
    jmps *+2
    out DmaMode, al
    mov ax, es
    mov cl, 4
    rol ax, cl
    mov ch, al
    and al, $F0
    add ax, bx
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
    and al, $0F
    out DmaPage2, al
    mov ah, dh                          ; the sectors
    sub al, al
    shr ax, 1                           ; times 256, and half of it, for 128 bytes
    push ax
    mov bx, 6
    call ReadTableByte
    mov cl, ah
    pop ax
    shl ax, cl                          ; the size: 0 for 128 bytes, 2 for 512
    dec ax
    push ax
    out DmaCount2, al
    jmps *+2
    mov al, ah
    out DmaCount2, al
    sti
    pop cx
    pop ax

    ; The last byte's address.
    add ax, cx
    pop cx
    mov al, 2                           ; turns channel 2 on
    out DmaMask, al
    ret
.endproc

;; Waits for the head to arrive, and asks the controller whether it did.
;; Out: carry = set after an error
;; Also: CHK_STAT_2 (PCAT86)
.proc EndMove
    call WaitForDiskette
    jc PopAndEnd
    mov ah, 8
    call SendToDiskette
    call ReadResults
    jc PopAndEnd
    mov al, [ControllerStatus]
    and al, $60
    cmp al, $60
    jz BadMove
    clc
    PopAndEnd:
    ret
    BadMove:
    or byte [DisketteStatus], ERROR_SEEK
    stc
    ret
.endproc

;; Waits up to about a second for the diskette's interrupt.
;; Out: carry = set after a time out
;; Also: WAIT_INT (PCAT86)
.proc WaitForDiskette
    sti
    push ax
    push bx
    push cx
    clc
    mov ax, $9001
    int $15
    jc TimeOut
    mov bl, 4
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
    pop cx
    pop bx
    pop ax
    ret
.endproc

;; Interrupt $0E: the diskette controller has ended a command.
;; Keeps: AX, DS
;; Also: DISK_INT_1 (PCAT86)
.proc DisketteInterrupt
    sti
    push ds
    push ax
    call SetDataSegment
    or byte [DrivesAtHome], DISKETTE_INTERRUPT
    mov al, $20
    out InterruptControl, al
    mov ax, $9101
    int $15
    pop ax
    pop ds
    iret
.endproc

;; Reads the diskette controller's results to <ControllerStatus>.
;; Out: carry = set after an error
;; Keeps: BX, CX, DX
;; Also: RESULTS (PCAT86)
.proc ReadResults
    cld
    mov di, ControllerStatus
    push cx
    push dx
    push bx
    mov bl, 7                           ; bytes at most
    ;; Also: R10 (PCAT86)
    NextByte:
    mov bh, 2
    WaitForReady:
    xor cx, cx
    mov dx, DisketteState
    Wait:
    in al, dx
    test al, $80
    jnz HasByte
    loop Wait
    dec bh
    jnz WaitForReady
    or byte [DisketteStatus], ERROR_TIME_OUT
    Failed:
    stc
    pop bx
    pop dx
    pop cx
    ret
    HasByte:
    in al, dx
    test al, $40                        ; for the program?
    jnz Ready
    ControllerError:
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Failed
    Ready:
    inc dx
    in al, dx
    mov [di], al
    inc di
    mov cx, 20
    Wait12:
    loop Wait12                         ; 12 microseconds at least
    dec dx
    in al, dx
    test al, $10                        ; it has no more
    jz End
    dec bl
    jnz NextByte
    jmps ControllerError
    End:
    pop bx
    pop dx
    pop cx
    ret
.endproc

;; Counts the sectors that were moved, by where the controller stopped.
;; In: CH = the track, CL = the first sector
;; Out: AL = the number
;; Also: NUM_TRANS (PCAT86)
.proc CountSectors
    mov al, [ControllerStatus+3]
    cmp al, ch                          ; it stopped on another track, so all to the end of this one
    mov al, [ControllerStatus+5]
    jz Subtract
    mov bx, 8
    call ReadTableByte
    mov al, ah
    inc al
    Subtract:
    sub al, cl
    ret
.endproc

;; The end of <DoDisketteFunction> when the diskette was changed: nothing is known of it, and the drive is made to
;; forget the change, which takes a step of its head.
;; In: BX = the drive, BP = where the caller's DX is, the stack = the registers that <DoDisketteFunction> saved
;; Also: J1F (PCAT84)
.proc ForgetDiskette
    mov byte [bx+DriveStates], STATE_START_1200K
    call ResetDiskettes
    mov dx, [bp+0]
    mov ch, 1
    call MoveHead
    mov dx, [bp+0]
    mov ch, 0
    call MoveHead
    mov byte [DisketteStatus], ERROR_CHANGED
    pop dx
    pop cx
    pop bx
    pop ax
    ret
.endproc

;; Reads the line that a drive has for a change of its diskette, with its motor on.
;; In: DL = the drive
;; Out: zero = clear when it was changed, BX = the drive
;; Also: READ_DSKCHNG (PCAT86)
.proc ReadChange
    xor bh, bh
    mov bl, dl
    mov al, 1
    and byte [MotorsOn], $CF            ; choose the drive
    mov cl, 4
    rol bl, cl
    or [MotorsOn], bl
    ror bl, cl
    mov cl, bl
    shl al, cl
    cli
    test [MotorsOn], al
    jnz IsOn
    or [MotorsOn], al
    mov byte [MotorCount], $FF
    ;; Also: R8 (PCAT86)
    IsOn:
    sti
    mov dx, DisketteControl
    mov al, [MotorsOn]
    and al, $3F
    mov cl, 4                           ; as <DisketteControl> wants it, with no reset, and interrupts and DMA on
    rol al, cl
    or al, $0C
    out dx, al
    mov dx, DisketteRate
    jmps *+2
    in al, dx
    test al, DISKETTE_CHANGED
    ret
.endproc

;; Function $16: sees whether the diskette was changed, which a drive with 40 tracks can't say, so that it always was.
;; Also: DISK_CHANGE (PCAT86)
.proc ReadChanged
    test byte [DriveKinds], COMBINED_ADAPTER
    jz ReadSettings
    xor bh, bh
    mov bl, dl
    mov al, [bx+DriveStates]
    and al, STATE_BITS
    cmp al, 3
    je Changed
    jb TryNone
    call ReadChange
    jz Done
    ;; Also: SETIT (PCAT86)
    Changed:
    mov byte [DisketteStatus], ERROR_CHANGED
    ;; Also: FINIS (PCAT86)
    Done:
    ret
    TryNone:
    mov al, [bx+DriveStates]            ; 0: nothing is known of the drive
    or al, al
    jnz Changed
    NoDrive:
    or byte [DisketteStatus], ERROR_TIME_OUT
    ret
    ReadSettings:
    mov al, CmosDiagnostics
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $C0                        ; the settings are bad
    jnz NoDrive
    mov al, CmosDiskettes
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or dl, dl
    jnz HaveNibble
    mov cl, 4                           ; the first drive's is in the high half
    ror al, cl
    HaveNibble:
    and al, $0F
    jz NoDrive
    jmps Changed
.endproc

;; Function $15.
;; Out: AL = 0 when there is no such drive, 1 for one that doesn't know that its diskette was changed, 2 for one that
;;     does
;; Also: DISK_TYPE (PCAT86)
.proc ReadDriveKind
    test byte [DriveKinds], COMBINED_ADAPTER
    jz OldAdapter
    xor bh, bh
    mov bl, dl
    mov ah, [bx+DriveStates]
    test ah, MEDIUM_KNOWN
    jz NotKnown
    and ah, STATE_BITS                  ; a 360K drive's known state is 3
    sub ah, 3
    jnz HasChange
    mov al, 1
    ret
    ;; Also: T5 (PCAT86)
    NotKnown:
    or ah, ah
    jz NoDrive
    and ah, STATE_BITS
    jz ReadSettings
    HasChange:
    mov al, 2
    ret
    ;; Also: TA (PCAT84)
    ReadSettings:
    mov al, CmosDiagnostics
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $C0
    jnz NoDrive
    mov al, CmosDiskettes
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or dl, dl
    jnz HaveNibble
    mov cl, 4                           ; the first drive's is in the high half
    ror al, cl
    ;; Also: TB (PCAT86)
    HaveNibble:
    and al, $0F
    cmp al, 3
    jb Done
    ;; Also: T1 (PCAT84)
    NoDrive:
    xor al, al
    ;; Also: TC (PCAT84)
    Done:
    ret
    ;; Also: T2 (PCAT84)
    OldAdapter:
    mov al, CmosDiagnostics
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $C0
    jnz NoDrive
    mov al, CmosDiskettes
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or dl, dl
    jnz HaveNibble2
    mov cl, 4                           ; the first drive's is in the high half
    ror al, cl
    ;; Also: T3 (PCAT84)
    HaveNibble2:
    and al, $0F
    cmp al, 2
    jb Done2
    xor al, al
    ;; Also: T6 (PCAT86)
    Done2:
    ret
.endproc

;; Function $17: says what diskette is to be formatted, and in what drive.
;; In: AL = 1 for 360K in a 360K drive, 2 for 360K in a 1.2 MB drive, 3 for 1.2 MB
;; Also: FORMAT_SET (PCAT86)
.proc SetFormatKind
    test byte [DriveKinds], COMBINED_ADAPTER
    jz Done
    xor bh, bh
    mov bl, dl
    dec al
    jnz TryChange
    mov byte [bx+DriveStates], STATE_360K
    ret
    ;; Also: S1 (PCAT86)
    TryChange:
    push ax
    call ReadChange
    jz SameDiskette
    mov byte [DisketteStatus], ERROR_CHANGED
    mov dx, [bp+0]                      ; a step makes the drive forget the change
    mov ch, 1
    call MoveHead
    mov dx, [bp+0]
    mov ch, 0
    call MoveHead
    mov dx, [bp+0]
    call ReadChange
    jz SameDiskette                     ; it still says so when no diskette is in it
    pop ax
    mov byte [DisketteStatus], ERROR_TIME_OUT
    mov bx, [bp+0]
    xor bh, bh
    mov byte [bx+DriveStates], STATE_START_1200K
    ret
    ;; Also: S3 (PCAT86)
    SameDiskette:
    pop ax
    dec al
    jnz Try1200K
    mov byte [bx+DriveStates], STATE_360K_IN_1200K
    ret
    ;; Also: S2 (PCAT86)
    Try1200K:
    dec al
    jnz Refuse
    mov byte [bx+DriveStates], STATE_1200K
    ret
    ;; Also: SE (PCAT84)
    Refuse:
    mov byte [DisketteStatus], ERROR_COMMAND
    Done:
    ret
.endproc

;; Finds out what the two diskette drives are, for the startup. Moves the head to <STOP_TRACK>, which a drive with 40
;; tracks doesn't reach, and back to <SLOW_TRACK>, and then a track at a time. It is at home too early if it had fewer.
;; Keeps: all
;; Also: DSKETTE_SETUP (PCAT86)
.proc SetUpDiskettes
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    push ds
    push bp
    call SetDataSegment
    mov bx, 0
    mov word [bx+DriveStates], 0
    mov word [bx+DriveStates++2], 0
    mov byte [LastDataRate], 0
    mov byte [DrivesAtHome], 0
    mov byte [MotorCount], 0
    mov byte [MotorsOn], 0
    ;; Also: SUP0 (PCAT86)
    TryDrive:
    push bx
    mov al, 1
    and byte [MotorsOn], $CF            ; choose the drive
    mov cl, 4
    rol bl, cl
    or [MotorsOn], bl
    ror bl, cl
    mov cl, bl
    shl al, cl
    cli
    test [MotorsOn], al
    jnz IsOn
    or [MotorsOn], al
    mov byte [MotorCount], $FF
    ;; Also: SUP2 (PCAT84)
    IsOn:
    sti
    mov dx, DisketteControl
    mov al, [MotorsOn]
    and al, $3F
    mov cl, 4                           ; as <DisketteControl> wants it, with no reset, and interrupts and DMA on
    rol al, cl
    or al, $0C
    out dx, al
    mov dx, bx
    mov ch, STOP_TRACK
    call MoveHead
    pop dx
    push dx
    mov ch, SLOW_TRACK
    call MoveHead
    mov ch, SLOW_TRACK
    xor si, si
    ;; Also: SUP3 (PCAT84)
    NextTrack:
    dec ch
    pop dx
    push dx
    push si
    call MoveHead
    mov ah, 4
    call AskDriveState
    call ReadResults
    pop si
    inc si
    test byte [ControllerStatus], DRIVE_AT_HOME
    jnz IsHome
    cmp si, 11
    jb NextTrack                        ; not home after all of them: no drive
    pop bx
    jmps NextDrive
    ;; Also: SUP4 (PCAT84)
    IsHome:
    pop bx
    cmp si, 10
    mov byte [bx+DriveStates], STATE_START_1200K
    jae NextDrive
    mov byte [bx+DriveStates], STATE_360K
    ;; Also: NXT_DRV (PCAT86)
    NextDrive:
    inc bx
    cmp bx, 2
    je Done
    jmp TryDrive
    ;; Also: SUP1 (PCAT84)
    Done:
    pop bp
    pop ds
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
.endproc

;; Asks the diskette controller for a drive's state.
;; In: AH = the command, 4, DL = the drive
;; Also: SUP5 (PCAT84)
.proc AskDriveState
    call SendToDiskette
    mov ah, dl
    call SendToDiskette
    ret
.endproc
