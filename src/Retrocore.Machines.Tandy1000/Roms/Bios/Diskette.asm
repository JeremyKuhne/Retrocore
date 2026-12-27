; retrocore: style=strict

;; The diskette drives' services, interrupt $13, for a machine with a DMA controller and, more slowly, for a 1000
;; without one, where the processor moves each byte. Bit 8 of <Equipment> says that there is none.

;; Interrupt $13: the diskette drives' services. A 1000 without a DMA controller has no memory that moves bytes by
;; itself, so interrupts wait there until all sectors have moved. After a time out while they move, and after function 5
;; has given its command, they are still off when it returns.
;; In: AH = 0 to reset the controller, 1 to read the status, 2 to read sectors, 3 to write them, 4 to verify them, 5 to
;;     format a track; for functions 2 to 5: DL = the drive, 0 to 3, DH = the head, CH = the track, CL = the first
;;     sector, AL = the number of sectors, ES:BX = the memory, and for function 5 the track, the head, the sector and
;;     its size for each sector on the track, a byte each
;; Out: AH = <DisketteStatus>, carry = set when that is not 0, but function 5 leaves it clear for a drive above 3, AL =
;;     0, or the status for function 1; function 5 leaves no number there, and a function above 5 leaves AL as it was,
;;     and in version 1 AH too
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc DisketteServices
    ; A function above 5 is refused.
    call SaveRegisters
    mov di, $000C
    nop
    call CheckFunction
    jb BadDisketteFunction

    ; Bit 0 of the high byte: no DMA controller.
    push bx
    mov bx, [Equipment]
    test bx, $0100
    pop bx
    je UseDma
    cs
    jmp word [di+PolledFunctions-ROM_BASE]
    UseDma:
    cs
    jmp word [di+DmaFunctions-ROM_BASE]
.endproc

;; The six functions of <DisketteServices> with a DMA controller.
DmaFunctions:
    .word ResetController-ROM_BASE, ReadDisketteStatus-ROM_BASE, ReadSectors-ROM_BASE
    .word WriteSectors-ROM_BASE, VerifySectors-ROM_BASE, FormatTrack-ROM_BASE

;; The six functions of <DisketteServices> without a DMA controller.
PolledFunctions:
    .word ResetController-ROM_BASE, ReadDisketteStatus-ROM_BASE, ReadPolled-ROM_BASE
    .word WritePolled-ROM_BASE, VerifyPolled-ROM_BASE, FormatPolled-ROM_BASE

;; Answers a function that <DisketteServices> doesn't have.
;; Out: AH = <ERROR_COMMAND> in the 1000 SX, and the function in the 1000
.proc BadDisketteFunction
    mov byte [DisketteStatus], ERROR_COMMAND
.if VERSION = 2
    mov ah, 1
.endif
    jmp EndDisketteServices
.endproc

;; Resets the diskette controller, and gives it the step rate and the head's times of <DisketteTable>.
.proc ResetController
    ; No drive's head has moved to track 0 yet.
    mov byte [DisketteStatus], 0
    and byte [DrivesAtHome], $70

    ; The drive whose motor is on stays selected: AL is its number.
    cli
    mov dl, [MotorsOn]
    mov al, 3
    test dl, 8
    jne SelectDrive
    mov al, 2
    test dl, 4
    jne SelectDrive
    mov al, 1
    test dl, 2
    jne SelectDrive
    xor al, al

    ; With no motor of the first two drives on, it is drive 3.
    SelectDrive:
    mov cl, 4
    shl dl, cl
    and dl, $F0
    or al, dl
    or al, 8
    test al, $30
    jne Reset
    or al, 3

    ; Bit 2 lets the controller go again.
    Reset:
    mov dx, DisketteControl
    out dx, al
    or al, 4
    out dx, al
    sti
    call WaitForInterrupt

    ; Its status is $C0 or more for each drive, and bit 3 says that it isn't ready.
    call ReadInterruptStatus
    jb Fail
    test ah, 8
    je GiveTimes
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Fail

    ; Command 3 takes two bytes: the step rate and the times.
    GiveTimes:
    mov al, 3
    call SendByte
    jb Fail
    xor bx, bx
    mov cx, 2
    mov ax, [Equipment]
    test ax, $0100
    je WithDma
    call SendTimesWithoutDma
    jmps Answer
    nop
    WithDma:
    call SendTableBytes
    Answer:
    jb Fail
    xor ax, ax
    mov [DisketteStatus], al
    clc
    jmp EndDisketteServices
    Fail:
    xor al, al
    mov ah, [DisketteStatus]
    stc
    jmp EndDisketteServices
.endproc

;; Function 1 of <DisketteServices>.
;; Out: AL = <DisketteStatus>, AH = the same, carry = set when it is not 0
.proc ReadDisketteStatus
    mov ah, [DisketteStatus]
    mov al, ah
    cmp ah, 0
    je NoError
    stc
    jmp EndDisketteServices
    NoError:
    clc
    jmp EndDisketteServices
.endproc

;; Function 2 of <DisketteServices>, with a DMA controller.
;; In: AL = the number of sectors, ES:BX = where they go, DX and CX as <DisketteServices> has them
.proc ReadSectors
    mov ah, DMA_DISKETTE_READ
    call SetUpDma

    ; $E6: read, both sides, double density, and leave deleted sectors out.
    mov al, $E6
    jmps StartOperation
.endproc

;; Function 3 of <DisketteServices>, with a DMA controller.
;; In: AL = the number of sectors, ES:BX = the sectors, DX and CX as <DisketteServices> has them
.proc WriteSectors
    mov ah, DMA_DISKETTE_WRITE
    call SetUpDma

    ; $C5: write, both sides, double density.
    mov al, $C5
    jmps StartOperation
.endproc

;; Function 4 of <DisketteServices>, with a DMA controller, which counts the bytes and moves none.
;; In: AL = the number of sectors, ES:BX = any memory that doesn't cross a boundary of 64K, DX and CX as
;;     <DisketteServices> has them
.proc VerifySectors
    mov ah, DMA_DISKETTE_VERIFY
    call SetUpDma
    mov al, $E6
    ; Falls into <StartOperation>.
.endproc

;; Moves the head, gives the controller its command, and waits for the end.
;; In: AL = the command, DX and CX as <DisketteServices> has them, carry = set when <SetUpDma> failed
.proc StartOperation
    jae CheckDrive
    jmps Answer
    nop
    CheckDrive:
    push cx
    cmp dl, 4
    jb Start
    mov byte [DisketteStatus], ERROR_COMMAND
    FarFail:
    jmps Fail
    nop

    ; The motor, the track and the command.
    Start:
    mov byte [DisketteStatus], 0
    call FindDisketteTable
    call MoveToTrack
    jb FarFail
    call SendByte
    jb FarFail

    ; The head and the drive.
    mov al, dl
    and al, 3
    push dx
    shl dh, 1
    shl dh, 1
    or al, dh
    pop dx
    call SendByte
    jb FarFail

    ; The track, the head and the sector again, for the controller to compare.
    mov al, ch
    call SendByte
    jb FarFail
    mov al, dh
    call SendByte
    jb Fail
    mov al, cl
    call SendByte
    jb Fail

    ; The sector's size, the last sector, the gap and the data length are places 3 to 6 of the table.
    mov bx, 3
    mov cx, 4
    call SendTableBytes
    jb Fail

    ; The interrupt, and then seven bytes of results.
    call WaitForInterrupt
    jb Fail
    mov cx, 7
    call ReadResults
    jb Fail
    pop cx

    ; Bits 6 and 7 of the first: it did not end well.
    test ah, $C0
    je Answer
    call SetError
    jmps Answer
    Fail:
    pop cx
    Answer:
    xor al, al
    mov ah, [DisketteStatus]
    cmp ah, 0
    je NoError
    stc
    jmp EndDisketteServices
    NoError:
    clc
    jmp EndDisketteServices
.endproc

;; Function 2 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = where they go, DX and CX as <DisketteServices> has them
.proc ReadPolled
    push cx
    push ax
    call CheckMemory
    push ax
    mov al, $E6
    jmps StartPolled
    nop
.endproc

;; Function 3 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = the sectors, DX and CX as <DisketteServices> has them
.proc WritePolled
    push cx
    push ax
    call CheckMemory
    push ax
    mov al, $C5
    jmps StartPolled
    nop
.endproc

;; Function 4 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = any memory, DX and CX as <DisketteServices> has them
.proc VerifyPolled
    push cx
    push ax
    call CheckMemory
    push ax
    mov al, $E6
    ; Falls into <StartPolled>.
.endproc

;; Moves the head, gives the controller its command, and moves the bytes, or for a verify drops them. Interrupts wait
;; from the command's last byte to the end. After a time out they stay off.
;; In: AL = the command, carry = set when <CheckMemory> failed, on the stack the number of bytes, then AX and CX as
;;     <DisketteServices> got them
.proc StartPolled
    jae CheckDrive
    jmp FailMemory
    CheckDrive:
    push es
    push bx
    cmp dl, 4
    jb Start
    mov byte [DisketteStatus], ERROR_COMMAND
    jmps FarFail
    nop
    FarFail:
    jmp Fail

    ; The motor, the track and the command.
    Start:
    mov byte [DisketteStatus], 0
    call FindDisketteTable
    call MoveToTrack
    jb FarFail
    call SendByte
    jb FarFail

    ; The head and the drive.
    mov al, dl
    and al, 3
    push dx
    shl dh, 1
    shl dh, 1
    or al, dh
    pop dx
    call SendByte
    jb FarFail

    ; The track, the head and the sector again, for the controller to compare.
    mov al, ch
    call SendByte
    jb FarFail
    mov al, dh
    call SendByte
    jb FarFail
    mov al, cl
    call SendByte
    jb FarFail

    ; All of the table's four bytes but the last, which would start the transfer. It comes back in DH.
    mov bx, 3
    mov cx, 4
    call SendAllButLast
    jb FarFail

    ; DL: the byte for <DisketteControl> that ends the transfer, with bit 6 set: the terminal count.
    mov al, [MotorsOn]
    mov cl, 4
    shl al, cl
    or al, $4C
    or al, dl
    mov dl, al

    ; CX: the number of bytes. AH: the function.
    pop bx
    pop es
    pop cx
    pop ax
    push dx
    mov di, bx
    mov si, bx

    ; In BH, the status's bit that says that bytes still move.
    mov bh, $20
    cmp ah, 4
    jne ReadOrWrite
    jmps Verify
    nop
    ReadOrWrite:
    cmp ah, 3
    je Write

    ; The length starts the read, so from now on each byte must be fetched before the next one comes.
    mov al, dh
    mov dx, DisketteData
    cli
    out dx, al
    mov dx, DisketteState
    mov ah, $80
    jmps ReadByte
    nop

    ; 65,536 looks without an answer are a time out.
    ReadAgain:
    loop ReadStatus
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmp TimeOut
    ReadByte:
    push cx
    xor cx, cx
    ReadStatus:
    in al, dx
    test ah, al
    je ReadAgain
    test bh, al
    je ReadEnd
    inc dx
    in al, dx
    stosb
    pop cx
    dec dx
    loop ReadByte
    jmps EndTransfer
    nop
    ReadEnd:
    pop cx
    jmps EndTransfer
    nop

    ; A write is the same the other way.
    Write:
    mov al, dh
    mov dx, DisketteData
    cli
    out dx, al
    dec dx
    mov ah, $80
    jmps WriteByte
    nop
    WriteAgain:
    loop WriteStatus
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmps TimeOut
    nop
    WriteByte:
    push cx
    xor cx, cx
    WriteStatus:
    in al, dx
    test ah, al
    je WriteAgain
    test bh, al
    je WriteEnd
    es
    lodsb
    inc dx
    out dx, al
    pop cx
    dec dx
    loop WriteByte
    jmps EndTransfer
    nop
    WriteEnd:
    pop cx
    jmps EndTransfer
    nop

    ; A verify reads each byte and forgets it.
    Verify:
    mov al, dh
    mov dx, DisketteData
    cli
    out dx, al
    mov ah, $80
    dec dx
    VerifyByte:
    push cx
    xor cx, cx
    VerifyStatus:
    in al, dx
    test al, $80
    jne VerifyReady
    loop VerifyStatus
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmps TimeOut
    nop
    VerifyReady:
    test bh, al
    jne DropByte
    jmps VerifyEnd
    nop
    DropByte:
    inc dx
    in al, dx
    pop cx
    dec dx
    loop VerifyByte
    jmps EndTransfer
    nop
    VerifyEnd:
    pop cx

    ; The rise and fall of the terminal count tell the controller to stop.
    EndTransfer:
    pop ax
    mov dx, DisketteControl
    out dx, al
    and al, $BF
    out dx, al
    sti

    ; What it still has to give is dropped.
    call WaitForResults
    jb FailWithTrack
    mov cx, 7
    call ReadResults
    jb FailWithTrack

    ; Bits 6 and 7 of the first result: it did not end well.
    pop cx
    test ah, $C0
    je Answer
    call SetError
    jmps Answer
    nop
    TimeOut:
    pop cx
    pop dx
    FailWithTrack:
    pop cx
    jmps Answer
    nop
    Fail:
    pop bx
    pop es
    pop ax
    pop ax
    pop cx
    jmps Answer
    nop
    FailMemory:
    pop ax
    pop ax
    pop cx
    Answer:
    xor al, al
    mov ah, [DisketteStatus]
    cmp ah, 0
    je NoError
    stc
    jmp EndDisketteServices
    NoError:
    clc
    jmp EndDisketteServices
.endproc

;; Checks that a transfer of the processor's own stays in a segment, and turns ES:BX into the segment that starts
;; nearest to it if it doesn't. The second check of the offset never fails, as the bytes are a multiple of 128, but the
;; new segment can be past the megabyte's end.
;; In: AL = the number of sectors, ES:BX = the memory
;; Out: AX = the number of bytes, ES:BX = the memory, carry = set when it doesn't fit, with <DisketteStatus> <ERROR_64K>
;; Keeps: CX, DX
.proc CheckMemory
    push cx
    push dx
    push es
    push bx
    push ax

    ; Channels 1 and 2 of the DMA are off.
    mov al, 6
    out DmaAllMasks, al

    ; 128 bytes, or as many times two as the table's size says, for each sector.
    mov bp, sp
    call FindDisketteTable
    es
    mov cl, [si+3]
    mov dx, $0080
    shl dx, cl
    mov ax, [bp+0]
    xor ah, ah
    mul dx
    cmp dx, 0
    jne TooLong

    ; It fits as it is.
    mov dx, bx
    add bx, ax
    jb MoveSegment
    clc
    jmps Restore
    nop

    ; With the paragraphs in the segment, the offset is less than 16.
    MoveSegment:
    mov bx, dx
    and bx, $000F
    add bx, ax
    jb Restore
    pop cx
    pop cx
    pop es
    mov bx, dx
    mov cl, 4
    shr bx, cl
    mov cx, es
    add cx, bx
    jb PastTheEnd
    mov es, cx
    mov bx, dx
    and bx, $000F
    clc
    Return:
    pop dx
    pop cx
    ret
    PastTheEnd:
    mov byte [DisketteStatus], ERROR_64K
    jmps Return
    TooLong:
    stc
    mov byte [DisketteStatus], ERROR_64K
    Restore:
    pop bx
    pop bx
    pop es
    pop dx
    pop cx
    ret
.endproc

;; Function 5 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = four bytes for each, DX as <DisketteServices> has it
.proc FormatPolled
    cmp dl, 4
    jb Start
    mov byte [DisketteStatus], ERROR_COMMAND
    jmp BadDrive
    Start:
    mov byte [DisketteStatus], 0
    call CheckMemory
    push ax
    push es
    push bx
    jae SendCommand
    FarFail:
    jmp Fail

    ; $4D: format, double density. Then the head and the drive.
    SendCommand:
    call FindDisketteTable
    call MoveToTrack
    jb FarFail
    mov al, $4D
    call SendByte
    jb FarFail
    mov al, dl
    and al, 3
    shl dh, 1
    shl dh, 1
    or al, dh
    call SendByte
    jb Fail

    ; The size and the number of the sectors, places 3 and 4 of the table.
    mov bx, 3
    mov cx, 2
    call SendTableBytes
    jb Fail

    ; DL: the number of sectors.
    dec bx
    es
    mov dl, [bx+si]
    cli

    ; The gap, place 7. The last byte, the one that fills the sectors, comes back in DH and starts the format.
    mov bx, 7
    call SendAllButLast
    jb Fail

    ; CX: four bytes for each sector.
    pop bx
    pop es
    pop cx
    mov al, 4
    mul dl
    mov cx, ax
    mov al, dh
    mov ah, $80
    mov dx, DisketteData
    out dx, al
    WriteByte:
    push cx
    xor cx, cx
    dec dx
    Wait:
    in al, dx
    test ah, al
    jne Ready
    loop Wait
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmps FailTransfer
    nop
    Ready:
    es
    mov al, [bx]
    inc dx
    out dx, al
    inc bx
    pop cx
    loop WriteByte

    ; The controller formats up to the index hole.
    call WaitForResults
    mov cx, 7
    call ReadResults
    jb Answer

    ; Bits 6 and 7 of the first result: it did not end well.
    test ah, $C0
    je AnswerWithoutError
    call SetError
    jmps Answer
    BadDrive:
    mov ah, [DisketteStatus]
    clc
    jmps EndDisketteServices
    nop
    Fail:
    pop bx
    pop es
    FailTransfer:
    pop ax
    Answer:
    mov ah, [DisketteStatus]
    stc
    jmps EndDisketteServices
    nop
.endproc

;; Function 5 of <DisketteServices>, with a DMA controller.
;; In: AL = the number of sectors, whose size says how many bytes the DMA may move, ES:BX = four bytes for each sector
;;     on the track, DX as <DisketteServices> has it
.proc FormatTrack
    cmp dl, 4
    jb Start
    mov byte [DisketteStatus], ERROR_COMMAND
    jmps AnswerWithoutError
    nop
    Start:
    mov byte [DisketteStatus], 0
    mov ah, DMA_DISKETTE_WRITE
    call SetUpDma
    jae SendCommand
    jmps AnswerWithError
    nop
    SendCommand:
    call FindDisketteTable
    call MoveToTrack
    jb AnswerWithError

    ; $4D: format, double density. Then the head and the drive.
    mov al, $4D
    call SendByte
    jb AnswerWithError
    mov al, dl
    and al, 3
    shl dh, 1
    shl dh, 1
    or al, dh
    call SendByte
    jb AnswerWithError

    ; The size and the number of the sectors, places 3 and 4 of the table, and then the gap and what fills them, 7 and
    ; 8.
    mov bx, 3
    mov cx, 2
    call SendTableBytes
    jb AnswerWithError
    mov bx, 7
    call SendTableBytes
    jb AnswerWithError

    ; The interrupt, and then seven bytes of results.
    call WaitForInterrupt
    jb AnswerWithError
    mov cx, 7
    call ReadResults
    jb AnswerWithError
    test ah, $C0
    je AnswerWithoutError
    call SetError
    jmps AnswerWithError
.endproc

;; Ends <DisketteServices> with carry clear.
;; Out: AH = <DisketteStatus>
.proc AnswerWithoutError
    mov ah, [DisketteStatus]
    clc
    jmps EndDisketteServices
.endproc

;; Ends <DisketteServices> with carry set.
;; Out: AH = <DisketteStatus>
.proc AnswerWithError
    mov ah, [DisketteStatus]
    stc
    ; Falls into <EndDisketteServices>.
.endproc

;; Ends <DisketteServices>: the motor stays on for as long as the table says.
;; In: AX = the answer, carry = set when it failed
.proc EndDisketteServices
    pushf
    push ax

    ; Place 2 of the table: how many ticks of the timer.
    call FindDisketteTable
    es
    mov al, [si+2]
    cli
    mov [MotorCount], al
    sti
    pop ax

    ; The interrupt has been seen.
    and byte [DrivesAtHome], <(~DISKETTE_INTERRUPT)
    popf
    pop es
    pop ds
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    retf 2
.endproc

;; Interrupt $0E: the diskette controller is done.
;; Keeps: AX, DX, DS
.proc DisketteInterrupt
    push ax
    push dx
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    or byte [DrivesAtHome], DISKETTE_INTERRUPT
    mov al, END_OF_INTERRUPT
    mov dx, InterruptControl
    out dx, al
    pop ds
    pop dx
    pop ax
    iret
.endproc

;; Waits a second or two for the diskette's interrupt.
;; Out: carry = set after a time out, DisketteStatus = the errors so far
;; Keeps: AX, CX, DX
.proc WaitForInterrupt
    push cx
.if VERSION = 2
    mov cx, 3
.else
    mov cx, 2
.endif
    xor bx, bx
    Look:
    test byte [DrivesAtHome], DISKETTE_INTERRUPT
    jne Came
    dec bx
    cmp bx, 0
    jne Look
    loop Look
    or byte [DisketteStatus], ERROR_TIME_OUT
    stc
    jmps Return
    Came:
    and byte [DrivesAtHome], <(~DISKETTE_INTERRUPT)
    clc
    Return:
    pop cx
    ret
.endproc

;; Waits until the diskette controller has results after a transfer without a DMA controller, and drops the bytes that
;; it gives until then.
;; Out: carry = set after a time out, DisketteStatus = the errors so far
;; Keeps: AX, CX, DX
.proc WaitForResults
    push dx
    push ax
    push cx
.if VERSION = 2
    mov cx, 3
.else
    mov cx, 2
.endif
    xor bx, bx
    mov dx, DisketteState
    Look:
    in al, dx
    test al, $80
    jne Ready
    dec bx
    cmp bx, 0
    jne Look
    loop Look
    or byte [DisketteStatus], ERROR_TIME_OUT
    stc
    jmps Return
    nop
    Ready:
    test al, $20
    je Results
    inc dx
    in al, dx
    dec dx
    jmps Look
    Results:
    and byte [DrivesAtHome], <(~DISKETTE_INTERRUPT)
    clc
    Return:
    pop cx
    pop ax
    pop dx
    ret
.endproc

;; Sets channel 2 of the DMA controller up.
;; In: AH = <DMA_DISKETTE_READ> or one of those after it, AL = the number of sectors, ES:BX = the memory
;; Out: carry = set when the memory crosses a boundary of 64K, which sets <DisketteStatus> to <ERROR_64K>
;; Keeps: CX, DX, ES
.proc SetUpDma
    push cx
    push dx
    push es
    push bx
    push ax
    mov bp, sp

    ; 128 bytes, or as many times two as the table's size says, for each sector.
    call FindDisketteTable
    es
    mov cl, [si+3]
    mov dx, $0080
    shl dx, cl
    mov ax, [bp+0]
    xor ah, ah
    mul dx
    cmp dx, 0
    jne Crosses

    ; The low 16 bits of the address, and the last byte's.
    pop cx
    pop bx
    pop es
    push es
    push bx
    push cx
    mov dx, ax
    mov ax, es
    mov cl, 4
    shl ax, cl
    add bx, ax
    mov ax, dx
    dec dx
    add bx, dx
    jb Crosses
    dec ax

    ; The count, less 1. Any write to <DmaByteOrder> makes the next byte the low one.
    cli
    mov dx, DmaByteOrder
    out dx, al
    mov dx, DmaCount2
    out dx, al
    xchg ah, al
    out dx, al
    pop ax
    xchg ah, al
    mov dx, DmaMode
    out dx, al
    pop bx
    pop es

    ; The address of 20 bits: BX is the carry into its top four.
    mov ax, es
    mov cl, 4
    shl ax, cl
    add ax, bx
    mov bx, 0
    jae GiveAddress
    mov bx, 1
    GiveAddress:
    mov dx, DmaAddress2
    out dx, al
    xchg ah, al
    out dx, al
    mov ax, es
    and ax, $F000
    mov cl, 12
    shr ax, cl
    cmp bx, 0
    je GivePage
    inc al
    GivePage:
    mov dx, DmaPage2
    out dx, al

    ; Channel 2 may go.
    sti
    mov dx, DmaMask
    mov al, 2
    out dx, al
    jmps Done
    Crosses:
    stc
    mov byte [DisketteStatus], ERROR_64K
    pop ax
    pop bx
    pop es
    jmps Return
    Done:
    clc
    Return:
    pop dx
    pop cx
    ret
.endproc

;; Gives the diskette controller a byte, after at most 65,536 looks.
;; In: AL = the byte
;; Out: carry = clear when the controller took it, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
.proc SendByte
    push cx
    push dx
    mov ah, al
    mov dx, DisketteState
    xor cx, cx
    Wait:
    in al, dx
    test al, $80
    jne Ready
    loop Wait
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmps Fail

    ; It must want a byte, not give one.
    Ready:
    in al, dx
    test al, $40
    je Give
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Fail
    Give:
    mov dx, DisketteData
    mov al, ah
    out dx, al
    clc
    jmps Return
    Fail:
    stc
    Return:
    pop dx
    pop cx
    ret
.endproc

;; Waits until the diskette controller takes a byte.
;; Out: carry = clear when it does, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
.proc WaitToGive
    push cx
    push dx
    mov dx, DisketteState
    xor cx, cx
    Wait:
    in al, dx
    test al, $80
    jne Ready
    loop Wait
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmps Fail
    Ready:
    in al, dx
    test al, $40
    je Takes
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Fail
    Takes:
    clc
    jmps Return
    Fail:
    stc
    Return:
    pop dx
    pop cx
    ret
.endproc

;; Reads what the diskette controller has to say into <ControllerStatus>.
;; In: CX = how many bytes at most, DS = the BIOS's segment
;; Out: AH = the first byte, carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: DX, ES
.proc ReadResults
    push dx
    push es
    mov ax, ds
    mov es, ax
    lea di, [ControllerStatus]
    mov dx, DisketteState
    xor bx, bx
    Wait:
    in al, dx
    test al, $80
    jne Ready
    dec bx
    jne Wait
    or byte [DisketteStatus], ERROR_TIME_OUT
    jmps Fail
    Ready:
    in al, dx
    test al, $40
    jne Take
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Fail
    Take:
    mov dx, DisketteData
    in al, dx
    stosb
    push cx
    mov cx, 8
    Pause:
    loop Pause
    pop cx
    mov dx, DisketteState

    ; It is done when it is no longer busy.
    in al, dx
    test al, $10
    je Done
    loop Take
    or byte [DisketteStatus], ERROR_CONTROLLER
    jmps Fail
    Done:
    lea di, [ControllerStatus]
    mov ah, [di]
    clc
    jmps Return
    Fail:
    stc
    Return:
    pop es
    pop dx
    ret
.endproc

;; Starts a drive's motor when it is off, and moves its head to a track, after a move to track 0 if there was none since
;; the last reset.
;; In: DL = the drive, DH = the head, CH = the track, ES:SI = the diskette table, DS = the BIOS's segment
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: AX, CX, DX
.proc MoveToTrack
    push ax
    push cx
    push dx

    ; AH: the drive's bit. Only one motor runs.
    mov al, 1
    mov cl, dl
    shl al, cl
    mov ah, al
    cli
    test [MotorsOn], ah
    jne MotorOn
    mov cl, 4
    shl al, cl
    or al, $0C
    or al, dl
    mov dx, DisketteControl
    out dx, al
    and byte [MotorsOn], $F0
    or [MotorsOn], ah

    ; Place 10 of the table: how many times 65,536 loops until the motor has its speed.
    es
    mov al, [si+10]
    cmp al, 0
    je MotorOn
    xor cx, cx
    mov byte [MotorCount], 0
    sti
    MotorWait:
    loop MotorWait
    dec al
    cmp al, 0
    jne MotorWait

    ; The timer must not stop the motor now.
    MotorOn:
    mov byte [MotorCount], $FF

    ; Command 7 goes to track 0.
    sti
    pop dx
    pop cx
    push cx
    push dx
    mov al, 1
    mov cl, dl
    shl al, cl
    mov cl, al
    test [DrivesAtHome], al
    jne Seek
    mov al, 7
    call SendByte
    jb Fail
    mov al, dl
    and al, 3
    call SendByte
    jb Fail
    call WaitForInterrupt
    jb Fail
    call ReadInterruptStatus
    jb Fail
    test ah, $C0
    jne Fail
    or [DrivesAtHome], cl

    ; Command 15 goes to the track.
    Seek:
    mov al, $0F
    call SendByte
    jb Fail
    mov al, dl
    and al, 3
    shl dh, 1
    shl dh, 1
    or al, dh
    call SendByte
    jb Fail
    mov al, ch
    call SendByte
    jb Fail
    call WaitForInterrupt
    jb Fail
    call ReadInterruptStatus
    jb Fail
    test ah, $C0
    jne Fail

    ; Place 9 of the table: how long the head shakes. It is meant in milliseconds, but each takes about 4 at 4.77 MHz.
    es
    mov al, [si+9]
    cmp al, 0
    je Done
    Millisecond:
    mov cx, $0442
    Count:
    loop Count
    dec al
    cmp al, 0
    jne Millisecond
    Done:
    clc
    jmps Return
    Fail:
    or byte [DisketteStatus], ERROR_SEEK
    call SetError
    stc
    Return:
    pop dx
    pop cx
    pop ax
    ret
.endproc

;; Asks the diskette controller how a reset or a move of the head went.
;; Out: AH = its status, AL = the track, carry = set when it doesn't answer, DisketteStatus = the errors so far
;; Keeps: CX, DX, SI
.proc ReadInterruptStatus
    ; The first two bytes of <ControllerStatus> stay as they were.
    push cx
    push si
    lea si, [ControllerStatus]
    mov ax, [si]
    push ax
    mov al, 8
    call SendByte
    jb Fail
    mov cx, 2
    call ReadResults
    jb Fail
    mov ax, [si]
    xchg ah, al
    pop bx
    mov [si], bx
    clc
    jmps Return
    Fail:
    pop bx
    stc
    Return:
    pop si
    pop cx
    ret
.endproc

;; Turns the diskette controller's results into <DisketteStatus>.
;; In: DS = the BIOS's segment
.proc SetError
    ; The first bit of either of the two bytes counts. Bits 3 and 6 mean nothing.
    lea si, [ControllerStatus]
    mov al, [si+1]
    or al, [si+2]
    mov cx, 8
    xor bx, bx
    and al, $B7
    NextBit:
    test al, 1
    jne Found
    inc bx
    ror al, 1
    loop NextBit
    jmps Return
    Found:
    cs
    mov al, [bx+DisketteErrors-ROM_BASE]
    or [DisketteStatus], al
    Return:
    ret
.endproc

;; The errors of <DisketteStatus> for the bits of the controller's results, from bit 0: no mark, protected against
;; writing, no sector, nothing, late data, a wrong check, nothing, past the last sector.
DisketteErrors:
.if VERSION = 2
    .byte ERROR_NO_MARK, ERROR_WRITE_PROTECT, ERROR_NO_SECTOR, 0, ERROR_DMA, ERROR_CRC, 0, ERROR_NO_SECTOR
.else
    .byte $02, $03, $04, $00, $08, $10, $00, $04
.endif

;; Out: ES:SI = the diskette table that <DisketteTableVector> has
;; Keeps: AX, BX, CX, DX
.proc FindDisketteTable
    push ax
    xor ax, ax
    mov es, ax
    push bx
    mov bx, DisketteTableVector
    es
    mov si, [bx]
    es
    mov ax, [bx+2]
    mov es, ax
    pop bx
    pop ax
    ret
.endproc

;; Gives the diskette controller bytes of the diskette table.
;; In: BX = the first byte's place, CX = how many
;; Out: BX = the place after the last, carry = set when it failed
;; Keeps: CX, DX
.proc SendTableBytes
    push cx
    call FindDisketteTable
    NextByte:
    es
    mov al, [bx+si]
    call SendByte
    jb Return
    inc bx
    loop NextByte
    clc
    Return:
    pop cx
    ret
.endproc

;; Gives the diskette controller bytes of the diskette table, and waits until it takes the last one.
;; In: BX = the first byte's place, CX = how many
;; Out: DH = the last byte, for the caller to send, BX = its place, carry = set when it failed
;; Keeps: CX
.proc SendAllButLast
    push cx
    call FindDisketteTable
    dec cx
    NextByte:
    es
    mov al, [bx+si]
    call SendByte
    jb Return
    inc bx
    loop NextByte
    clc
    call WaitToGive
    jb Return
    es
    mov dh, [bx+si]
    Return:
    pop cx
    ret
.endproc

;; Gives the diskette controller the diskette table's first two bytes, with bit 0 of the second set: no DMA.
;; In: BX = 0
;; Out: carry = set when it failed
;; Keeps: CX, DX
.proc SendTimesWithoutDma
    push cx
    call FindDisketteTable
    es
    mov al, [bx+si]
    call SendByte
    jb Return
    inc bx
    es
    mov al, [bx+si]
    or al, 1
    call SendByte
    jb Return
    clc
    Return:
    pop cx
    ret
.endproc
