; retrocore: style=strict

;; The hard disk's services: interrupts $13 and $19, the controller's interrupt, and what they share.

;; Interrupt $19: starts the first sector of a diskette, or of the first hard disk that has the mark $AA55 at the
;; sector's end. Without either it is interrupt $18's turn, and then it begins again.
.proc BootServices
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov cx, 3
    xor dx, dx
    TryDiskette:
    mov ax, 0
    int $40
    jb DisketteFailed
    mov bx, BootSector
    mov ax, $0201
    push cx
    mov cx, 1
    int $40
    pop cx
    jae Start

    ; A diskette gets three tries, unless its drive doesn't answer.
    DisketteFailed:
    cmp ah, $80
    je HardDisks
    loop TryDiskette
    HardDisks:
    mov ax, 0
    int $40
    mov dl, $80
    mov cl, [FirstController+DriveCount]
    and cl, cl
    je NoSystem
    TryDrive:
    mov ah, 0
    int $13
    jb NextDrive
    mov bx, BootSector
    mov ax, $0201
    push cx
    mov cx, 1
    int $13
    pop cx
    jae CheckMark
    NextDrive:
    inc dl
    loop TryDrive
    NoSystem:
    int $18
    jmps BootServices
    CheckMark:
    cmp word [BootSector+SectorMark], BOOT_MARK
    jne NextDrive
    Start:
    jmpf 0:BootSector
.endproc

;; The controller's interrupt: a command has ended. The DMA's channel 3 and the interrupt itself go off, and
;; <WaitForInterrupt> sees it in the controller's status.
;; Keeps: AX, DX
.proc ControllerInterrupt
    push ax
    push dx
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov al, CHANNEL_3_OFF
    out DmaMask, al
    call ReadSwitches
    and al, $40
    in al, InterruptMask
    jne Irq5
    or al, 4
    jmps PutMask
    Irq5:
    or al, $20
    PutMask:
    out InterruptMask, al
    pop dx
    pop ax
    iret
.endproc

;; Interrupt $13 when this is the second controller. Drives below its first one are for the diskettes or for the first
;; controller.
.proc SecondDiskServices
    sti
    cmp dl, $80
    jae CheckNumber
    Diskettes:
    int $40
    retf 2
    CheckNumber:
    push bx
    push ds
    push ax
    mov ax, 0
    mov ds, ax
    mov bx, SecondController

    ; The number of the controller's first drive.
    mov al, [bx]
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    add al, $80
    cmp dl, al
    pop ax
    jae DiskServices::SaveRegisters
    pop ds
    pop bx
    int $47
    retf 2
.endproc

;; Interrupt $13 for drive numbers from $80 on; the others go to interrupt $40, for diskettes.
;; In: AH = the function, 0 to $16, AL = how many sectors, CH = the cylinder's low eight bits, CL = the sector, from 1,
;; with the cylinder's high bits in bits 6 and 7, DH = the head, DL = the drive, ES:BX = the memory
;; Out: AH = 0, or what went wrong, with carry = set then; for function $15 3, without carry
;; Keeps: BX, SI, DI, BP, DS, ES
.proc DiskServices
    sti
    cmp dl, $80
    jb SecondDiskServices::Diskettes
    push bx
    push ds
    mov bx, 0
    mov ds, bx
    mov bx, FirstController

    ; BP points to the caller's registers, from <CallerEs> on. A service that answers in CX and DX changes them there.
    SaveRegisters:
    mov [Command], bx
    pop ds
    push cx
    push dx
    push bp
    push di
    push si
    push ds
    push es
    mov bp, sp
    push ax
    mov ax, 0
    mov ds, ax
    mov si, [Command]
    mov al, $80
    add al, [bx+DriveCount]
    cmp dl, al
    pop ax
    ja BadDrive
    cmp ah, $16
    ja BadCommand

    ; A reset is for the diskettes as well.
    cmp ah, 0
    jne Call
    int $40
    mov ah, 0
    Call:
    call RunFunction

    ; No interrupts and no DMA from the controller.
    Finish:
    push ax
    call GetEnablePort
    mov al, DISK_QUIET
    out dx, al
    mov al, CHANNEL_3_OFF
    out DmaMask, al
    cli
    call ReadSwitches
    and al, $40
    in al, InterruptMask
    jne Irq5
    or al, 4
    jmps PutMask
    Irq5:
    or al, $20
    PutMask:
    out InterruptMask, al
    sti

    ; Carry is set for all but 0, and 3, the answer of function $15.
    cmp ah, 3
    je Return
    add ah, $FF
    Return:
    pop ax
    PopRegisters:
    pop es
    pop ds
    pop si
    pop di
    pop bp
    pop dx
    pop cx
    pop bx
    retf 2
    BadDrive:
    cmp ah, 0
    jne BadCommand
    int $40
    mov ah, 0
    jmps PopRegisters
    BadCommand:
    mov ah, 1
    jmps Finish
.endproc

;; Fills the command block for the controller, and goes to the function.
;; In: AX, CX, DX = as <DiskServices> has them, SI = the controller's variables, DS = 0
;; Out: AH = 0, or what went wrong
.proc RunFunction
    mov [SectorCount], al

    ; The controller counts sectors from 0.
    dec cl
    mov [SectorNumber], cx

    ; CH: 0 less the number of this controller's first drive. The first controller has none before it.
    push cs
    pop cx
    cmp ch, $C8
    mov ch, 0
    je HaveFirstDrive
    mov ch, [si]
    mov cl, 4
    shr ch, cl
    neg ch
    HaveFirstDrive:
    add ch, dl
    and ch, 1

    ; BH: what <DriveOptions> has for the drive. With a drive that isn't split, the second one has its own byte.
    mov cl, 5
    shl ch, cl
    mov bx, [si+DriveOptions]
    xchg bh, bl
    or ch, ch
    je HaveDrive
    test bh, NOT_SPLIT
    xchg bh, bl
    jne HaveDrive

    ; The second part of a split drive: it is drive 0, and its cylinders begin after the first part's.
    xchg bh, bl
    push ax
    push bx
    push cx
    push dx
    and bx, $03FF

    ; Where the controller shows 27 sectors as 17, it is given 1.588 times the cylinder.
    call ReadSwitches
    not al
    and al, $30
    xor al, $30
    jne HaveSplit
    mov ax, CYLINDERS_FOR_1000
    mul bx
    mov bx, 1000
    div bx
    mov bx, ax

    ; The cylinder of ten bits, plus the part's first one.
    HaveSplit:
    pop dx
    pop cx
    xor ch, ch
    mov ax, [SectorNumber]
    mov cl, 6
    shr al, cl
    xchg ah, al
    add ax, bx
    mov cl, 6
    shl ah, cl
    xchg ah, al
    xchg ax, [SectorNumber]
    and ax, $001F
    or ax, [SectorNumber]
    mov [SectorNumber], ax
    pop bx
    pop ax

    ; Bits 4 to 6: the step rate.
    HaveDrive:
    mov cl, 4
    shr bh, cl
    and bh, 7
    mov [StepRateNow], bh

    ; Bit 5 is the drive, and 0 to 4 the head.
    and dh, $0F
    or ch, dh
    mov [DriveAndHead], ch

    ; Where the BIOS shows 27 sectors as 17, the address changes.
    call CheckChangedAddresses
    jne HaveAddress
    call ChangeAddress

    ; The function's command, and its routine.
    HaveAddress:
    mov al, ah
    mov bx, Commands-ROM_BASE
    cs
    xlat
    mov [Command], al
    mov bl, ah
    xor bh, bh
    shl bl, 1
    cs
    jmp word [bx+Functions-ROM_BASE]
.endproc

;; The routines of functions 0 to $16.
Functions:
    .word ResetController-ROM_BASE, ReadStatus-ROM_BASE, ReadSectors-ROM_BASE
    .word WriteSectors-ROM_BASE, RunCommand-ROM_BASE, RunCommand-ROM_BASE
    .word RunCommand-ROM_BASE, RunCommand-ROM_BASE, ReadParameters-ROM_BASE
    .word InitializeDrives-ROM_BASE, ReadLong-ROM_BASE, WriteLong-ROM_BASE
    .word RunCommand-ROM_BASE, ResetController-ROM_BASE, ReadBuffer-ROM_BASE
    .word WriteBuffer-ROM_BASE, RunCommand-ROM_BASE, RunCommand-ROM_BASE
    .word RunCommand-ROM_BASE, RunCommand-ROM_BASE, RunCommand-ROM_BASE
    .word ReadDriveKind-ROM_BASE, InitializeFrom-ROM_BASE

;; Their commands for the controller. 0 stands also for a function that sends none.
Commands:
    .byte $0C, $00, $08, $0A, $05, $06, $07, $04, $00, $0C, $E5, $E6, $0B, $0C, $0E, $0F
    .byte $00, $01, $E0, $E3, $E4, $00, $0C

;; Functions 0 and $0D: resets the controller, recalibrates both drives, and gives it their parameters.
;; Out: AH = 0, 5 when it doesn't answer or can't recalibrate drive 0, or what <InitializeDrives> answers
.proc ResetController
    ; Any write to the status port resets it, and one to the next port selects it.
    call GetStatusPort
    out dx, al
    mov cx, 1412
    Pause:
    loop Pause
    mov ah, $0A
    WaitForSelection:
    inc dx
    out dx, al
    dec dx
    in al, dx

    ; It must be busy and want the first byte of a command, with nothing else.
    test al, $30
    jne Bad
    and al, $0D
    xor al, $0D
    je Selected
    loop WaitForSelection
    dec ah
    jne WaitForSelection
    Bad:
    mov ah, 5
    Return:
    ret
    Selected:
    mov byte [Command], 1
    mov byte [DriveAndHead], 0
    call RunCommand
    jb Bad
    mov byte [DriveAndHead], $20
    call RunCommand
    ; Falls into <InitializeDrives>.
.endproc

;; Function 9: gives the controller the parameters of both drives.
;; Out: AH = 0, 7 when it doesn't take them, or $80 when it doesn't answer. When the controller ends drive 0's command
;; with an error, the answer is drive 1's all the same.
.proc InitializeDrives
    mov byte [DriveAndHead], 0
    call InitializeDrive
    jb ResetController::Return
    mov byte [DriveAndHead], $20
    ; Falls into <InitializeDrive>.
.endproc

;; Gives the controller a drive's parameters, and puts what the services need of them into <DriveOptions>.
;; In: DriveAndHead = $20 for drive 1, or 0, SI = the controller's variables
;; Out: AH = 0, 7 when it doesn't take them, or $80 when it doesn't answer
.proc InitializeDrive
    call PushParameters
    mov byte [Command], $0C
    HaveParameters:
    mov al, DISK_QUIET
    call SendCommand
    jae Taken
    jmp Return

    ; CX: the cylinders of the whole drive.
    Taken:
    es
    mov cx, [bx+Cylinders]
    mov ax, [si+DriveOptions]
    test byte [DriveAndHead], $20
    je HaveOptions
    test al, NOT_SPLIT
    je HaveOptions
    xchg ah, al
    HaveOptions:
    test al, FROM_TABLE
    jne HaveCylinders
    es
    cmp word [bx], 0
    je HaveCylinders
    es
    mov cx, [bx]

    ; Where the controller shows 27 sectors as 17, it wants 1.588 times the cylinders, up to 1024.
    HaveCylinders:
    call ReadSwitches
    not al
    and al, $30
    xor al, $30
    jne SendParameters
    mov ax, CYLINDERS_FOR_1000
    mul cx
    mov cx, 1000
    div cx
    cmp ax, MOST_CYLINDERS
    jle HaveLimit
    mov ax, MOST_CYLINDERS
    HaveLimit:
    mov cx, ax

    ; High bytes first: the cylinders, the heads, the first cylinder with less current, the first one with
    ; precompensation, and the longest error.
    SendParameters:
    mov al, ch
    call SendData
    mov al, cl
    call SendData
    mov di, Heads
    call SendParameter
    mov di, LowCurrent+1
    call SendParameter
    mov di, LowCurrent
    call SendParameter
    mov di, Precompensation+1
    call SendParameter
    mov di, Precompensation
    call SendParameter
    mov di, ErrorLength
    call SendParameter
    call ReadCompletion
    jb Bad
    jne Bad

    ; The step rate goes to bits 4 to 6. Drive 1 has a byte of its own only when drive 0 isn't split.
    es
    mov ch, [bx+StepRate]
    mov cl, 4
    shl ch, cl
    test byte [DriveAndHead], $20
    je FirstDrive
    test byte [si+DriveOptions], NOT_SPLIT
    je Return
    mov ax, [si+DriveOptions]
    mov ah, ch
    jmps StoreOptions
    FirstDrive:
    test byte [si+DriveOptions], FROM_TABLE
    jne NotSplit
    es
    mov ax, [bx+Cylinders]
    es
    cmp ax, [bx]
    jne Split

    ; Bit 3: not split.
    NotSplit:
    xor al, al
    or ch, NOT_SPLIT

    ; Bits 0 and 1, and the next byte: the first part's cylinders.
    Split:
    or ah, ch
    xchg ah, al
    StoreOptions:
    or [si+DriveOptions], ax
    xor ax, ax
    Return:
    call DropParameters
    ret
    Bad:
    mov ah, 7
    call DropParameters
    ret
.endproc

;; Function $16: the same with the caller's parameters, for the formatting program.
;; In: CallerEs = the segment of the parameters, as <WholeTrackDrives> has them, CallerBx = their offset
.proc InitializeFrom
    ; <PushParameters> returns into <InitializeDrive>, by this address.
    mov es, [bp+CallerEs]
    mov bx, [bp+CallerBx]
    mov cx, InitializeDrive::HaveParameters-ROM_BASE
    jmp PushTable
.endproc

;; Function $15.
;; Out: AH = 3 for a hard disk, with CX:DX = its sectors, or 0 for none
.proc ReadDriveKind
    call PushParameters

    ; 17 sectors a track, or 27 where the BIOS shows them.
    call ReadSwitches
    mov cl, 17
    not al
    and al, $30
    xor al, $20
    jne HaveSectors
    mov cl, 27
    HaveSectors:
    es
    mov al, [bx+Heads]
    mul cl
    call CountCylinders

    ; The last cylinder is for tests, so it doesn't count.
    dec cx
    mul cx
    mov [bp+CallerDx], ax
    mov [bp+CallerCx], dx
    mov al, [FirstController+DriveCount]
    cmp al, 0
    je Missing
    cmp al, 2
    je Exists
    test byte [DriveAndHead], $20
    jne Missing
    Exists:
    mov ah, 3
    xor al, al
    jmps Return
    Missing:
    xor ax, ax
    mov [bp+CallerDx], ax
    mov [bp+CallerCx], ax
    Return:
    call DropParameters
    ret
.endproc

;; Gives the controller a byte of the parameters.
;; In: DI = its place in them, ES:BX = the parameters
;; Keeps: CX, DI
.proc SendParameter
    es
    mov al, [bx+di]
    ; Falls into <SendData>.
.endproc

;; Gives the controller a byte. When it wants none, <InitializeDrive> ends.
;; In: AL = the byte
;; Keeps: BX, CX, DI
.proc SendData
    push ax
    call WaitForRequest
    pop ax
    jb Bad
    out dx, al
    ret

    ; The return address.
    Bad:
    pop ax
    jmps InitializeDrive::Bad
.endproc

;; Takes the parameters of <PushParameters> from the stack.
;; Out: CX = 0
;; Keeps: AX, SI, DI, BP
.proc DropParameters
    pop dx
    mov cx, 6
    DropWord:
    pop bx
    loop DropWord
    push dx
    ret
.endproc

;; Function 8.
;; Out: CH, CL = the highest cylinder and sector, DH = the highest head, DL = how many drives there are, AH = 0
.proc ReadParameters
    call PushParameters
    call CountCylinders

    ; Counted from 0, and without the last cylinder.
    mov ax, cx
    sub ax, 2
    mov ch, al

    ; The cylinder's bits 8 and 9.
    shr ax, 1
    shr ax, 1
    and al, $C0
    push ax
    call ReadSwitches
    mov cl, 17
    not al
    and al, $30
    xor al, $20
    jne HaveSectors
    mov cl, 27
    HaveSectors:
    pop ax
    or al, cl
    mov ah, ch
    mov [bp+CallerCx], ax
    es
    mov ah, [bx+Heads]
    dec ah
    mov al, [si+DriveCount]
    mov [bp+CallerDx], ax
    mov ah, 0
    call DropParameters
    ret
.endproc

;; Counts a drive's cylinders, or those of its part when it is split.
;; In: ES:BX = the parameters, CallerDx = the drive in bit 0
;; Out: CX = the cylinders
;; Keeps: AX, BX, SI, DI, BP, ES
.proc CountCylinders
    push ax
    es
    mov cx, [bx+Cylinders]
    es
    cmp cx, [bx]
    je HavePart
    es
    cmp word [bx], 0
    je HavePart
    test byte [bp+CallerDx], 1
    je HavePart

    ; The second part has what the first one leaves.
    neg cx
    es
    add cx, [bx]

    ; Where 27 sectors look like 17, there are 1.588 times as many cylinders, up to 1024.
    HavePart:
    call ReadSwitches
    not al
    and al, $30
    je Return
    xor al, $20
    je Return
    mov ax, CYLINDERS_FOR_1000
    mul cx
    mov cx, 1000
    div cx
    cmp ax, MOST_CYLINDERS
    jle HaveLimit
    mov ax, MOST_CYLINDERS
    HaveLimit:
    mov cx, ax
    Return:
    pop ax
    ret
.endproc

;; Function 3. The first sector of a drive keeps the parameters that the formatting program put there.
.proc WriteSectors
    cmp word [bp+CallerCx], 1
    jne Write
    cmp byte [bp+CallerDx+1], 0
    jne Write
    call KeepParameters
    Write:
    mov al, DMA_DISK_WRITE
    jmps MoveSectors
.endproc

;; Function $0A: sectors with their four bytes of error correction.
.proc ReadLong
    mov al, DMA_DISK_READ
    ; Falls into <MoveLong>.
.endproc

;; Moves sectors of 516 bytes.
;; In: AL = the DMA's mode
.proc MoveLong
    mov dl, [SectorCount]
    mov di, 516
    jmps StartTransfer
.endproc

;; Function $0B.
.proc WriteLong
    mov al, DMA_DISK_WRITE
    jmps MoveLong
.endproc

;; Function $0E: reads the controller's sector buffer.
.proc ReadBuffer
    mov al, DMA_DISK_READ
    ; Falls into <MoveBuffer>.
.endproc

;; Moves a sector to or from the controller's buffer.
;; In: AL = the DMA's mode
.proc MoveBuffer
    mov dl, 1
    jmps MoveData
.endproc

;; Function $0F.
.proc WriteBuffer
    mov al, DMA_DISK_WRITE
    jmps MoveBuffer
.endproc

;; Function 2.
.proc ReadSectors
    mov al, DMA_DISK_READ
    ; Falls into <MoveSectors>.
.endproc

;; Moves as many sectors as <SectorCount> says.
;; In: AL = the DMA's mode
.proc MoveSectors
    mov dl, [SectorCount]
    ; Falls into <MoveData>.
.endproc

;; Moves sectors of 512 bytes.
;; In: AL = the DMA's mode, DL = how many sectors
.proc MoveData
    mov di, 512
    ; Falls into <StartTransfer>.
.endproc

;; Sets the DMA's channel 3 up, and sends the command.
;; In: AL = the DMA's mode, DL = how many sectors, DI = the bytes of a sector, ES = the memory's segment, CallerBx = its
;; offset
;; Out: AH = 0, or what went wrong, 9 when the memory crosses a boundary of 64K
.proc StartTransfer
    cli
    out DmaMode, al
    nop
    nop
    out DmaByteOrder, al
    push dx
    call ReadSwitches
    mov bl, al
    pop dx

    ; On an AT, channel 4 lets the first DMA controller through.
    and bl, $80
    jne GiveAddress
    mov al, DMA_CASCADE
    out SecondDmaMode, al

    ; The address of 20 bits.
    GiveAddress:
    mov ax, es
    mov cl, 4
    rol ax, cl
    mov ch, al
    and al, $F0
    add ax, [bp+CallerBx]
    adc ch, 0
    out DmaAddress3, al
    xchg ah, al
    nop
    out DmaAddress3, al
    xchg al, ch
    mov cl, ah
    and al, $0F
    out DmaPage3, al
    mov ax, di
    xor dh, dh

    ; The number of bytes, less 1.
    mul dx
    sub ax, 1
    sbb dl, 0
    out DmaCount3, al
    xchg al, ah
    nop
    out DmaCount3, al
    sti

    ; More than 64K, or over a boundary.
    jne Bad
    xchg ah, al
    add ax, cx
    jb Bad

    ; With interrupts and DMA. Then channel 3 may go.
    mov al, 3
    call SendCommand
    jb Return
    mov al, 3
    out DmaMask, al
    or bl, bl
    jne WaitForInterrupt
    xor al, al
    out SecondDmaMask, al
    jmps WaitForInterrupt
    Bad:
    mov ah, 9
    Return:
    ret
.endproc

;; The functions that move no data: sends the command, and waits for its end.
;; Out: AH = 0, or what went wrong
.proc RunCommand
    mov al, 2
    call SendCommand
    jb StartTransfer::Return
    ; Falls into <WaitForInterrupt>.
.endproc

;; Waits for the end of a command.
;; Out: AH = 0, or what went wrong
.proc WaitForInterrupt
    cli
    call ReadSwitches
    and al, $40
    in al, InterruptMask
    jne Irq5
    and al, $FB
    jmps PutMask
    Irq5:
    and al, $DF
    PutMask:
    out InterruptMask, al
    sti
    call GetStatusPort
    mov ah, $4B
    mov cx, 48384

    ; Bit 5: it has interrupted. Bit 3: it is busy, and only then this counts. Only formatting a whole drive may take
    ; longer.
    Look:
    in al, dx
    test al, $20
    jne Ended
    test al, 8
    je Look
    loop Look
    dec ah
    jne Look
    cmp byte [Command], 4
    je Look
    TimeOut:
    jmp SendCommand::TimeOut
    Ended:
    call GetEnablePort
    mov al, DISK_QUIET
    out dx, al
    call ReadCompletion
    jb TimeOut
    je StartTransfer::Return
    ; Falls into <ReadError>.
.endproc

;; Asks the controller what went wrong.
;; Out: AH = the error, as <DiskServices> answers it, or $FF when the controller doesn't answer, AL = the length of a
;; corrected error
.proc ReadError
    mov byte [Command], 3
    mov al, DISK_QUIET
    call SendCommand
    jb Failed
    mov di, Command
    mov ax, ds
    mov es, ax

    ; The four bytes go where the command was.
    mov cx, 4
    cld
    NextByte:
    call WaitForRequest
    jb Failed
    in al, dx
    stosb
    loop NextByte
    call ReadCompletion
    jb Failed
    jne Failed
    call CheckChangedAddresses
    jne HaveError
    call ChangeAddressBack

    ; Bits 4 and 5 are the kind, with a pair of bytes in <ErrorCodes>: how many there are, and where they begin.
    HaveError:
    mov ch, [Command]
    mov bl, ch
    and bx, 48
    mov cl, 3
    shr bl, cl
    mov ah, ch
    and ah, $0F
    cs
    cmp ah, [bx+ErrorCodes-ROM_BASE]
    jae Unknown
    inc bx
    cs
    mov bl, [bx+ErrorCodes-ROM_BASE]
    add bl, ah
    cs
    mov ah, [bx+ErrorCodes-ROM_BASE]

    ; An error that was corrected, with a valid address: command $0D tells its length.
    cmp ch, $98
    jne Return
    mov byte [Command], $0D
    mov bh, ah
    mov al, DISK_QUIET
    call SendCommand
    jb Failed
    call WaitForRequest
    jb Failed
    in al, dx
    mov bl, al
    call ReadCompletion
    jb Failed
    jne Failed
    mov ax, bx
    ret
    Unknown:
    mov ah, $BB
    Return:
    ret
    Failed:
    mov ah, $FF
    ret
.endproc

;; Function 1.
;; Out: AL = the last error, AH = 0, or $FF when the controller doesn't answer
.proc ReadStatus
    call ReadError
    cmp ah, $FF
    je ReadError::Return
    mov al, ah
    xor ah, ah
    ret
.endproc

;; Selects the controller, and sends the six bytes of the command block.
;; In: AL = the value for the port of interrupts and DMA, bit 1 for interrupts and bit 0 for DMA
;; Out: AH = 0, or $80 when the controller doesn't take them, carry = set then
;; Keeps: BX, SI, BP
.proc SendCommand
    call GetEnablePort
    out dx, al
    dec dx
    out dx, al
    dec dx
    mov cx, 300
    WaitUntilBusy:
    in al, dx
    test al, 8
    jne Busy
    loop WaitUntilBusy
    TimeOut:
    mov ah, $80
    stc
    Return:
    ret
    Busy:
    mov di, Command
    mov cx, 6
    cld
    NextByte:
    call WaitForRequest
    jb Return

    ; It must want a byte of a command: busy, bit 3, and bit 2, but not bit 1.
    and al, $0E
    xor al, $0C
    jne TimeOut
    xchg di, si
    lodsb
    xchg di, si
    out dx, al
    loop NextByte
    mov ah, 0
    clc
    ret
.endproc

;; Reads the byte that ends a command.
;; Out: carry = set when none came or the controller stays busy after it, zero = clear when the command failed, AH = 0
;; without carry
.proc ReadCompletion
    call WaitForRequest
    mov ah, 0
    jb Return

    ; Bits 1 to 3: busy, and it gives a byte that isn't data.
    and al, $0E
    cmp al, $0E
    jne Bad
    in al, dx
    mov ah, al
    inc dx
    mov cx, 100
    WaitForEnd:
    in al, dx
    and al, 8
    je Ended
    loop WaitForEnd
    Bad:
    stc
    Return:
    ret
    Ended:
    xchg al, ah

    ; Bit 1 of the byte: an error.
    test al, 2
    ret
.endproc

;; Puts the drive's parameters into the sector that is about to replace its first one, unless it is the formatting
;; program that writes it.
.proc KeepParameters
    mov ax, [bp+CallerEs]
    mov bx, [bp+CallerBx]
    mov es, ax

    ; The sector that the formatting program writes.
    es
    cmp word [bx+SectorMark], SAVED_MARK
    je ReadCompletion::Return
    mov ah, [Command]
    mov al, [SectorCount]
    push ax
    mov ax, [SectorNumber]
    push ax
    call LoadParameters
    jb Return
    push ax
    mov ax, [bp+CallerEs]
    mov bx, [bp+CallerBx]
    mov es, ax
    pop ax
    es
    mov [bx+SavedParameters+KindMark], al
    pop ax
    es
    mov [bx+SavedParameters+KindAllCylinders], ax
    pop ax
    es
    mov [bx+SavedParameters+KindErrorLength], al
    es
    mov [bx+SavedParameters+KindErrorLength+1], ah
    pop ax
    es
    mov [bx+SavedParameters+KindPrecompensation], ax
    pop ax
    es
    mov [bx+SavedParameters+KindLowCurrent], ax
    pop ax
    es
    mov [bx+SavedParameters+KindHeads], al
    pop ax
    es
    mov [bx+SavedParameters], ax
    Return:
    pop ax
    mov [SectorNumber], ax
    pop ax
    mov [Command], ah
    mov [SectorCount], al
    ret
.endproc

;; Reads a drive's parameters from its first sector, a byte at a time, and pushes them as <PushParameters> does.
;; In: DriveAndHead = $20 for drive 1, or 0
;; Out: carry = set when there are none, AL = <KindMark>'s byte otherwise, with six words on the stack
;; Keeps: BX, SI, BP
.proc LoadParameters
    ; A sector: cylinder 0, head 0, the first one.
    mov ah, 8
    mov [Command], ah
    xor ax, ax
    mov [SectorNumber], ax
    mov ah, $E0
    and ah, [DriveAndHead]
    mov [DriveAndHead], ah
    inc al
    mov [SectorCount], al

    ; No interrupts, and no DMA.
    mov al, DISK_QUIET
    call SendCommand
    jb Failed
    call WaitForData

    ; DI: the return address. The parameters begin at byte $1AD: the cylinders, the heads, the two first cylinders, the
    ; error's length and the step rate, and the cylinders of all.
    pop di
    mov cx, SavedParameters
    call SkipData
    jb Return
    call ReadDataWord
    jb Return
    push ax
    mov cx, 1
    call SkipData
    jb Drop0
    push ax
    call ReadDataWord
    jb Drop1
    push ax
    call ReadDataWord
    jb Drop2
    push ax
    call ReadDataWord
    jb Drop3
    push ax
    call ReadDataWord
    jb Drop4

    ; Byte $1BD is not 0 if there are parameters.
    push ax
    mov cx, 6
    call SkipData
    jb Drop5
    push ax

    ; The partitions' table, and the sector's mark.
    mov cx, 64
    call SkipData
    jb Drop6
    call ReadDataWord
    jb Drop6
    push ax
    call ReadCompletion
    jb Drop7
    jne Drop7
    pop ax
    cmp ax, BOOT_MARK
    je HaveMark
    cmp ax, SAVED_MARK
    jne Drop6

    ; There are parameters if <KindMark>'s byte isn't 0. Otherwise all words come off the stack again.
    HaveMark:
    pop ax
    or al, al
    jne Return
    push ax
    push ax
    Drop7:
    pop ax
    Drop6:
    pop ax
    Drop5:
    pop ax
    Drop4:
    pop ax
    Drop3:
    pop ax
    Drop2:
    pop ax
    Drop1:
    pop ax
    Drop0:
    pop ax
    stc
    Return:
    push di
    Failed:
    ret
.endproc

;; Skips bytes of a sector.
;; In: CX = how many
;; Out: carry = set when the controller has no more, otherwise AL = the last one, CX = 0
;; Keeps: BX, SI, DI, BP
.proc SkipData
    call WaitForRequest
    jb Return
    in al, dx
    loop SkipData
    Return:
    ret
.endproc

;; Reads a word of a sector.
;; Out: AX = the word, carry = set when the controller has no more
;; Keeps: BX, CX, SI, DI, BP
.proc ReadDataWord
    call WaitForRequest
    jb Return
    in al, dx
    mov ah, al
    call WaitForRequest
    in al, dx
    xchg ah, al
    Return:
    ret
.endproc

;; Waits until the controller gives data, or ends the command.
;; Keeps: BX, SI, DI, BP
.proc WaitForData
    xor cx, cx
    mov ah, $30
    call GetStatusPort

    ; Bit 2 is 0 for data, and with bit 1 set as well a command has ended.
    Look:
    in al, dx
    test al, 4
    je Return
    test al, 2
    jne Return
    loop Look
    dec ah
    jne Look
    Return:
    ret
.endproc

;; Waits until the controller wants or gives a byte.
;; Out: DX = the data port, AL = the status, carry = set when it doesn't, AH = $80 then
;; Keeps: BX, CX, SI, DI, BP
.proc WaitForRequest
    push cx
    mov cx, 64000
    call GetStatusPort

    ; Bit 0: the request. Bit 3: it is still busy.
    Look:
    in al, dx
    test al, 1
    jne Return
    test al, 8
    je Bad
    loop Look
    Bad:
    stc
    mov ah, $80
    Return:
    dec dx
    pop cx
    ret
.endproc

;; Checks how the drives' tracks look.
;; Out: zero = set when the drives themselves look like drives of 17 sectors a track, with bits 4 and 5 of port $322 set
;; Keeps: AX, BX, CX, DX, SI, DI, BP
.proc CheckWholeTracks
    push ax
    push dx
    call ReadSwitches
    not al
    and al, $30
    pop dx
    pop ax
    ret
.endproc

;; Finds a drive's parameters, and pushes them.
;; In: DriveAndHead = $20 for drive 1, or 0, SI = the controller's variables
;; Out: ES:BX = the parameters on the stack, from <AllCylinders> on. <DropParameters> takes them away.
;; Keeps: SI, BP
.proc PushParameters
    ; BX: the return address.
    pop bx

    ; Where the BIOS changes the addresses, a drive has none of its own.
    call CheckChangedAddresses
    je NoneOnDrive
    mov cx, [si+DriveOptions]
    test byte [DriveAndHead], $20
    je HaveOptions
    test cl, NOT_SPLIT
    je HaveOptions
    xchg ch, cl

    ; The drive's first sector has some, unless it was looked for in vain before.
    HaveOptions:
    test cl, FROM_TABLE
    jne FromTable
    call LoadParameters
    jb NoneOnDrive
    mov cx, bx
    Return:
    mov ax, ss
    mov es, ax
    mov bx, sp
    push cx
    ret

    ; From now on the table is used at once.
    NoneOnDrive:
    test byte [DriveAndHead], $20
    je FirstDrive
    test byte [si+DriveOptions], NOT_SPLIT
    je FromTable
    or byte [si+DriveOptions+1], FROM_TABLE
    jmps FromTable
    FirstDrive:
    or byte [si+DriveOptions], FROM_TABLE

    ; The kind, from bits 0 and 1 of port $322 for drive 0, or 2 and 3 for drive 1.
    FromTable:
    call ReadSwitches
    test byte [DriveAndHead], $20
    je HaveKind
    shr al, 1
    shr al, 1
    HaveKind:
    and ax, 3
    mov cl, 4
    shl ax, cl

    ; The first controller's table is where interrupt $41 says, so that another one can take its place.
    mov cx, bx
    push cs
    pop bx
    cmp bh, $C8
    les bx, [DriveTableVector]
    je HaveTable
    push cs
    pop es
    mov bx, WholeTrackDrives-ROM_BASE
    call CheckWholeTracks
    je HaveTable
    mov bx, Drives-ROM_BASE
    HaveTable:
    add bx, ax
    ; Falls into <PushTable>.
.endproc

;; Pushes a drive's parameters from a table.
;; In: ES:BX = the parameters, as <WholeTrackDrives> has them, CX = where to go on
.proc PushTable
    es
    mov ax, [bx]
    push ax
    es
    mov al, [bx+KindHeads]
    push ax
    es
    mov ax, [bx+KindLowCurrent]
    push ax
    es
    mov ax, [bx+KindPrecompensation]
    push ax
    es
    mov ax, [bx+KindErrorLength]
    push ax
    es
    mov ax, [bx+KindAllCylinders]
    push ax
    jmps PushParameters::Return
.endproc

;; Checks if the services have to change addresses.
;; Out: zero = set when the BIOS shows tracks of 27 sectors as ones of 17, and changes each address
;; Keeps: AX, BX, CX, DX, SI, DI, BP
.proc CheckChangedAddresses
    push ax
    push dx
    call ReadSwitches
    not al
    and al, $30
    xor al, $10
    pop dx
    pop ax
    ret
.endproc

;; Reads port $322, or $326 for the second controller. Bits 0 and 1 are drive 0's kind, 2 and 3 drive 1's. Bits 4 and 5
;; say how the tracks look: 3, 17 sectors, which the drive takes care of; 2, 27 sectors, which the BIOS shows as 17; 1,
;; 27 sectors; 0, 27 sectors, which the controller shows as 17. Bit 6 is 1 for IRQ 5, or 0 for IRQ 2, and bit 7 is 0 on
;; an AT.
;; Out: AL = the switches, DX = the port
;; Keeps: AH, BX, CX, SI, DI, BP
.proc ReadSwitches
    push cs
    pop dx
    cmp dh, $C8
    mov dx, DiskSwitches
    je Read
    add dx, 4
    Read:
    in al, dx
    ret
.endproc

;; Finds the status port of the controller that this ROM is for.
;; Out: DX = the port of the controller's status
;; Keeps: AX, BX, CX, SI, DI, BP
.proc GetStatusPort
    push cs
    pop dx
    cmp dh, $C8
    mov dx, DiskStatus
    je Return
    add dx, 4
    Return:
    ret
.endproc

;; Finds the port of interrupts and DMA of the controller that this ROM is for.
;; Out: DX = the port that lets the controller's interrupts and DMA through
;; Keeps: AX, BX, CX, SI, DI, BP
.proc GetEnablePort
    push cs
    pop dx
    cmp dh, $C8
    mov dx, DiskEnable
    je Return
    add dx, 4
    Return:
    ret
.endproc

;; Changes the address in the command block from tracks of 17 sectors to those of 27.
;; Keeps: AX, SI, BP, ES
.proc ChangeAddress
    push es
    push ax
    call PushParameters

    ; The sector's number on the whole drive: its cylinder, times the heads, plus the head, times 17, plus the sector.
    mov cx, [SectorNumber]
    push cx
    mov al, ch
    mov ah, cl
    mov cl, 6
    shr ah, cl
    mov cx, ax
    es
    mov al, [bx+Heads]
    xor ah, ah
    mul cx
    mov dl, [DriveAndHead]
    and dx, 15
    add ax, dx
    mov cx, 17
    mul cx
    pop cx
    and cx, 31
    add ax, cx
    jae HaveSector
    inc dx

    ; Now the sector, the cylinder and the head the other way.
    HaveSector:
    push ax
    es
    mov al, [bx+Heads]
    xor ah, ah
    mov cx, ax
    mov bx, 27
    pop ax
    div bx
    push dx
    xor dx, dx
    div cx
    mov bx, dx
    mov [CylinderNumber], al
    mov cl, 6
    shl ah, cl
    pop dx
    or ah, dl
    mov [SectorNumber], ah
    mov al, [DriveAndHead]
    and al, $F0
    or al, bl
    mov [DriveAndHead], al
    call DropParameters
    pop ax
    pop es
    ret
.endproc

;; Changes the address that <ReadError> got from tracks of 27 sectors to those of 17. The sector counts from 1 then. The
;; head's bits are added to those of the old head, which stay, so the head can be wrong.
;; Keeps: AX, BX, CX, DX, SI, BP, ES
.proc ChangeAddressBack
    push ax
    push bx
    push cx
    push dx
    push es
    call PushParameters
    mov dh, [DriveAndHead]
    and dh, $1F
    mov cl, [SectorNumber]
    mov ch, [CylinderNumber]
    push cx
    push dx
    mov al, ch
    mov ah, cl
    mov cl, 6
    shr ah, cl
    mov cx, ax
    es
    mov al, [bx+Heads]
    xor ah, ah
    mul cx
    pop cx
    mov dl, ch
    add ax, dx
    mov cx, 27
    mul cx
    pop cx
    and cx, 31
    add ax, cx
    jae HaveSector
    inc dx
    HaveSector:
    push ax
    es
    mov al, [bx+Heads]
    xor ah, ah
    mov cx, ax
    mov bx, 17
    pop ax
    div bx
    inc dx
    push dx
    xor dx, dx
    div cx
    mov bx, dx
    mov [CylinderNumber], al
    mov cl, 6
    shl ah, cl
    pop dx
    or ah, dl
    mov [SectorNumber], ah
    mov al, [DriveAndHead]
    or al, bl
    mov [DriveAndHead], al
    call DropParameters
    pop es
    pop dx
    pop cx
    pop bx
    pop ax
    ret
.endproc

;; The errors of <DiskServices> for the controller's codes. First a pair for each kind: how many codes, and where they
;; begin.
ErrorCodes:
    .byte $09, $08
    .byte $0A, $11
    .byte $02, $1B
    .byte $03, $1D

    ; Kind 0, the drive: 0, no error; 1, no index; 2, no end of a seek; 3, a write fault; 4, not ready; 6, no track 0;
    ; 8, it still seeks.
    .byte $00, $20, $40, $20, $80, $00, $20, $00, $40

    ; Kind 1, the data: 0, the sector's address is wrong; 1, its data; 2, no address mark; 4, no such sector; 5, a seek
    ; went wrong; 8, the data were corrected; 9, a bad track.
    .byte $10, $10, $02, $00, $04, $40, $00, $00, $11, $0B

    ; Kind 2, the command: a bad one, and a bad address.
    .byte $01, $02

    ; Kind 3, the controller: its memory, its ROM, and its error correction.
    .byte $20, $20, $10, $00, $00, $00, $00, $00, $00, $00
