; retrocore: style=strict

;; The diskette drives' services and their interrupt.

;; Interrupt $13: the diskette drives' services. A drive's motor may still be starting when a read fails, so a caller
;; should reset and try again, up to three times.
;; In: AH = 0 to reset the controller, 1 to read the status, 2 to read sectors, 3 to write them, 4 to verify them, 5 to
;;     format a track; for functions 2 to 5: DL = the drive, 0 to 3, DH = the head, CH = the track, CL = the first
;;     sector, AL = the number of sectors, ES:BX = the memory, and for function 5 the track, the head, the sector and
;;     its size for each sector on the track, a byte each
;; Out: AH = <DisketteStatus>, carry = set when that is not 0, AL = the number of sectors that were moved, when the
;;     controller got to the operation's end, or the status for function 1
;; Keeps: BX, CX, DX, SI, DI, BP, DS
;; Also: DISKETTE_IO (PCTR83)
.proc DisketteServices
    sti
    push bx
    push cx
    push ds
    push si
    push di
    push bp
    push dx
    mov bp, sp                          ; <StartOperation> gets the head from here
.if VERSION = 3
    call SetDataSegment
.else
    mov si, BIOS_DATA
    mov ds, si
.endif
    call DoFunction

    ; The motors go off after the time in <DisketteTable>.
    mov bx, 4
    call ReadTable
    mov [MotorCount], ah
    mov ah, [DisketteStatus]

    ; Carry = set for an error. The flags that the interrupt saved are dropped, so that the caller sees it.
    cmp ah, 1
    cmc
    pop dx
    pop bp
    pop di
    pop si
    pop ds
    pop cx
    pop bx
    retf 2
.endproc

;; Does a function of <DisketteServices>.
;; In: AH = the function, AL = the number of sectors, CX = the track and the sector, DL = the drive, ES:BX = the memory,
;;     BP = where DX is on the stack
;; Out: DisketteStatus = how it went, AL = the number of sectors that were moved, when the controller got to the end
;; Also: J1 (PCTR83)
.proc DoFunction
    mov dh, al
    and byte [MotorsOn], $7F            ; not writing
    or ah, ah
    jz ResetController
    dec ah
    jz ReadDisketteStatus
    mov byte [DisketteStatus], 0
    cmp dl, 4
    jae BadFunction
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
    BadFunction:
    mov byte [DisketteStatus], ERROR_COMMAND
    ret
.endproc

;; Resets the diskette controller, and gives it the step rate and the head's times of <DisketteTable>.
;; Also: DISK_RESET (PCTR83)
.proc ResetController
    mov dx, DisketteControl
    cli

    ; The register takes the motors in bits 4 to 7, and the number of the drive whose motor is on.
    mov al, [MotorsOn]
    mov cl, 4
    shl al, cl
    test al, $20
    jnz DriveOne
    test al, $40
    jnz DriveTwo
    test al, $80
    jz Reset
    inc al
    DriveTwo:
    inc al
    DriveOne:
    inc al
    Reset:
    or al, 8
    out dx, al                          ; bit 2 = 0: reset
    mov byte [DrivesAtHome], 0
    mov byte [DisketteStatus], 0        ; no error, and no drive's head is known to be at track 0
    or al, 4
    out dx, al
    sti
    call CheckMove
    mov al, [ControllerStatus]
    cmp al, $C0                         ; what it says of drive 0 after a reset
    jz Specify
    or byte [DisketteStatus], ERROR_CONTROLLER
.if VERSION = 3
    ret
.else
    jmps Done
.endif
    Specify:
    mov ah, 3                           ; SPECIFY
    call SendByte
    mov bx, 1                           ; byte 0
    call ReadTable
    mov bx, 3                           ; byte 1
    call ReadTable
    Done:
    ret
.endproc

;; Out: AL = <DisketteStatus>
;; Also: DISK_STATUS (PCTR83)
.proc ReadDisketteStatus
    mov al, [DisketteStatus]
    ret
.endproc

;; In: ES:BX = where the sectors go, DH = how many
;; Also: DISK_READ (PCTR83)
.proc ReadSectors
    mov al, $46
    StartRead:
    call SetUpDma
.if VERSION = 3
    mov ah, $E6                         ; READ DATA: both heads, double density, and no deleted data
.else
    mov ah, $66
.endif
    jmps StartOperation
.endproc

;; Reads sectors, and leaves the bytes out.
;; In: ES:BX = any memory that doesn't cross a boundary of 64K, DH = how many
;; Also: DISK_VERF (PCTR83)
.proc VerifySectors
    mov al, $42
    jmps ReadSectors::StartRead
.endproc

;; In: ES:BX = four bytes for each sector on the track, DH = how many bytes to move, in the size of a sector
;; Also: DISK_FORMAT (PCTR83)
.proc FormatTrack
    or byte [MotorsOn], $80
    mov al, $4A
    call SetUpDma
    mov ah, $4D                         ; FORMAT A TRACK
    jmps StartOperation

    ; Bytes 3, 4, 7 and 8 of the table: the sectors' size, how many, the gap, and the byte to fill them with.
    SendFormat:
    mov bx, 7
    call ReadTable
    mov bx, 9
    call ReadTable
    mov bx, 15
    call ReadTable
    mov bx, 17
    jmp StartOperation::SendLast
.endproc

;; In: ES:BX = the sectors, DH = how many
;; Also: DISK_WRITE (PCTR83)
.proc WriteSectors
    or byte [MotorsOn], $80
    mov al, $4A
    call SetUpDma

    ; The command, for <StartOperation>, which comes next.
.if VERSION = 3
    mov ah, $C5                         ; WRITE DATA
.else
    mov ah, $45
.endif
.endproc

;; Starts the motor, moves the head, gives the controller its command, and waits for the end.
;; In: AH = the command, CX = the track and the sector, DL = the drive, BP = where DX is on the stack, carry = set when
;;     <SetUpDma> failed
;; Out: DisketteStatus = how it went, AL = the number of sectors that were moved, when the controller got to the end
;; Also: RW_OPN (PCTR83)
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
    mov byte [MotorCount], $FF          ; the timer keeps the motors on
    test [$003F], al
    jnz MoveHead

    ; Only this drive's motor is on.
    and byte [MotorsOn], $F0
    or [MotorsOn], al
    sti
    mov al, $10
    shl al, cl
    or al, dl
    or al, $0C                          ; interrupts and DMA on, and no reset
    push dx
    mov dx, DisketteControl
    out dx, al
    pop dx

    ; A read tries at once. A write waits for the motor, byte 10 of the table, by about a quarter second for each 1.
    test byte [MotorsOn], $80
    jz MoveHead
    mov bx, 20
    call ReadTable
    or ah, ah
    NextWait:
    jz MoveHead
    sub cx, cx
    Wait:
    loop Wait
    dec ah
    jmps NextWait
    MoveHead:
    sti
    pop cx                              ; the track
    call MoveToTrack
    pop ax
    mov bh, ah
    mov dh, 0
    jc Ended

    ; If the controller doesn't take a byte, <SendByte> returns to <Ended> with the carry set.
    mov si, Ended-ROM_BASE
    nop
    push si
    call SendByte
    mov ah, [bp+1]                      ; the head
    shl ah, 1
    shl ah, 1
    and ah, 4
    or ah, dl
    call SendByte
    cmp bh, $4D
    jne SendSector
    jmp FormatTrack::SendFormat

    ; The track, the head and the sector, and bytes 3 to 6 of the table.
    SendSector:
    mov ah, ch
    call SendByte
    mov ah, [bp+1]
    call SendByte
    mov ah, cl
    call SendByte
    mov bx, 7
    call ReadTable
    mov bx, 9
    call ReadTable
    mov bx, 11
    call ReadTable
    mov bx, 13
    SendLast:
    call ReadTable
    pop si                              ; <Ended>'s address
    call WaitForInterrupt
    Ended:
    jc Failed
    call ReadResults
    jc Done
    cld
    mov si, ControllerStatus
    lodsb

    ; The controller's first byte: bits 6 and 7 are how it ended. The bits of the second one give the error.
    and al, $C0
    jz Good
    cmp al, $40
    jnz ControllerError
    lodsb
    shl al, 1                           ; bit 7: it went past the last sector
    mov ah, ERROR_NO_SECTOR
    jc HaveError
    shl al, 1                           ; bit 5: the data's check is wrong
    shl al, 1
    mov ah, ERROR_CRC
    jc HaveError
    shl al, 1                           ; bit 4: the DMA was too late
    mov ah, ERROR_DMA
    jc HaveError
    shl al, 1                           ; bit 2: no such sector
    shl al, 1
    mov ah, ERROR_NO_SECTOR
    jc HaveError
    shl al, 1                           ; bit 1: the diskette is write protected
    mov ah, ERROR_WRITE_PROTECT
    jc HaveError
    shl al, 1                           ; bit 0: no address mark
    mov ah, ERROR_NO_MARK
    jc HaveError
    ControllerError:
    mov ah, ERROR_CONTROLLER
    HaveError:
    or [DisketteStatus], ah
    call CountSectors
    Done:
    ret
    Failed:
    call ReadResults
    ret
    Good:
    call CountSectors
    xor ah, ah
    ret
.endproc

;; Gives the diskette controller a byte. After a time out it returns to its caller's caller.
;; In: AH = the byte
;; Out: carry = clear when the controller took it, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: NEC_OUTPUT (PCTR83)
.proc SendByte
    push dx
    push cx
    mov dx, DisketteState
    xor cx, cx
    WaitForDirection:
    in al, dx
    test al, $40                        ; has it a byte to give?
    jz CanTake
    loop WaitForDirection
    TimeOut:
    or byte [DisketteStatus], ERROR_TIME_OUT
    pop cx
    pop dx
    pop ax                              ; the return address
    stc
    ret
    CanTake:
    xor cx, cx
    WaitForReady:
    in al, dx
    test al, $80
    jnz Ready
    loop WaitForReady
    jmps TimeOut
    Ready:
    mov al, ah
.if VERSION = 3
    mov dl, $F5
.else
    mov dx, DisketteData
.endif
    out dx, al
    pop cx
    pop dx
    ret
.endproc

;; Reads a byte of the diskette table that <DisketteTableVector> has.
;; In: BX = twice the byte's place in the table, and 1 more to give the byte to the controller as well
;; Out: AH = the byte
;; Keeps: CX, DX, DS
;; Also: GET_PARM (PCTR83)
.proc ReadTable
    push ds
    sub ax, ax
    mov ds, ax
    lds si, [DisketteTableVector]
    shr bx, 1
    mov ah, [bx+si]
    pop ds
    jc SendByte
    ret
.endproc

;; Moves a drive's head to a track, after a move to track 0 if there was none since the last reset.
;; In: DL = the drive, CH = the track
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: CX, DX
;; Also: SEEK (PCTR83)
.proc MoveToTrack
    mov al, 1
    push cx
    mov cl, dl
    rol al, cl
    pop cx
    test [$003E], al
    jnz Seek
    or [DrivesAtHome], al
    mov ah, 7                           ; RECALIBRATE
    call SendByte
    mov ah, dl
    call SendByte
    call CheckMove
    jc Done
    Seek:
    mov ah, $0F                         ; SEEK
    call SendByte
    mov ah, dl
    call SendByte
    mov ah, ch
    call SendByte
    call CheckMove
    pushf

    ; Byte 9 of the table is how long the head takes to come to rest. Each 1 takes 2 milliseconds here.
    mov bx, 18
    call ReadTable
    push cx
    NextWait:
    mov cx, 550
    or ah, ah
    jz Settled
    Wait:
    loop Wait
    dec ah
    jmps NextWait
    Settled:
    pop cx
    popf
    Done:
    ret
.endproc

;; Sets channel 2 of the DMA controller up.
;; In: AL = <DMA_DISKETTE_READ> or one of those after it, ES:BX = the memory, DH = the number of sectors
;; Out: carry = set when the memory crosses a boundary of 64K, AL = 2
;; Keeps: CX, DX
;; Also: DMA_SETUP (PCTR83)
.proc SetUpDma
    push cx
.if VERSION = 3
    cli                                 ; nothing may come between the two halves of a count
    out DmaByteOrder, al
    push ax                             ; time for the DMA controller
    pop ax
.else
    out DmaByteOrder, al
.endif
    out DmaMode, al

    ; The 20 bits of the address: the high four are the page.
    mov ax, es
    mov cl, 4
    rol ax, cl
    mov ch, al
    and al, $F0
    add ax, bx
    jnc HavePage
    inc ch
    HavePage:
    push ax
    out DmaAddress2, al
    mov al, ah
    out DmaAddress2, al
    mov al, ch
    and al, $0F
    out DmaPage2, al

    ; The count, less 1: 128 bytes a sector, times 2 for each 1 of byte 3 of the table.
    mov ah, dh
    sub al, al
    shr ax, 1
    push ax
    mov bx, 6
    call ReadTable
    mov cl, ah
    pop ax
    shl ax, cl
    dec ax
    push ax
    out DmaCount2, al
    mov al, ah
    out DmaCount2, al
.if VERSION = 3
    sti
.endif
    pop cx
    pop ax
    add ax, cx                          ; past the end of the 64K?
    pop cx
    mov al, 2                           ; channel 2 on
    out DmaMask, al
    ret
.endproc

;; Waits for the interrupt after a reset or a move of the head, and asks the controller how it went.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Also: CHK_STAT_2 (PCTR83)
.proc CheckMove
    call WaitForInterrupt
    jc Done
    mov ah, 8                           ; SENSE INTERRUPT STATUS
    call SendByte
    call ReadResults
    jc Done
    mov al, [ControllerStatus]
    and al, $60                         ; a seek that ended badly
    cmp al, $60
    jz SeekError
    clc
    Done:
    ret
    SeekError:
    or byte [DisketteStatus], ERROR_SEEK
    stc
    ret
.endproc

;; Waits about a second for the diskette's interrupt.
;; Out: carry = set after a time out, DisketteStatus = the errors so far
;; Keeps: AX, BX, CX
;; Also: WAIT_INT (PCTR83)
.proc WaitForInterrupt
    sti
    push bx
    push cx
    mov bl, 2
    xor cx, cx
    Wait:
    test byte [DrivesAtHome], DISKETTE_INTERRUPT
    jnz Done
    loop Wait
    dec bl
    jnz Wait
    or byte [DisketteStatus], ERROR_TIME_OUT
    stc
    Done:
    pushf
    and byte [DrivesAtHome], <(~DISKETTE_INTERRUPT)
    popf
    pop cx
    pop bx
    ret
.endproc

;; Interrupt $0E: the diskette controller is done.
;; Keeps: AX, DS
;; Also: DISK_INT (PCTR83)
.proc DisketteInterrupt
    sti
    push ds
    push ax
.if VERSION = 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    or byte [DrivesAtHome], DISKETTE_INTERRUPT
    mov al, $20
    out InterruptControl, al
    pop ax
    pop ds
    iret
.endproc

;; Reads what the diskette controller has to say into <ControllerStatus>.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: RESULTS (PCTR83)
.proc ReadResults
    cld
    mov di, ControllerStatus
    push cx
    push dx
    push bx
    mov bl, 7
    NextByte:
    xor cx, cx
    mov dx, DisketteState
    WaitForReady:
    in al, dx
    test al, $80
    jnz HasByte
    loop WaitForReady
    or byte [DisketteStatus], ERROR_TIME_OUT
    Failed:
    stc
    pop bx
    pop dx
    pop cx
    ret
    HasByte:
    in al, dx
    test al, $40
    jnz ReadByte
    ControllerError:
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Failed
    ReadByte:
    inc dx
    in al, dx
    mov [di], al
    inc di
    mov cx, 10                          ; the controller needs 12 microseconds
    Wait:
    loop Wait
    dec dx
    in al, dx
    test al, $10                        ; busy still?
    jz Done
    dec bl
    jnz NextByte
    jmps ControllerError
    Done:
    pop bx
    pop dx
    pop cx
    ret
.endproc

;; Works out how many sectors were moved, from where the controller stopped.
;; In: CH = the track, CL = the first sector
;; Out: AL = how many
;; Keeps: CX, DX
;; Also: NUM_TRANS (PCTR83)
.proc CountSectors
    mov al, [ControllerStatus+3]
    cmp al, ch
    mov al, [ControllerStatus+5]
    jz HaveSector                       ; MOV left the flags of the comparison
    mov bx, 8                           ; it went on to the next track, so all to the end were moved
    call ReadTable
    mov al, ah
    inc al
    HaveSector:
    sub al, cl
    ret
.if VERSION = 3
    .res $FEFC7-*, $FF
.endif
.endproc

;; The table for the diskette drives, which <DisketteTableVector> has unless a program changes it.
;; Also: DISK_BASE (PCTR83)
DisketteTable:
    .byte %11001111
    .byte 2
    .byte 37
    .byte 2
    .byte 8
    .byte $2A
    .byte $FF
    .byte $50
    .byte $F6
    .byte 25
    .byte 4
