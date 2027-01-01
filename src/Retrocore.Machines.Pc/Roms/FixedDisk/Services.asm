; retrocore: style=strict

;; Interrupt $13: the disks' services.

;; Keeps all four controllers, and the disk's interrupt and DMA, from doing anything until the next operation.
;; Keeps: BX, CX, DS
;; Also: DSBL (XTTR83)
.proc QuietControllers
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    mov ah, [PortOffset]
    push ax
    mov byte [PortOffset], 0
    call SetEnablePort
    sub al, al
    out dx, al
    mov byte [PortOffset], 4
    call SetEnablePort
    sub al, al
    out dx, al
    mov byte [PortOffset], 8
    call SetEnablePort
    sub al, al
    out dx, al
    mov byte [PortOffset], 12
    call SetEnablePort
    sub al, al
    out dx, al
    mov al, CHANNEL_3_OFF
    out DmaMask, al
    cli
    in al, InterruptMask
    or al, MASK_DISK
    out InterruptMask, al
    sti
    pop ax
    mov [PortOffset], ah
    pop ds
    ret
.endproc

;; Interrupt $13: the disks' services. Those for diskettes go to <DisketteVector>. All but function 8,
;; <ReadParameters>, keep CX, DX, SI and DI too.
;; In: AH = the function, 0 to $14, DL = the drive: $80 and up for fixed disks, DH = the head, CH = the cylinder, CL =
;;     the sector, from 1, and the cylinder's bits 8 and 9 in bits 6 and 7, AL = the sectors, or the interleave, ES:BX =
;;     the memory
;; Out: carry = set after an error, AH = <DiskResult>, AL = the length of an error that was corrected
;; Keeps: BX, DS, ES
;; Also: DISK_IO (XTTR83)
.proc DiskServices
    cmp dl, $80
    jae FixedDisk
    int $40
    ;; Also: RET_2 (XTTR83)
    Return:
    retf 2                              ; drops the flags that the interrupt saved

    ; A reset goes to the diskettes as well.
    ;; Also: HARD_DISK (XTTR83)
    FixedDisk:
    sti
    or ah, ah
    jnz NotReset
    int $40
    sub ah, ah
    cmp dl, $0080+MOST_DRIVES-1
    ja Return
    ;; Also: A3 (XTTR83)
    NotReset:
    cmp ah, 8
    jnz HasResult
    jmp ReadParameters
    ;; Also: A2 (XTTR83)
    HasResult:
    push bx
    push cx
    push dx
    push ds
    push es
    push si
    push di
    call DoFunction
    push ax
    call QuietControllers
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    mov ah, [DiskResult]
    cmp ah, 1                           ; carry = set for 0
    cmc
    pop di
    pop si
    pop es
    pop ds
    pop dx
    pop cx
    pop bx
    retf 2
.endproc

;; The functions, by AH.
;; Also: M1 (XTTR83)
Functions:
    .word ResetDisks-ROM_BASE
    .word ReadResult-ROM_BASE
    .word ReadSectors-ROM_BASE
    .word WriteSectors-ROM_BASE
    .word VerifySectors-ROM_BASE
    .word FormatTrack-ROM_BASE
    .word FormatBadTrack-ROM_BASE
    .word FormatDrive-ROM_BASE
    .word BadFunction-ROM_BASE          ; <ReadParameters>, which <DiskServices> goes to itself
    .word SetParameters-ROM_BASE
    .word ReadLong-ROM_BASE
    .word WriteLong-ROM_BASE
    .word SeekCylinder-ROM_BASE
    .word ResetDisks-ROM_BASE
    .word ReadBuffer-ROM_BASE
    .word WriteBuffer-ROM_BASE
    .word TestReady-ROM_BASE
    .word Recalibrate-ROM_BASE
    .word TestMemory-ROM_BASE
    .word TestDrive-ROM_BASE
    .word TestController-ROM_BASE

;; The length of <Functions>.
;; Also: M1L (XTTR83)
FUNCTIONS_LENGTH = *-Functions

;; Starts an operation: no error yet, the drive's controller, and the drive and head for it.
;; In: DL = the drive, from 0, DH = the head, DS = <BIOS_DATA>
;; Out: DL = <DriveAndHead>
;; Keeps: AX, BX, CX
;; Also: SETUP_A (XTTR83)
.proc SelectDrive
    mov byte [DiskResult], 0
    push cx
    mov ch, dl

    ; Two drives for each controller, and four ports.
    or dl, 1
    dec dl
    shl dl, 1
    mov [PortOffset], dl
    mov dl, ch
    and dl, 1
    mov cl, 5
    shl dl, cl
    or dl, dh
    mov [DriveAndHead], dl
    pop cx
    ret
.endproc

;; Does a function of <DiskServices>.
;; In: AH = the function; the other registers are as <DiskServices> has them
;; Out: DS = <BIOS_DATA>
;; Also: DISK_IO_CONT (XTTR83)
.proc DoFunction
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    cmp ah, 1
    jnz NotResult
    jmps ReadResult
    nop
    ;; Also: A4 (XTTR83)
    NotResult:
    sub dl, $80
    cmp dl, MAX_DRIVES
    jae BadFunction

    ; All of the command's block but the command.
    call SelectDrive
    dec cl
    mov byte [Command], COMMAND_TEST_READY
    mov [SectorNumber], cl
    mov [CylinderNumber], ch
    mov [SectorCount], al
    mov al, [DriveControlNow]
    mov [ControlNow], al
    push ax
    mov al, ah
    xor ah, ah
    shl ax, 1
    mov si, ax
    cmp ax, FUNCTIONS_LENGTH
    pop ax
    jae BadFunction
    cs
    jmp [si+Functions-ROM_BASE]
.endproc

;; The drives that four controllers have.
;; Also: MAX_FILE (XTTR83)
MAX_DRIVES = 8

;; There is no such function or drive.
;; Out: AL = 0
;; Also: BAD_COMMAND (XTTR83)
.proc BadFunction
    mov byte [DiskResult], ERROR_COMMAND
    mov al, 0
    ret
.endproc

;; Functions 0 and $0D: resets the controller, and gives it the parameters of its drives.
;; Also: DISK_RESET (XTTR83)
.proc ResetDisks
    call SetStatusPort
    out dx, al
    call SetStatusPort
    in al, dx
    and al, STATUS_GIVES
    jz Good
    mov byte [DiskResult], ERROR_RESET
    ret
    ;; Also: DR1 (XTTR83)
    Good:
    jmp SetParameters
.endproc

;; Function 1: how the last operation ended.
;; Out: AL = <DiskResult>, which becomes 0
;; Also: RETURN_STATUS (XTTR83)
.proc ReadResult
    mov al, [DiskResult]
    mov byte [DiskResult], 0
    ret
.endproc

;; Function 2: reads sectors.
;; Also: DISK_READ (XTTR83)
.proc ReadSectors
    mov al, DMA_DISK_READ
    mov byte [Command], COMMAND_READ
    jmp RunWithData
.endproc

;; Function 3: writes sectors.
;; Also: DISK_WRITE (XTTR83)
.proc WriteSectors
    mov al, DMA_DISK_WRITE
    mov byte [Command], COMMAND_WRITE
    jmp RunWithData
.endproc

;; Function 4: checks sectors without reading them to memory.
;; Also: DISK_VERF (XTTR83)
.proc VerifySectors
    mov byte [Command], COMMAND_VERIFY
    jmp RunWithoutData
.endproc

;; Function 5: formats a track.
;; Also: FMT_TRK (XTTR83)
.proc FormatTrack
    mov byte [Command], COMMAND_FORMAT_TRACK
    jmps RunFormat
.endproc

;; Function 6: formats a track and marks it as bad.
;; Also: FMT_BAD (XTTR83)
.proc FormatBadTrack
    mov byte [Command], COMMAND_FORMAT_BAD_TRACK
    jmps RunFormat
.endproc

;; Function 7: formats the drive from a track on.
;; Also: FMT_DRV (XTTR83)
.proc FormatDrive
    mov byte [Command], COMMAND_FORMAT_DRIVE
    ; Falls into <RunFormat>.
.endproc

;; Runs a command that formats, from the track's first sector.
;; Also: FMT_CONT (XTTR83)
.proc RunFormat
    mov al, [SectorNumber]
    and al, $C0
    mov [SectorNumber], al
    jmp RunWithoutData
.endproc

;; Function 8: what a drive has. The last cylinder is kept for tests, and isn't in it.
;; Out: carry = set when there is no such drive, and then AH = <ERROR_PARAMETERS>, AL = 0, CX = 0, DX = 0; otherwise
;;     CH and bits 6 and 7 of CL = the last cylinder, bits 0 to 5 of CL = the sectors of a track, DH = the last head,
;;     DL = <DriveCount>, AX = 0
;; Keeps: BX, DS, ES
;; Also: GET_PARM (XTTR83), GET_PARM_N (XTTR83)
.proc ReadParameters
    push ds
    push es
    push bx
    sub ax, ax
    mov ds, ax
    les bx, [DriveTableVector]
    mov ax, BIOS_DATA
    mov ds, ax
    sub dl, $80
    cmp dl, MAX_DRIVES
    jae Failed
    call SelectDrive
    call FindParameters
    jc Failed
    add bx, ax
    es
    mov ax, [bx]                        ; <Cylinders>
    sub ax, 2
    mov ch, al
    and ax, $0300
    shr ax, 1
    shr ax, 1
    or al, SECTORS
    mov cl, al
    es
    mov dh, [bx+Heads]
    dec dh
    mov dl, [DriveCount]
    sub ax, ax
    ;; Also: G5 (XTTR83)
    Done:
    pop bx
    pop es
    pop ds
    retf 2
    ;; Also: G4 (XTTR83)
    Failed:
    mov byte [DiskResult], ERROR_PARAMETERS
    mov ah, ERROR_PARAMETERS
    sub al, al
    sub dx, dx
    sub cx, cx
    stc
    jmps Done
.endproc

;; The parameters of a drive, in the order from <Cylinders> on.
;; Parameters:
;;     cylinders = the cylinders
;;     heads = the heads
;;     lowCurrent = the first cylinder that is written with less current
;;     precompensation = the first cylinder with precompensation
;;     control = the <DriveControl>
.macro Drive cylinders, heads, lowCurrent, precompensation, control
    .word cylinders
    .byte heads
    .word lowCurrent, precompensation
    .byte 11, control, 12, 180, 40
    .byte 0, 0, 0, 0
.endmacro

;; The four kinds of drives that the switches choose from.
;; Also: FD_TBL (XTTR83)
DriveTable:
    Drive 306, 2, 306, 0, 0             ; 5 MB
    Drive 375, 8, 375, 0, 5             ; 26 MB
    Drive 306, 6, 128, 256, 5           ; 16 MB
    Drive 306, 4, 306, 0, 5             ; 10 MB, the XT's own

;; Function 9: gives the controller the parameters of both its drives.
;; Also: INIT_DRV (XTTR83)
.proc SetParameters
    mov byte [Command], COMMAND_SET_PARAMETERS
    mov byte [DriveAndHead], 0
    call SetDriveParameters
    jc Done
    mov byte [Command], COMMAND_SET_PARAMETERS
    mov byte [DriveAndHead], %00100000
    call SetDriveParameters
    ;; Also: INIT_DRV_OUT (XTTR83)
    Done:
    ret
.endproc

;; Gives the controller the parameters of a drive, the high byte of a word first.
;; In: DS = <BIOS_DATA>, DriveAndHead = the drive
;; Out: carry = set after an error, and <DiskResult>
;; Also: INIT_DRV_R (XTTR83)
.proc SetDriveParameters
    sub al, al
    call SendCommand
    jnc FindThem
    ret
    ;; Also: B1 (XTTR83)
    FindThem:
    push ds
    sub ax, ax
    mov ds, ax
    les bx, [DriveTableVector]
    pop ds
    call FindParameters
    jc Failed
    add bx, ax
    mov di, Cylinders+1
    call SendParameter
    jc Failed
    mov di, Cylinders
    call SendParameter
    jc Failed
    mov di, Heads
    call SendParameter
    jc Failed
    mov di, LowCurrent+1
    call SendParameter
    jc Failed
    mov di, LowCurrent
    call SendParameter
    jc Failed
    mov di, Precompensation+1
    call SendParameter
    jc Failed
    mov di, Precompensation
    call SendParameter
    jc Failed
    mov di, ErrorLength
    call SendParameter
    jc Failed
    mov di, DriveControl
    es
    mov al, [bx+di]
    mov [DriveControlNow], al

    ; The byte that ends the command.
    sub cx, cx
    ;; Also: B5 (XTTR83)
    Wait:
    call SetStatusPort
    in al, dx
    test al, STATUS_GIVES
    jnz ReadEnd
    loop Wait
    ;; Also: B3 (XTTR83)
    Failed:
    mov byte [DiskResult], ERROR_PARAMETERS
    stc
    ret
    ;; Also: B6 (XTTR83)
    ReadEnd:
    call SetDataPort
    in al, dx
    and al, STATUS_GIVES                ; an error
    jnz Failed
    ret
.endproc

;; Gives the controller a byte of a drive's parameters.
;; In: ES:BX = the parameters, DI = which byte
;; Out: carry = set when the controller doesn't take it
;; Keeps: BX, CX, DI
;; Also: INIT_DRV_S (XTTR83)
.proc SendParameter
    call WaitForRequest
    jc Done
    call SetDataPort
    es
    mov al, [bx+di]
    out dx, al
    ;; Also: D1 (XTTR83)
    Done:
    ret
.endproc

;; Function $0A: reads sectors with their checks, 516 bytes each.
;; Also: RD_LONG (XTTR83)
.proc ReadLong
    call CheckLong
    jc DataTooLong
    mov byte [Command], COMMAND_READ_LONG
    mov al, DMA_DISK_READ
    jmps RunWithData
.endproc

;; Function $0B: writes sectors with their checks.
;; Also: WR_LONG (XTTR83)
.proc WriteLong
    call CheckLong
    jc DataTooLong
    mov byte [Command], COMMAND_WRITE_LONG
    mov al, DMA_DISK_WRITE
    jmps RunWithData
.endproc

;; 128 sectors of 516 bytes are more than 64K.
;; Out: carry = set when there are 128 or more
;; Keeps: AH, BX, CX, DX
;; Also: CHK_LONG (XTTR83)
.proc CheckLong
    mov al, [SectorCount]
    cmp al, 128
    cmc
    ret
.endproc

;; Function $0C: moves the heads to a cylinder.
;; Also: DISK_SEEK (XTTR83)
.proc SeekCylinder
    mov byte [Command], COMMAND_SEEK
    jmps RunWithoutData
.endproc

;; Function $0E: reads the controller's sector buffer.
;; Also: RD_BUFF (XTTR83)
.proc ReadBuffer
    mov byte [Command], COMMAND_READ_BUFFER
    mov byte [SectorCount], 1
    mov al, DMA_DISK_READ
    jmps RunWithData
.endproc

;; Function $0F: writes the controller's sector buffer.
;; Also: WR_BUFF (XTTR83)
.proc WriteBuffer
    mov byte [Command], COMMAND_WRITE_BUFFER
    mov byte [SectorCount], 1
    mov al, DMA_DISK_WRITE
    jmps RunWithData
.endproc

;; Function $10: sees whether the drive is ready.
;; Also: TST_RDY (XTTR83)
.proc TestReady
    mov byte [Command], COMMAND_TEST_READY
    jmps RunWithoutData
.endproc

;; Function $11: moves the heads to cylinder 0.
;; Also: HDISK_RECAL (XTTR83)
.proc Recalibrate
    mov byte [Command], COMMAND_RECALIBRATE
    jmps RunWithoutData
.endproc

;; Function $12: tests the controller's memory.
;; Also: RAM_DIAG (XTTR83)
.proc TestMemory
    mov byte [Command], COMMAND_TEST_MEMORY
    jmps RunWithoutData
.endproc

;; Function $13: tests the drive.
;; Also: CHK_DRV (XTTR83)
.proc TestDrive
    mov byte [Command], COMMAND_TEST_DRIVE
    jmps RunWithoutData
.endproc

;; Function $14: tests the controller.
;; Also: CNTLR_DIAG (XTTR83)
.proc TestController
    mov byte [Command], COMMAND_TEST_CONTROLLER
    ; Falls into <RunWithoutData>.
.endproc

;; Runs <Command> without DMA.
;; Out: AL = the length of an error that was corrected, DiskResult = the error, 0 for none
;; Also: NDMA_OPN (XTTR83)
.proc RunWithoutData
    mov al, ENABLE_INTERRUPT
    call SendCommand
    jc RunWithData::CheckResult
    jmps RunWithData::LetInterrupt
.endproc

;; The data can't go by DMA at once.
;; Also: G8 (XTTR83)
.proc DataTooLong
    mov byte [DiskResult], ERROR_64K
    ret
.endproc

;; Runs <Command> with DMA.
;; In: AL = <DMA_DISK_READ> or <DMA_DISK_WRITE>, ES:BX = the memory
;; Out: AL = the length of an error that was corrected, DiskResult = the error, 0 for none
;; Also: DMA_OPN (XTTR83)
.proc RunWithData
    call SetDma
    jc DataTooLong
    mov al, ENABLE_BOTH
    call SendCommand
    jc CheckResult
    mov al, CHANNEL_3_ON
    out DmaMask, al
    ;; Also: G3 (XTTR83)
    LetInterrupt:
    in al, InterruptMask
    and al, ~MASK_DISK&$FF
    out InterruptMask, al
    call WaitForEnd
    ;; Also: G11 (XTTR83)
    CheckResult:
    call ReadError
    ret
.endproc

;; Selects the controller, and gives it the six bytes of <Command>'s block.
;; In: AL = what <DiskEnable> lets through, DS = <BIOS_DATA>
;; Out: carry = set when the controller doesn't take them, and <DiskResult>
;; Keeps: BX
;; Also: COMMAND (XTTR83)
.proc SendCommand
    mov si, Command
    call SetSwitchPort
    out dx, al
    call SetEnablePort
    out dx, al
    sub cx, cx
    call SetStatusPort
    ;; Also: WAIT_BUSY (XTTR83)
    Wait:
    in al, dx
    and al, $0F
    cmp al, WANTS_COMMAND
    je Send
    loop Wait
    mov byte [DiskResult], ERROR_TIME_OUT
    stc
    ret
    ;; Also: C1 (XTTR83)
    Send:
    cld
    mov cx, 6
    ;; Also: CM3 (XTTR83)
    NextByte:
    call SetDataPort
    lodsb
    out dx, al
    loop NextByte

    ; A controller that asks for a byte more now hasn't taken them all. It may not ask for anything yet.
    call SetStatusPort
    in al, dx
    test al, STATUS_REQUEST
    jz Done                             ; TEST has cleared carry
    mov byte [DiskResult], ERROR_CONTROLLER
    stc
    ;; Also: CM7 (XTTR83)
    Done:
    ret
.endproc

;; After an error, asks the controller what it was. It answers four bytes: in the first one, bits 4 and 5 are the kind
;; of error, and bits 0 to 3 its number.
;; In: DS = <BIOS_DATA>
;; Out: AL = the length of an error that was corrected, DiskResult = the error, 0 for none
;; Also: ERROR_CHK (XTTR83)
.proc ReadError
    mov al, [DiskResult]
    or al, al
    jnz Ask
    ret

    ; The same segment as DS.
    ;; Also: G21 (XTTR83)
    Ask:
    mov ax, BIOS_DATA
    mov es, ax
    sub ax, ax
    mov di, ax
    mov byte [Command], COMMAND_SENSE
    sub al, al
    call SendCommand
    jc NoAnswer
    mov cx, 4
    ;; Also: G22 (XTTR83)
    NextByte:
    call WaitForRequest
    jc Failed
    call SetDataPort
    in al, dx
    es
    mov [di+Command], al
    inc di
    call SetStatusPort
    loop NextByte
    call WaitForRequest
    jc Failed
    call SetDataPort
    in al, dx
    test al, STATUS_GIVES               ; an error again
    jz HaveError
    ;; Also: SENSE_ABORT (XTTR83)
    NoAnswer:
    mov byte [DiskResult], ERROR_SENSE
    ;; Also: G24 (XTTR83)
    Failed:
    stc
    ret

    ;; The code for each kind of error.
    ;; Also: T_0 (XTTR83)
    Kinds:
    .word DriveError-ROM_BASE
    .word DataError-ROM_BASE
    .word CommandError-ROM_BASE
    .word TestError-ROM_BASE
    ;; Also: STAT_ERR (XTTR83)
    HaveError:
    es
    mov bl, [Command]
    mov al, bl
    and al, $0F
    and bl, $30
    sub bh, bh
    mov cl, 3
    shr bx, cl
    cs
    jmp [bx+Kinds-ROM_BASE]

    ;; The results for errors of the drive.
    ;; Also: TYPE0_TABLE (XTTR83)
    DriveResults:
    .byte 0, ERROR_CONTROLLER, ERROR_SEEK, ERROR_CONTROLLER, ERROR_TIME_OUT
    .byte 0, ERROR_CONTROLLER, 0, ERROR_SEEK
    ;; Also: TYPE0_LEN (XTTR83)
    DRIVE_RESULTS_LENGTH = *-DriveResults

    ;; The results for errors of the data. Number 8 is the one that the controller corrects.
    ;; Also: TYPE1_TABLE (XTTR83)
    DataResults:
    .byte ERROR_DATA, ERROR_DATA, ERROR_NO_MARK, 0, ERROR_NO_SECTOR
    .byte ERROR_SEEK, 0, 0, ERROR_CORRECTED, ERROR_BAD_TRACK
    ;; Also: TYPE1_LEN (XTTR83)
    DATA_RESULTS_LENGTH = *-DataResults

    ;; The results for errors of the command.
    ;; Also: TYPE2_TABLE (XTTR83)
    CommandResults:
    .byte ERROR_COMMAND, ERROR_NO_MARK
    ;; Also: TYPE2_LEN (XTTR83)
    COMMAND_RESULTS_LENGTH = *-CommandResults

    ;; The results for the controller's tests of itself.
    ;; Also: TYPE3_TABLE (XTTR83)
    TestResults:
    .byte ERROR_CONTROLLER, ERROR_CONTROLLER, ERROR_DATA
    ;; Also: TYPE3_LEN (XTTR83)
    TEST_RESULTS_LENGTH = *-TestResults
    ;; Also: TYPE_0 (XTTR83)
    DriveError:
    mov bx, DriveResults-ROM_BASE
    cmp al, DRIVE_RESULTS_LENGTH
    jae Unknown
    cs
    xlat
    mov [DiskResult], al
    ret
    ;; Also: TYPE_1 (XTTR83)
    DataError:
    mov bx, DataResults-ROM_BASE
    mov cx, ax
    cmp al, DATA_RESULTS_LENGTH
    jae Unknown
    cs
    xlat
    mov [DiskResult], al

    ; Ask for the length of the error that was corrected, and for a bad track as well.
    and cl, 8
    cmp cl, 8
    jne HaveLength
    mov byte [Command], COMMAND_READ_ERROR_LENGTH
    sub al, al
    call SendCommand
    jc HaveLength
    call WaitForRequest
    jc HaveLength
    call SetDataPort
    in al, dx
    mov cl, al
    call WaitForRequest
    jc HaveLength
    call SetDataPort
    in al, dx
    test al, %00000001
    jz HaveLength
    mov byte [DiskResult], ERROR_CONTROLLER
    stc
    ;; Also: G30 (XTTR83)
    HaveLength:
    mov al, cl
    ret
    ;; Also: TYPE_2 (XTTR83)
    CommandError:
    mov bx, CommandResults-ROM_BASE
    cmp al, COMMAND_RESULTS_LENGTH
    jae Unknown
    cs
    xlat
    mov [DiskResult], al
    ret
    ;; Also: TYPE_3 (XTTR83)
    TestError:
    mov bx, TestResults-ROM_BASE
    cmp al, TEST_RESULTS_LENGTH
    jae Unknown
    cs
    xlat
    mov [DiskResult], al
    ret
    ;; Also: UNDEF_ERR_L (XTTR83)
    Unknown:
    mov byte [DiskResult], ERROR_UNKNOWN
    ret
.endproc

;; Waits until the controller wants a byte or gives one.
;; In: DS = <BIOS_DATA>
;; Out: carry = set when it never does, and <DiskResult>, DX = <DiskStatus>, from <PortOffset> on
;; Keeps: AH, BX, CX
;; Also: HD_WAIT_REQ (XTTR83)
.proc WaitForRequest
    push cx
    sub cx, cx
    call SetStatusPort
    ;; Also: L1 (XTTR83)
    Wait:
    in al, dx
    test al, STATUS_REQUEST
    jnz Done                            ; TEST has cleared carry
    loop Wait
    mov byte [DiskResult], ERROR_TIME_OUT
    stc
    ;; Also: L2 (XTTR83)
    Done:
    pop cx
    ret
.endproc

;; Sets the DMA controller's channel 3 up for <SectorCount> sectors.
;; In: AL = <DMA_DISK_READ> or <DMA_DISK_WRITE>, ES:BX = the memory, DS = <BIOS_DATA>
;; Out: carry = set when the data crosses a boundary of 64K, or for more than 128 sectors
;; Keeps: BX, CX, DX
;; Also: DMA_SETUP (XTTR83)
.proc SetDma
    push ax
    mov al, [SectorCount]
    cmp al, 128+1
    pop ax
    jb Fits
    stc
    ret
    ;; Also: J1 (XTTR83)
    Fits:
    push cx
    cli
    out DmaByteOrder, al
    push ax                             ; time for the DMA controller
    pop ax
    out DmaMode, al

    ; ES*16+BX: the low 16 bits, and the page in CH.
    mov ax, es
    mov cl, 4
    rol ax, cl
    mov ch, al
    and al, $F0
    add ax, bx
    jnc HavePage
    inc ch
    ;; Also: J33 (XTTR83)
    HavePage:
    push ax
    out DmaAddress3, al
    mov al, ah
    out DmaAddress3, al
    mov al, ch
    and al, $0F
    out DmaPage3, al

    ; 512 bytes a sector, or 516 with the check, less 1.
    mov al, [SectorCount]
    shl al, 1
    dec al
    mov ah, al
    mov al, $FF
    push ax
    mov al, [Command]
    cmp al, COMMAND_READ_LONG
    je Long
    cmp al, COMMAND_WRITE_LONG
    je Long
    pop ax
    jmps HaveCount
    ;; Also: ADD4 (XTTR83)
    Long:
    pop ax
    mov ax, 512+4
    push bx
    sub bh, bh
    mov bl, [SectorCount]
    push dx
    mul bx
    pop dx
    pop bx
    dec ax
    ;; Also: J20 (XTTR83)
    HaveCount:
    push ax
    out DmaCount3, al
    mov al, ah
    out DmaCount3, al
    sti
    pop cx
    pop ax
    add ax, cx                          ; carry = set when the last address is in the next 64K
    pop cx
    ret
.endproc

;; Waits until the controller interrupts, for as long as the drive's parameters say, and reads how the command ended.
;; <DiskInterrupt> has nothing to do with it: this looks at <DiskStatus>.
;; In: DS = <BIOS_DATA>
;; Out: DiskResult = 0, or something else after an error, which <ReadError> then finds
;; Keeps: BX, CX, SI, ES
;; Also: WAIT_INT (XTTR83)
.proc WaitForEnd
    sti
    push bx
    push cx
    push es
    push si
    push ds
    sub ax, ax
    mov ds, ax
    les si, [DriveTableVector]
    pop ds

    ; The limits are the same for all kinds, and come from the first one.
    sub bh, bh
    es
    mov bl, [si+TimeLimit]
    mov ah, [Command]
    cmp ah, COMMAND_FORMAT_DRIVE
    jnz NotFormat
    es
    mov bl, [si+FormatTimeLimit]
    jmps HaveLimit
    ;; Also: W5 (XTTR83)
    NotFormat:
    cmp ah, COMMAND_TEST_DRIVE
    jnz HaveLimit
    es
    mov bl, [si+TestTimeLimit]
    ;; Also: W4 (XTTR83)
    HaveLimit:
    sub cx, cx
    ;; Also: W1 (XTTR83)
    Wait:
    call SetStatusPort
    in al, dx
    and al, STATUS_INTERRUPT
    cmp al, STATUS_INTERRUPT
    jz Interrupted
    loop Wait
    dec bx
    jnz Wait
    mov byte [DiskResult], ERROR_TIME_OUT
    ;; Also: W2 (XTTR83)
    Interrupted:
    call SetDataPort
    in al, dx
    and al, STATUS_GIVES
    or [DiskResult], al                 ; not 0, so that <ReadError> asks what it was
    call SetEnablePort
    xor al, al
    out dx, al
    pop si
    pop es
    pop cx
    pop bx
    ret
.endproc

;; Interrupt $0D, the controller's: turns it and the DMA off.
;; Keeps: AX
;; Also: HD_INT (XTTR83)
.proc DiskInterrupt
    push ax
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov al, CHANNEL_3_OFF
    out DmaMask, al
    in al, InterruptMask
    or al, MASK_DISK
    out InterruptMask, al
    pop ax
    iret
.endproc

;; In: DS = <BIOS_DATA>
;; Out: DX = <DiskData>, from <PortOffset> on
;; Keeps: AX
;; Also: PORT_0 (XTTR83)
.proc SetDataPort
    mov dx, DiskData
    push ax
    sub ah, ah
    mov al, [PortOffset]
    add dx, ax
    pop ax
    ret
.endproc

;; In: DS = <BIOS_DATA>
;; Out: DX = <DiskStatus>, from <PortOffset> on
;; Keeps: AX
;; Also: PORT_1 (XTTR83)
.proc SetStatusPort
    call SetDataPort
    inc dx
    ret
.endproc

;; In: DS = <BIOS_DATA>
;; Out: DX = <DiskSwitches>, from <PortOffset> on
;; Keeps: AX
;; Also: PORT_2 (XTTR83)
.proc SetSwitchPort
    call SetStatusPort
    inc dx
    ret
.endproc

;; In: DS = <BIOS_DATA>
;; Out: DX = <DiskEnable>, from <PortOffset> on
;; Keeps: AX
;; Also: PORT_3 (XTTR83)
.proc SetEnablePort
    call SetSwitchPort
    inc dx
    ret
.endproc

;; Reads from the switches which of <DriveTable>'s kinds a drive is: bits 2 and 3 are the first drive's, and 0 and 1 the
;; second one's.
;; In: DS = <BIOS_DATA>, DriveAndHead = the drive
;; Out: AX = where the drive's parameters are in the table, carry = set when the controller gives a byte, as it does
;;     only after an error
;; Keeps: BX
;; Also: SW2_OFFS (XTTR83)
.proc FindParameters
    call SetSwitchPort
    in al, dx
    push ax
    call SetStatusPort
    in al, dx
    and al, STATUS_GIVES
    pop ax
    jnz Failed
    mov ah, [DriveAndHead]
    and ah, %00100000
    jnz HaveKind
    shr al, 1
    shr al, 1
    ;; Also: SW2_OFFS_A (XTTR83)
    HaveKind:
    and al, 3
    mov cl, 4
    shl al, cl                          ; 16 bytes each
    sub ah, ah
    ret
    ;; Also: NOT_DRV (XTTR83)
    Failed:
    stc
    ret
.endproc

;; When the ROM was finished.
ReleaseDate:
    .byte "08/16/82"
    .res $C9FFF-*, $FF

;; Makes the sum of the ROM's bytes 0, with the bytes before it.
RomChecksum:
    .byte $C9
