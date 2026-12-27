; retrocore: style=strict

;; The diskette drives' services and their interrupt. The PCjr has no DMA: the processor moves each byte itself, with
;; all other interrupts off.

;; Gives the diskette controller a byte. After a time out it returns to its caller's caller.
;; In: AH = the byte
;; Out: carry = clear when the controller took it, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: NEC_OUTPUT (PCJR83)
.proc SendByte
    push dx
    push cx
    mov dx, DisketteState
    xor cx, cx
    WaitForDirection:
    in al, dx
    test al, DISKETTE_HAS_BYTE
    jz CanTake
    loop WaitForDirection
    TimeOut:
    or byte [DisketteStatus], ERROR_TIME_OUT
    pop cx
    pop dx
    pop ax
    stc
    ret
    CanTake:
    xor cx, cx
    WaitForReady:
    in al, dx
    test al, DISKETTE_READY
    jnz Ready
    loop WaitForReady
    jmps TimeOut
    Ready:
    mov al, ah
    inc dx
    out dx, al
    pop cx
    pop dx
    ret
.endproc

;; Reads a byte of the diskette table that <DisketteTableVector> has. The byte with the head's time gets its bit for no
;; DMA, and the motor's time is half a second or more, whatever the table has.
;; In: BL = twice the byte's place in the table, and 1 more to give the byte to the controller as well
;; Out: AH = the byte
;; Keeps: CX, DX, DS, SI
;; Also: GET_PARM (PCJR83)
.proc ReadTable
    push ds
    push si
    sub ax, ax
    xor bh, bh
    mov ds, ax
    lds si, [DisketteTableVector]
    shr bx, 1
    pushf                               ; carry: give the byte to the controller
    mov ah, [bx+si]

    ; The second byte's bit 0 tells the controller that there is no DMA.
    cmp bx, 1
    jnz CheckMotorTime
    or ah, 1
    jmps HaveByte
    CheckMotorTime:
    cmp bx, 10
    jne HaveByte
    cmp ah, 4
    jge HaveByte
    mov ah, 4
    HaveByte:
    popf
    pop si
    pop ds
    jc SendByte
    ret
.endproc

;; Makes a caller's memory address one whose offset is less than 16, so that a move doesn't run out of the segment.
;; In: ES = the segment, BP = the registers that <DisketteServices> saved, with the offset
;; Out: ES = the segment, BX = the offset, SI = the same, DI = the same
;; Keeps: AX, CX, DX, DS
;; Also: BOUND_SETUP (PCJR83)
.proc SetUpBuffer
    push cx
    mov bx, [bp+12]
    push bx
    mov cl, 4
    shr bx, cl
    mov cx, es
    add cx, bx
    mov es, cx
    pop bx
    and bx, $000F
    mov si, bx
    mov di, bx
    pop cx
    ret
.endproc

;; Moves a drive's head to a track. The first time since a reset it moves to track 0 before, unless <DriveTracks> says
;; that the head is there.
;; In: DL = the drive, CH = the track
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX, SI
;; Also: SEEK (PCJR83)
.proc MoveToTrack
    push si
    push bx
    push cx
    mov si, DriveTracks                 ; each drive's track, a byte
    mov al, 1
    mov cl, dl
    and cx, $00FF
    add si, cx
    rol al, cl
    pop cx

    ; <SendByte> drops the address of its caller after a time out, and returns to this one.
    mov bx, Done-ROM_BASE
    push bx
    test [DrivesAtHome], al
    jnz Seek
    or [DrivesAtHome], al
    cmp byte [si], 0                    ; it can't be anywhere else, then
    jz Seek
    mov ah, 7
    call SendByte
    mov ah, dl
    call SendByte
    call CheckMove
    jc Failed
    mov byte [si], 0
    Seek:
    mov al, [si]
    sub al, ch
    jz Leave
    mov ah, $0F
    call SendByte
    mov ah, dl
    call SendByte
    mov ah, ch
    call SendByte

    ; The head needs its time to settle even after an error.
    call CheckMove
    pushf
    push cx
    mov bl, 18
    call ReadTable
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
    jc Failed
    mov [si], ch
    Leave:
    pop bx
    Done:
    pop bx
    pop si
    ret
    Failed:
    mov byte [si], $FF                  ; any track but this, so that the head moves next time
    pop bx
    jmps Done
.endproc

;; Asks the controller, until it has an answer, how a move of the head went. A time out of <SendByte> takes the
;; address that is pushed for it here from the stack. If no other follows, a later end returns to the end of
;; <MoveToTrack> instead, with BX and SI changed. A second one returns to the SI that was saved, which is no code's
;; address.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, SI
;; Also: CHK_STAT_2 (PCJR83)
.proc CheckMove
    push bx
    push si
    xor bx, bx                          ; up to 65,536 times
    mov si, TryAgain-ROM_BASE           ; where <SendByte> returns to after a time out
    push si
    NextTry:
    mov ah, 8
    call SendByte
    call ReadResults
    jc Done
    mov al, [ControllerStatus]
    test al, MOVE_ENDED
    jnz MoveEnded
    TryAgain:
    dec bx
    jnz NextTry
    or byte [DisketteStatus], ERROR_TIME_OUT
    Failed:
    stc
    Done:
    pop si                              ; <TryAgain>'s address
    pop si
    pop bx
    ret
    MoveEnded:
    and al, $C0
    jz Done
    or byte [DisketteStatus], ERROR_SEEK
    jmps Failed
.endproc

;; Reads what the diskette controller has to say into <ControllerStatus>.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: RESULTS (PCJR83)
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
    Done:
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
    mov cx, 10
    Wait:
    loop Wait
    dec dx
    in al, dx
    test al, $10
    jz Done
    dec bl
    jnz NextByte
    jmps ControllerError
.endproc

;; Works out how many sectors were moved, from where the controller stopped.
;; In: BP = the registers that <DisketteServices> saved
;; Out: AL = how many, which its caller gets too
;; Keeps: CX, DX
;; Also: NUM_TRANS (PCJR83)
.proc CountSectors
    ; On another track the controller got to the end of this one.
    mov al, [ControllerStatus+3]
    cmp al, [bp+11]
    mov al, [ControllerStatus+5]
    jz HaveSector
    mov bl, 8
    call ReadTable
    mov al, ah
    HaveSector:
    inc al
    sub al, [bp+10]
    mov [bp+14], al
    ret
.endproc

;; Saves the interrupt controller's mask, lets the diskette's interrupt through alone, and gets the memory's address.
;; In: ES = the segment, BP = the registers that <DisketteServices> saved
;; Out: ES = the segment, SI = the offset, DI = the same, BX = the same
;; Keeps: AX, CX, DX, DS
;; Also: DISABLE (PCJR83)
.proc StartTransfer
    push ax
    in al, InterruptMask
    mov [bp+16], ax

    ; The watchdog on the diskette adapter interrupts when a transfer doesn't end.
    mov al, $BF
    out InterruptMask, al
    call SetUpBuffer
    pop ax
    ret
.endproc

;; Puts timer 1 back to the keyboard's work, and lets the interrupts through again.
;; In: BP = the registers that <DisketteServices> saved
;; Out: AL = 1 when a key was pressed meanwhile, which is lost, else 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS
;; Also: ENABLE (PCJR83)
.proc EndTransfer
    push dx
    mov al, %01110110
    out TimerControl, al
    push ax
    pop ax
    mov al, $FF
    out Timer1, al
    push ax
    pop ax
    out Timer1, al
    mov es, [bp+16]                     ; the mask, not a segment; no one uses ES before the end
    in al, BoardStatus
    and al, 1
    push ax
    in al, NmiMask                      ; forgets the key
    mov al, $80
    out NmiMask, al
    mov ax, [bp+16]
    out InterruptMask, al
    pop ax
    pop dx
    sti
    ret
.endproc

;; Waits while timer 0 is about to end its count, as its tick may come between the reading of timer 1 and the masking of
;; interrupts.
;; Out: AX = its count
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: CLOCK_WAIT (PCJR83)
.proc WaitForSafeTime
    xor al, al                          ; holds counter 0
    out TimerControl, al
    push ax
    pop ax
    in al, Timer0
    xchg al, ah
    in al, Timer0
    xchg al, ah
    cmp ax, SAFE_COUNT
    jc WaitForSafeTime
    ret
.endproc

;; In: BP = the registers that <DisketteServices> saved, with the drive first
;; Out: AL = the drive's bit, for drives 0 to 2
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GET_DRIVE (PCJR83)
.proc FindDriveBit
    push cx
    mov cl, [bp+0]
    mov al, 1
    shl al, cl
    and al, 7
    pop cx
    ret
.endproc

;; Checks a ROM, by its sum below $D0000 and by its cyclic check in a cartridge, and calls its first instruction, which
;; is after its two marks and its length. The errors are $25xx, where xx is the high byte of its segment.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCJR83)
.proc StartRom
    sub si, si
    sub al, al
    mov ah, [bx+2]                      ; the length in units of 512 bytes
    shl ax, 1
    push ax
    cmp dx, $D000
    pushf
    mov cl, 4
    shr ax, cl                          ; segments
    add dx, ax
    popf
    pop cx
    push dx
    jl CheckSum
    call CheckCartridge
    jz Good
    jmps Bad
    ;; Also: ROM_1 (PCJR83)
    CheckSum:
    call RomSum
    jz Good
    ;; Also: ROM_2 (PCJR83)
    Bad:
    mov dx, $1626                       ; row 22, column 38
    mov ah, 2
    mov bh, 7
    int $10
    mov dx, ds
    mov al, dh
    call PrintByte
    mov bl, dh
    mov bh, $25
    cmp dh, $D0
    mov si, CartridgeErrorLetter-ROM_BASE
    jge ShowBad
    mov si, RomErrorLetter-ROM_BASE
    ;; Also: ROM_CHECK_0 (PCJR83)
    ShowBad:
    call ShowError
    jmps Done
    ;; Also: ROM_CHECK_1 (PCJR83)
    Good:
    mov ax, TEST_DATA
    mov es, ax
    es
    mov word [RomEntry], 3
    es
    mov [RomEntrySegment], ds
    es
    callf [RomEntry]
    ;; Also: ROM_CHECK_END (PCJR83)
    Done:
    pop dx
    ret
    .res $FEC59-*
.endproc

;; Interrupt $13: the diskette drives' services. A drive's motor may still be starting when a read fails, so a caller
;; should reset and try again, up to three times.
;; In: AH = 0 to reset the controller, 1 to read the status, 2 to read sectors, 3 to write them, 4 to verify them, 5 to
;; format a track; for functions 2 to 5: DL = the drive, 0 to 2, DH = the head, CH = the track, CL = the first sector,
;; AL = the number of sectors, ES:BX = the memory, and for function 5 the track, the head, the sector and its size for
;; each sector on the track, a byte each
;; Out: AH = <DisketteStatus>, carry = set when that is not 0, AL = the number of sectors that were moved, or as it was
;; when the drive didn't get to them, or the status for function 1
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: DISKETTE_IO (PCJR83)
.proc DisketteServices
    sti
    push es
    push ax                             ; for timer 1's count
    push ax                             ; for the interrupt controller's mask
    push ax
    push bx
    push cx
    push ds
    push si
    push di
    push bp
    push dx

    ; From here BP points to the drive, the head, BP, DI, SI, DS, the sector, the track, BX, the number of sectors, the
    ; function, the mask, the count and ES.
    mov bp, sp
    call SetDataSegment
    call DoFunction

    ; The motors go off after the time in <DisketteTable>.
    mov bl, 4
    call ReadTable
    mov [MotorCount], ah
    mov ah, [DisketteStatus]
    mov [bp+15], ah
    pop dx
    pop bp
    pop di
    pop si
    pop ds
    pop cx
    pop bx
    pop ax
    add sp, 4
    pop es

    ; Carry is set for an error. The flags that the interrupt saved are dropped, so that the caller sees it.
    cmp ah, 1
    cmc
    retf 2
.endproc

;; Does a function of <DisketteServices>.
;; In: AH = the function, AL = the number of sectors, CX = the track and the sector, DL = the drive, ES:BX = the memory,
;; BP = the registers that <DisketteServices> saved
;; Out: DisketteStatus = how it went
;; Also: J1 (PCJR83)
.proc DoFunction
    mov dh, al
    and byte [MotorsOn], $7F
    or ah, ah
    jz ResetController
    dec ah
    jz ReadDisketteStatus
    mov byte [DisketteStatus], 0
    cmp dl, 2
    ja BadFunction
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
;; Also: DISK_RESET (PCJR83)
.proc ResetController
    mov dx, DisketteControl
    cli
    mov al, [MotorsOn]
    and al, 7                           ; the motors stay as they are
    out dx, al
    mov byte [DrivesAtHome], 0
    mov byte [DisketteStatus], 0
    or al, DISKETTE_NO_RESET
    out dx, al
    sti
    mov si, SendFailed-ROM_BASE
    push si
    mov cx, $0010                       ; the controller needs an answer for each drive, and time
    NextSense:
    mov ah, 8
    call SendByte
    call ReadResults
    mov al, [ControllerStatus]
    cmp al, $C0                         ; a drive's ready line has changed, as after each reset
    jz Specify
    loop NextSense
    Failed:
    or byte [DisketteStatus], ERROR_CONTROLLER
    pop si
    jmps Done
    SendFailed:
    mov si, SendFailed-ROM_BASE
    push si
    loop NextSense
    jmps Failed
    Specify:
    pop si
    mov ah, 3
    call SendByte
    mov bl, 1
    call ReadTable
    mov bl, 3
    call ReadTable
    Done:
    ret
.endproc

;; Out: AL = <DisketteStatus>, in the caller's register
;; Also: DISK_STATUS (PCJR83)
.proc ReadDisketteStatus
    mov al, [DisketteStatus]
    mov [bp+14], al
    ret
.endproc

;; Reads sectors, and leaves the bytes out. The command is the same as for <ReadSectors>: <StartOperation> looks at the
;; function again.
;; Also: DISK_VERF (PCJR83)
.proc VerifySectors
.endproc

;; In: ES:BX = where the sectors go
;; Also: DISK_READ (PCJR83)
.proc ReadSectors
    mov ah, $46
    jmps StartOperation
.endproc

;; In: ES:BX = four bytes for each sector on the track
;; Also: DISK_FORMAT (PCJR83)
.proc FormatTrack
    or byte [MotorsOn], $80
    mov ah, $4D
    jmps StartOperation
    SendFormat:
    mov bl, 7
    call ReadTable
    mov bl, 9                           ; sectors on a track
    call ReadTable
    mov bl, 15                          ; the gap between them
    call ReadTable
    mov bx, 17                          ; the byte that fills them, which starts the format
    push bx
    jmp StartOperation::SetUpTimer
.endproc

;; In: ES:BX = the sectors
;; Also: DISK_WRITE (PCJR83)
.proc WriteSectors
    or byte [MotorsOn], $80
    mov ah, $45
    ; Falls into <StartOperation>.
.endproc

;; Starts the motor, moves the head, gives the controller its command, and moves the bytes. The diskette adapter has a
;; watchdog, which interrupts when a transfer hangs: <DisketteInterrupt> then ends it.
;; In: AH = the command, CX = the track and the sector, DL = the drive, ES:BX = the memory, BP = the registers that
;; <DisketteServices> saved
;; Out: DisketteStatus = how it went
;; Also: RW_OPN (PCJR83)
.proc StartOperation
    push ax
    push cx
    cli
    mov byte [MotorCount], $FF          ; don't let it stop meanwhile
    call FindDriveBit
    test [MotorsOn], al
    jnz MoveHead
    and byte [MotorsOn], $F0
    or [MotorsOn], al
    sti
    or al, DISKETTE_NO_RESET
    out DisketteControl, al
    mov bl, 20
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
    pop cx
    call MoveToTrack
    pop ax
    mov bh, ah
    mov dh, 0
    jnc SendCommand
    jmp EndOperation::Ended
    SendCommand:
    mov si, EndOperation::Ended-ROM_BASE ; where <SendByte> returns to after a time out
    push si
    call SendByte
    mov ah, [bp+1]
    shl ah, 1
    shl ah, 1
    and ah, 4
    or ah, dl
    call SendByte
    cmp bh, $4D
    jne SendPlace
    jmps FormatTrack::SendFormat
    SendPlace:
    mov ah, ch
    call SendByte
    mov ah, [bp+1]
    call SendByte
    mov ah, cl
    call SendByte
    mov bl, 7
    call ReadTable
    mov bl, 8
    call ReadTable

    ; The controller ends at the last sector that the caller wants, as the PCjr can't tell it to stop.
    add cl, [bp+14]
    dec cl
    mov ah, cl
    call SendByte
    mov bl, 11
    call ReadTable
    mov bx, 13
    push bx                             ; the last byte of the command waits
    SetUpTimer:
    cld

    ; Timer 1 counts from $FFFF, to find the time that goes by with the ticks off.
    mov al, %01110000
    out TimerControl, al
    push ax
    pop ax
    mov al, $FF
    out Timer1, al
    push ax
    pop ax
    out Timer1, al

    ; Functions 3 and 5 write, 2 reads, and 4 verifies.
    mov al, [bp+15]
    test al, 1
    jz ReadOrVerify
    mov cx, WriteBytes-ROM_BASE
    jmps HaveMove
    ReadOrVerify:
    cmp al, 2
    jnz Verify
    mov cx, ReadBytes-ROM_BASE
    jmps HaveMove
    Verify:
    mov cx, VerifyBytes-ROM_BASE
    HaveMove:
    mov al, $10                         ; no keyboard
    out NmiMask, al
    call WaitForSafeTime

    ; The watchdog starts when its strobe goes high and then low.
    call FindDriveBit
    mov dx, DisketteControl
    or al, DISKETTE_NO_RESET+WATCHDOG_ON+WATCHDOG_STROBE
    out dx, al
    and al, DISKETTE_NO_RESET+WATCHDOG_ON+$7
    out dx, al
    mov dx, DisketteState
    mov al, $20                         ; timer 1 counts timer 0's ticks
    out NmiMask, al
    call ReadTimer1
    mov [bp+18], ax
    call StartTransfer

    ; The last byte starts the operation.
    pop bx
    call ReadTable
    pop ax
    push es                             ; DS:SI for a write
    pop ds
    jmp cx
.endproc

;; Reads the bytes of sectors, and drops them.
.proc VerifyBytes
    in al, dx
    test al, DISKETTE_TRANSFER
    jz VerifyBytes
    NextVerify:
    test al, DISKETTE_READY
    jnz VerifyByte
    in al, dx
    test al, DISKETTE_TRANSFER
    jnz NextVerify
    jmps EndOperation
    VerifyByte:
    inc dx
    in al, dx
    dec dx
    in al, dx
    test al, DISKETTE_TRANSFER
    jnz NextVerify
    jmps EndOperation
.endproc

;; Reads the bytes of sectors into memory.
.proc ReadBytes
    in al, dx
    test al, DISKETTE_TRANSFER
    jz ReadBytes
    NextRead:
    in al, dx
    test al, DISKETTE_TRANSFER
    jz EndOperation
    test al, DISKETTE_READY
    jz NextRead
    inc dx
    in al, dx
    stosb
    dec dx
    jmps NextRead
.endproc

;; Writes sectors from memory.
.proc WriteBytes
    in al, dx
    test al, DISKETTE_TRANSFER
    jz WriteBytes
    mov cx, DISKETTE_TRANSFER*256+DISKETTE_READY
    NextWrite:
    in al, dx
    test ch, al
    jz EndOperation
    test cl, al
    jz NextWrite
    inc dx
    lodsb
    out dx, al
    dec dx
    jmps NextWrite
.endproc

;; Ends an operation: catches up with the time, and finds how it went.
.proc EndOperation
    pushf                               ; carry is set when <DisketteInterrupt> has ended it
    call FindDriveBit
    or al, DISKETTE_NO_RESET
    mov dx, DisketteControl             ; the watchdog off
    out dx, al
    call SetDataSegment
    call WaitForSafeTime
    call ReadTimer1
    mov bx, [bp+18]
    sub ax, bx
    neg ax                              ; timer 1 counted down
    push ax
    add [Ticks], ax
    jnc HaveTicks
    inc word [TicksHigh]
    HaveTicks:
    cmp word [TicksHigh], 24            ; 24 hours are $1800B0 ticks
    jnz AllowInterrupts
    cmp word [Ticks], $00B0
    jl AllowInterrupts
    mov word [TicksHigh], 0
    sub word [Ticks], $00B0
    mov byte [MidnightPassed], 1
    AllowInterrupts:
    call EndTransfer
    pop cx

    ; A program's interrupt $1C gets the ticks that it missed.
    jcxz HaveTime
    push ds
    push ax
    push dx
    NextTick:
    int $1C
    loop NextTick
    pop dx
    pop ax
    pop ds
    or al, al
    jz HaveTime
    mov bx, $0080                       ; a key was lost: a sound tells it
    mov cx, $0048
    call MakeNoise

    ; The lost key may have been the release of any of these.
    and byte [ShiftState], $F0
    and byte [ShiftKeysDown], $0F
    and byte [FnState], $1F
    HaveTime:
    popf
    Ended:
    jc Done
    call ReadResults
    jc Done
    cld
    mov si, ControllerStatus
    lodsb
    and al, $C0                         ; how it ended
    jz Good
    cmp al, $40
    jnz ControllerError

    ; The controller always goes past the last sector here, as nothing tells it to stop. When that is its only error,
    ; all is well.
    lodsb
    cmp al, $80
    je EndOfTrack
    shl al, 1
    shl al, 1
    shl al, 1
    mov ah, ERROR_CRC
    jc HaveError
    shl al, 1
    mov ah, ERROR_DMA
    jc HaveError
    shl al, 1
    shl al, 1
    mov ah, ERROR_NO_SECTOR
    jc HaveError
    shl al, 1
    shl al, 1
    mov ah, ERROR_NO_MARK
    jc HaveError

    ; The PC tests for a write protected diskette too: here that ends with the watchdog.
    ControllerError:
    mov ah, ERROR_CONTROLLER
    HaveError:
    or [DisketteStatus], ah
    call CountSectors
    Done:
    ret
    EndOfTrack:
    mov bl, [bp+14]
    call CountSectors
    cmp bl, al
    je AllMoved

    ; The caller wanted more than the track has.
    or byte [DisketteStatus], ERROR_NO_SECTOR
    mov byte [ControllerStatus+1], $80
    stc
    ret
    AllMoved:
    xor ax, ax                          ; the error that is none
    xor si, si
    mov [si+ControllerStatus], al
    inc si
    mov [si+ControllerStatus], al
    jmps HaveCount
    Good:
    call CountSectors
    HaveCount:
    xor ah, ah
    ret
    .res $FEF57-*
.endproc

;; Interrupt $0E: the diskette adapter's watchdog. When it comes in the middle of a transfer, it ends that, by changing
;; the address that it returns to.
;; Keeps: AX, DX, DS, BP
;; Also: DISK_INT (PCJR83)
.proc DisketteInterrupt
    push ds
    push ax
    push dx
    push bp
    call SetDataSegment
    mov bp, sp
    push cs                             ; the BIOS's segment?
    pop ax
    cmp ax, [bp+10]
    jne Done
    mov ax, [bp+8]
    cmp ax, VerifyBytes-ROM_BASE        ; in one of the loops that move bytes?
    jl Done
    cmp ax, EndOperation-ROM_BASE+1
    jge Done
    mov word [bp+8], EndOperation-ROM_BASE
    or word [bp+12], $0001              ; carry, for <EndOperation>

    ; A write protected diskette ends a write before its first byte, and the loop waits for that byte.
    mov dx, DisketteState
    in al, dx
    and al, $F0
    cmp al, $D0
    jne TimeOut
    call ReadResults
    mov si, ControllerStatus
    mov al, [si+1]
    test al, 2
    jz TimeOut
    or byte [DisketteStatus], ERROR_WRITE_PROTECT
    jmps Done
    TimeOut:
    or byte [DisketteStatus], ERROR_TIME_OUT
    mov byte [DrivesAtHome], 0
    mov dx, DisketteControl
    pop bp
    call FindDriveBit                   ; its BP is the interrupted code's, with the drive
    push bp
    out dx, al
    Done:
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop bp
    pop dx
    pop ax
    pop ds
    iret
    .res $FEFC7-*
.endproc

;; The table for the diskette drives, which <DisketteTableVector> has unless a program changes it.
;; Also: DISK_BASE (PCJR83)
DisketteTable:
    .byte %11001111                     ; the step rate, and the time until the head is lifted
    .byte 3                             ; the time to load the head, and no DMA
    .byte MOTOR_TICKS                   ; the ticks until the motor stops
    .byte 2                             ; 512 bytes in a sector
    .byte 8                             ; sectors on a track
    .byte $2A                           ; the gap between sectors, for reading and writing
    .byte $FF                           ; the length, when the size has none
    .byte $50                           ; the gap between sectors, for formatting
    .byte $F6                           ; the byte that fills a new sector
    .byte 25                            ; milliseconds for the head to settle
    .byte 4                             ; eighths of a second for the motor to start
