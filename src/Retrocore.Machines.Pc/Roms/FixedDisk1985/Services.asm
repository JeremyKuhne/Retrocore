; retrocore: style=strict

;; Interrupt $13: the disks' services.

;; Keeps all four controllers, and the disk's interrupt and DMA, from doing anything until the next operation.
;; Keeps: BX, CX, DS
;; Also: DSBL (XTTR83)
.proc QuietControllers
    sub al, al
    mov dx, DiskEnable
    cli
    out dx, al
    add dx, 4                           ; the next controller's
    out dx, al
    add dx, 4
    out dx, al
    add dx, 4
    out dx, al
    mov al, CHANNEL_3_OFF
    out DmaMask, al
    in al, InterruptMask
    or al, MASK_DISK
    out InterruptMask, al
    sti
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
    push bp
    mov bp, sp
    sub sp, 8                           ; <COMMAND_SPACE>
    push bx
    push cx
    push dx
    push ds
    push es
    push si
    push di
    mov si, BIOS_DATA
    mov ds, si
    call DoFunction
    push ax
    call QuietControllers
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    mov ah, [DiskResult]
    pop di
    pop si
    pop es
    pop ds
    pop dx
    pop cx
    pop bx
    add sp, 8                           ; <COMMAND_SPACE>
    pop bp
    cmp ah, 1                           ; carry = set for 0, and then only for an error
    cmc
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

;; Does a function of <DiskServices>.
;; In: AH = the function, DS = <BIOS_DATA>, BP = the end of the command; the other registers are as <DiskServices> has
;;     them
;; Also: DISK_IO_CONT (XTTR83)
.proc DoFunction
    cmp ah, 1
    jz ReadResult
    sub dl, $80
    cmp dl, MAX_DRIVES
    jae BadFunction
    mov byte [DiskResult], 0

    ; All of the command but its first byte.
    dec cl
    mov byte [bp+Command], COMMAND_TEST_READY
    mov [bp+SectorNumber], cl
    mov [bp+CylinderNumber], ch
    mov [bp+SectorCount], al
    mov al, [DriveControlNow]
    mov [bp+ControlNow], al

    ; Two drives for each controller, and four ports.
    mov ch, dl
    or dl, 1
    dec dl
    shl dl, 1
    mov [PortOffset], dl
    mov dl, ch
    and dl, 1
    mov cl, 5
    shl dl, cl
    or dl, dh
    mov [bp+DriveAndHead], dl
    mov cx, ax
    mov cl, ch
    xor ch, ch
    shl cx, 1
    mov si, cx
    cmp cx, 42                          ; <FUNCTIONS_LENGTH>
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
    call SetDataPort
    inc dx                              ; <DiskStatus>
    out dx, al
    jmps *+2                            ; time for the controller
    jmps *+2
    jmps *+2
    in al, dx
    and al, STATUS_ALL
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
    mov byte [bp+Command], COMMAND_READ
    jmp RunWithData
.endproc

;; Function 3: writes sectors.
;; Also: DISK_WRITE (XTTR83)
.proc WriteSectors
    mov al, DMA_DISK_WRITE
    mov byte [bp+Command], COMMAND_WRITE
    jmp RunWithData
.endproc

;; Function 4: checks sectors without reading them to memory.
;; Also: DISK_VERF (XTTR83)
.proc VerifySectors
    mov byte [bp+Command], COMMAND_VERIFY
    jmp RunWithoutData
.endproc

;; Function 5: formats a track.
;; Also: FMT_TRK (XTTR83)
.proc FormatTrack
    mov byte [bp+Command], COMMAND_FORMAT_TRACK
    jmps RunFormat
.endproc

;; Function 6: formats a track and marks it as bad.
;; Also: FMT_BAD (XTTR83)
.proc FormatBadTrack
    mov byte [bp+Command], COMMAND_FORMAT_BAD_TRACK
    jmps RunFormat
.endproc

;; Function 7: formats the drive from a track on.
;; Also: FMT_DRV (XTTR83)
.proc FormatDrive
    mov byte [bp+Command], COMMAND_FORMAT_DRIVE
    ; Falls into <RunFormat>.
.endproc

;; Runs a command that formats, from the track's first sector.
;; Also: FMT_CONT (XTTR83)
.proc RunFormat
    and byte [bp+SectorNumber], $C0
    jmp RunWithoutData
.endproc

;; Function 8: what a drive has. The last cylinder is kept for tests, and isn't in it.
;; Out: carry = set when DL is $88 or more, and then AH = <ERROR_PARAMETERS>, AL = 0, CX = 0, DX = 0; otherwise CH and
;;     bits 6 and 7 of CL = the last cylinder, bits 0 to 5 of CL = the sectors of a track, DH = the last head, DL =
;;     <DriveCount>, AX = 0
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
    mov byte [DiskResult], 0

    ; The controller's ports, and the drive's kind from its switches, as <SetDriveParameters> has it.
    mov ch, dl
    or dl, 1
    dec dl
    shl dl, 1
    mov [PortOffset], dl
    mov dl, ch
    and dl, 1
    mov ah, dl
    call SetDataPort
    inc dx
    inc dx                              ; <DiskSwitches>
    in al, dx
    cmp ah, 0
    jnz HaveKind
    shr al, 1
    shr al, 1
    ;; Also: G0 (FDATR86)
    HaveKind:
    and al, 3
    mov cl, 4
    shl al, cl                          ; 16 bytes each
    sub ah, ah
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

;; The parameters of a drive, in the order from <Cylinders> on. The last four bytes are for programs, and nothing here
;; reads them.
;; Parameters:
;;     cylinders = the cylinders
;;     heads = the heads
;;     lowCurrent = the first cylinder that is written with less current
;;     precompensation = the first cylinder with precompensation
;;     time = the <TimeLimit>
;;     format = the <FormatTimeLimit>
;;     test = the <TestTimeLimit>
;;     landing = the cylinder where the heads rest when the power is off
.macro Drive cylinders, heads, lowCurrent, precompensation, time, format, test, landing
    .word cylinders
    .byte heads
    .word lowCurrent, precompensation
    .byte 11, 5, time, format, test
    .word landing
    .byte SECTORS, 0
.endmacro

;; The four kinds of drives that the switches choose from.
;; Also: FD_TBL (XTTR83)
DriveTable:
    Drive 306, 4, 306, 0, 16, 192, 40, 306        ; 10 MB
    Drive 612, 4, 612, 0, 40, 224, 66, 663        ; 20 MB
    Drive 615, 4, 615, 300, 40, 224, 66, 615      ; 20 MB, the XT of 1986's own
    Drive 306, 8, 306, 128, 40, 224, 66, 336      ; 20 MB

;; Function 9: gives the controller the parameters of both its drives.
;; Also: INIT_DRV (XTTR83)
.proc SetParameters
    mov byte [bp+Command], COMMAND_SET_PARAMETERS
    mov byte [bp+DriveAndHead], 0
    call SetDriveParameters
    jc Done
    mov byte [bp+Command], COMMAND_SET_PARAMETERS
    mov byte [bp+DriveAndHead], %00100000
    call SetDriveParameters
    ;; Also: INIT_DRV_OUT (XTTR83)
    Done:
    ret
.endproc

;; Gives the controller the parameters of a drive, the high byte of a word first.
;; In: DS = <BIOS_DATA>, BP = the end of the command, which has the drive in <DriveAndHead>
;; Out: carry = set after an error, and <DiskResult>
;; Also: INIT_DRV_R (XTTR83)
.proc SetDriveParameters
    sub al, al
    call SendCommand
    jnc FindThem
    ret
    ;; Also: B1 (XTTR83)
    FindThem:
    mov cx, ds
    sub ax, ax
    mov ds, ax
    les bx, [DriveTableVector]
    mov ds, cx

    ; The switches say which of <DriveTable>'s kinds a drive is: bits 2 and 3 are the first drive's, and 0 and 1 the
    ; second one's.
    inc dx
    inc dx                              ; <DiskSwitches>
    in al, dx
    mov ah, [bp+DriveAndHead]
    and ah, %00100000
    jnz HaveKind
    shr al, 1
    shr al, 1
    ;; Also: SW2_OFFS_A (XTTR83), B2 (FDATR86)
    HaveKind:
    and al, 3
    mov cl, 4
    shl al, cl                          ; 16 bytes each
    sub ah, ah
    add bx, ax
    mov ah, WANTS_DATA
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
    mov ah, GIVES_END
    ;; Also: B5 (XTTR83)
    Wait:
    call WaitForState
    jnc ReadEnd
    loop Wait
    ;; Also: B3 (XTTR83)
    Failed:
    mov byte [DiskResult], ERROR_PARAMETERS
    stc
    ret
    ;; Also: B6 (XTTR83)
    ReadEnd:
    dec dx                              ; <DiskData>
    in al, dx
    and al, STATUS_GIVES                ; an error
    jnz Failed
    ret
.endproc

;; Gives the controller a byte of a drive's parameters.
;; In: ES:BX = the parameters, DI = which byte, AH = <WANTS_DATA>
;; Out: carry = set when the controller doesn't take it
;; Keeps: AH, BX, CX, DI
;; Also: INIT_DRV_S (XTTR83)
.proc SendParameter
    call WaitForState
    jc Done
    dec dx                              ; <DiskData>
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
    mov byte [bp+Command], COMMAND_READ_LONG
    mov al, DMA_DISK_READ
    jmps RunWithData
.endproc

;; Function $0B: writes sectors with their checks.
;; Also: WR_LONG (XTTR83)
.proc WriteLong
    call CheckLong
    jc DataTooLong
    mov byte [bp+Command], COMMAND_WRITE_LONG
    mov al, DMA_DISK_WRITE
    jmps RunWithData
.endproc

;; 128 sectors of 516 bytes are more than 64K.
;; Out: carry = set when there are 128 or more
;; Keeps: AH, BX, CX, DX
;; Also: CHK_LONG (XTTR83)
.proc CheckLong
    mov al, [bp+SectorCount]
    cmp al, 128
    cmc
    ret
.endproc

;; Function $0C: moves the heads to a cylinder.
;; Also: DISK_SEEK (XTTR83)
.proc SeekCylinder
    mov byte [bp+Command], COMMAND_SEEK
    jmps RunWithoutData
.endproc

;; Function $0E: reads the controller's sector buffer.
;; Also: RD_BUFF (XTTR83)
.proc ReadBuffer
    mov byte [bp+Command], COMMAND_READ_BUFFER
    mov byte [bp+SectorCount], 1
    mov al, DMA_DISK_READ
    jmps RunWithData
.endproc

;; Function $0F: writes the controller's sector buffer.
;; Also: WR_BUFF (XTTR83)
.proc WriteBuffer
    mov byte [bp+Command], COMMAND_WRITE_BUFFER
    mov byte [bp+SectorCount], 1
    mov al, DMA_DISK_WRITE
    jmps RunWithData
.endproc

;; Function $10: sees whether the drive is ready.
;; Also: TST_RDY (XTTR83)
.proc TestReady
    mov byte [bp+Command], COMMAND_TEST_READY
    jmps RunWithoutData
.endproc

;; Function $11: moves the heads to cylinder 0.
;; Also: HDISK_RECAL (XTTR83)
.proc Recalibrate
    mov byte [bp+Command], COMMAND_RECALIBRATE
    jmps RunWithoutData
.endproc

;; Function $12: tests the controller's memory.
;; Also: RAM_DIAG (XTTR83)
.proc TestMemory
    mov byte [bp+Command], COMMAND_TEST_MEMORY
    jmps RunWithoutData
.endproc

;; Function $13: tests the drive.
;; Also: CHK_DRV (XTTR83)
.proc TestDrive
    mov byte [bp+Command], COMMAND_TEST_DRIVE
    jmps RunWithoutData
.endproc

;; Function $14: tests the controller.
;; Also: CNTLR_DIAG (XTTR83)
.proc TestController
    mov byte [bp+Command], COMMAND_TEST_CONTROLLER
    ; Falls into <RunWithoutData>.
.endproc

;; Runs the command without DMA.
;; Out: AL = for an error that was corrected its length, or 0 when the controller doesn't give it, DiskResult = the
;;     error, 0 for none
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

;; Runs the command with DMA.
;; In: AL = <DMA_DISK_READ> or <DMA_DISK_WRITE>, ES:BX = the memory
;; Out: AL = for an error that was corrected its length, or 0 when the controller doesn't give it, DiskResult = the
;;     error, 0 for none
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
    cli
    in al, InterruptMask
    and al, ~MASK_DISK&$FF
    out InterruptMask, al
    call WaitForEnd
    ;; Also: G11 (XTTR83)
    CheckResult:
    call ReadError
    ret
.endproc

;; Selects the controller, and gives it the six bytes of the command, from <Command> on.
;; In: AL = what <DiskEnable> lets through, DS = <BIOS_DATA>, BP = the end of the command
;; Out: carry = set when the controller doesn't take them, and <DiskResult>; otherwise DX = <DiskData>, from
;;     <PortOffset> on
;; Keeps: BX, DI, BP
;; Also: COMMAND (XTTR83)
.proc SendCommand
    call SetDataPort
    inc dx
    inc dx                              ; <DiskSwitches>
    out dx, al
    inc dx                              ; <DiskEnable>
    sub cx, cx
    out dx, al
    dec dx
    dec dx                              ; <DiskStatus>
    ;; Also: WAIT_BUSY (XTTR83)
    Wait:
    in al, dx
    and al, STATE
    cmp al, WANTS_COMMAND
    je Send
    loop Wait
    mov byte [DiskResult], ERROR_TIME_OUT
    stc
    ret
    ;; Also: C1 (XTTR83)
    Send:
    mov cx, 6
    dec dx                              ; <DiskData>
    mov si, bp
    sub bp, 8                           ; to <Command>; clears carry too
    cli
    ;; Also: CM3 (XTTR83)
    NextByte:
    mov al, [bp]
    out dx, al
    inc bp
    loop NextByte
    mov bp, si
    sti
    ret
.endproc

;; After an error, asks the controller what it was. It answers four bytes: in the first one, bits 4 and 5 are the kind
;; of error, and bits 0 to 3 its number.
;; In: DS = <BIOS_DATA>, BP = the end of the command
;; Out: AL = for an error that was corrected its length, or 0 when the controller doesn't give it, DiskResult = the
;;     error, 0 for none
;; Also: ERROR_CHK (XTTR83)
.proc ReadError
    mov al, [DiskResult]
    or al, al
    jnz Ask
    ret

    ;; Also: G21 (XTTR83)
    Ask:
    mov byte [bp+Command], COMMAND_SENSE
    sub al, al
    call SendCommand
    jc Failed
    sub di, di
    mov cx, 4
    mov ah, GIVES_DATA
    ;; Also: G22 (XTTR83)
    NextByte:
    call WaitForState
    jc Failed
    dec dx                              ; <DiskData>
    in al, dx
    mov [bp+di+Command], al
    inc di
    loop NextByte
    mov ah, GIVES_END
    call WaitForState
    jc Failed
    dec dx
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
    mov bl, [bp+Command]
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
    .byte 0, ERROR_CONTROLLER, ERROR_SEEK, ERROR_WRITE_FAULT, ERROR_TIME_OUT
    .byte 0, ERROR_CONTROLLER, 0, ERROR_SEEK
    ;; Also: TYPE0_LEN (XTTR83)
    DRIVE_RESULTS_LENGTH = *-DriveResults

    ;; The results for errors of the data. Number 8 is the one that the controller corrects.
    ;; Also: TYPE1_TABLE (XTTR83)
    DataResults:
    .byte ERROR_NO_SECTOR, ERROR_DATA, ERROR_NO_MARK, 0, ERROR_NO_SECTOR
    .byte ERROR_SEEK, 0, 0, ERROR_CORRECTED, ERROR_BAD_TRACK
    ;; Also: TYPE1_LEN (XTTR83)
    DATA_RESULTS_LENGTH = *-DataResults

    ;; The results for errors of the command.
    ;; Also: TYPE2_TABLE (XTTR83)
    CommandResults:
    .byte ERROR_COMMAND, ERROR_NO_MARK, ERROR_COMMAND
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
    mov byte [bp+Command], COMMAND_READ_ERROR_LENGTH
    sub al, al
    call SendCommand
    jc HaveLength
    mov ah, GIVES_DATA
    call WaitForState
    jc HaveLength
    dec dx                              ; <DiskData>
    in al, dx
    mov cl, al
    mov ah, GIVES_END
    call WaitForState
    jc HaveLength
    dec dx
    in al, dx
    test al, STATUS_GIVES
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

;; Waits until the controller is in a state.
;; In: AH = <STATE>'s bits: <WANTS_DATA>, <GIVES_DATA> or <GIVES_END>, DS = <BIOS_DATA>
;; Out: carry = set when it never is, and <DiskResult>, DX = <DiskStatus>, from <PortOffset> on
;; Keeps: AH, BX, CX
;; Also: HD_WAIT_REQ (XTTR83), HD_WAIT (FDATR86)
.proc WaitForState
    push cx
    sub cx, cx
    ;; Also: L1 (XTTR83)
    Wait:
    call SetDataPort
    inc dx                              ; <DiskStatus>
    in al, dx
    and al, STATE
    cmp al, ah
    je Done                             ; CMP has cleared carry
    loop Wait
    mov byte [DiskResult], ERROR_TIME_OUT
    stc
    ;; Also: L2 (XTTR83)
    Done:
    pop cx
    ret
.endproc

;; Sets the DMA controller's channel 3 up for <SectorCount> sectors.
;; In: AL = <DMA_DISK_READ> or <DMA_DISK_WRITE>, ES:BX = the memory, BP = the end of the command
;; Out: carry = set when the data crosses a boundary of 64K, or for more than 128 sectors
;; Keeps: BX, DX, DI
;; Also: DMA_SETUP (XTTR83)
.proc SetDma
    cmp byte [bp+SectorCount], 128+1
    jb Fits
    stc
    ret
    ;; Also: J1 (XTTR83)
    Fits:
    cli
    out DmaByteOrder, al
    mov cl, 4
    out DmaMode, al

    ; ES*16+BX: the low 16 bits, and the page in CH.
    mov ax, es
    rol ax, cl
    mov ch, al
    and al, $F0
    add ax, bx
    adc ch, 0
    mov si, ax
    out DmaAddress3, al
    mov al, ah
    out DmaAddress3, al
    mov al, ch
    and al, $0F
    out DmaPage3, al

    ; 512 bytes a sector, or 516 with the check, less 1.
    mov ah, [bp+SectorCount]
    shl ah, 1
    xor al, al
    dec ax
    cmp byte [bp+Command], COMMAND_READ_LONG
    je Long
    cmp byte [bp+Command], COMMAND_WRITE_LONG
    jne HaveCount
    ;; Also: ADD4 (XTTR83)
    Long:
    mov ax, 512+4
    push bx
    sub bh, bh
    mov bl, [bp+SectorCount]
    push dx
    mul bx
    pop dx
    pop bx
    dec ax
    ;; Also: J20 (XTTR83)
    HaveCount:
    mov cx, ax
    out DmaCount3, al
    mov al, ah
    out DmaCount3, al
    sti
    mov ax, si
    add ax, cx                          ; carry = set when the last address is in the next 64K
    ret
.endproc

;; Waits until the controller interrupts, for as long as the drive's parameters say, and reads how the command ended.
;; <DiskInterrupt> only tells the system: this looks at <DiskStatus>.
;; In: DS = <BIOS_DATA>, BP = the end of the command
;; Out: DiskResult = 0, or something else after an error, which <ReadError> then finds
;; Also: WAIT_INT (XTTR83)
.proc WaitForEnd
    sti
    mov bx, ds
    sub ax, ax
    mov ds, ax
    les si, [DriveTableVector]
    mov ds, bx

    ; The limits are the first kind's, whichever the drive is, though the others have longer ones.
    sub bh, bh
    es
    mov bl, [si+TimeLimit]
    mov ah, [bp+Command]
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
    clc
    mov ax, WAIT_FOR_DISK
    int $15                             ; an operating system may run another program now
    sti
    sub cx, cx
    ;; Also: W1 (XTTR83)
    Wait:
    call SetDataPort
    inc dx                              ; <DiskStatus>
    in al, dx
    test al, STATUS_INTERRUPT
    jnz Interrupted
    loop Wait
    dec bx
    jnz Wait
    mov byte [DiskResult], ERROR_TIME_OUT
    ;; Also: W2 (XTTR83)
    Interrupted:
    dec dx                              ; <DiskData>
    in al, dx
    and al, STATUS_GIVES
    or [DiskResult], al                 ; not 0, so that <ReadError> asks what it was
    add dx, 3                           ; <DiskEnable>
    xor al, al
    out dx, al
    ret
.endproc

;; Interrupt $0D, the controller's: turns it and the DMA off, and tells the system.
;; Keeps: AX
;; Also: HD_INT (XTTR83)
.proc DiskInterrupt
    push ax
    mov al, CHANNEL_3_OFF
    out DmaMask, al
    cli
    in al, InterruptMask
    or al, MASK_DISK
    out InterruptMask, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    sti
    mov ax, DISK_DONE
    int $15
    pop ax
    iret
.endproc

;; In: DS = <BIOS_DATA>
;; Out: DX = <DiskData>, from <PortOffset> on
;; Keeps: AX
;; Also: PORT_0 (XTTR83)
.proc SetDataPort
    mov dx, DiskData
    add dl, [PortOffset]
    ret
.endproc

    .res $C8FFF-*, $CC

;; Makes the sum of the ROM's bytes 0, with the bytes before it.
RomChecksum:
    .byte $DE
