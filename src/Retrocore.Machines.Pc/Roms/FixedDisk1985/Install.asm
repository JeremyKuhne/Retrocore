; retrocore: style=strict

;; What the BIOS calls when the machine starts, and starting the system from a diskette or a fixed disk.

;; How the BIOS knows an adapter's ROM.
RomMark:
    .word BOOT_MARK

;; The ROM's length, in units of 512 bytes.
RomLength:
    .byte 8

;; Takes interrupts $0D, $13, $19 and $41, tests the controller and its drives, and counts these. A fault shows
;; <FaultMessage>.
;; Also: DISK_SETUP (XTTR83)
.proc Entry
    jmps TakeVectors
    .byte "59X7291 (C) COPYRIGHT IBM  CORP.,1982 ,1985. 10/28/85"
    ;; Also: L3 (XTTR83)
    TakeVectors:
    sub ax, ax
    mov ds, ax
    cli
    mov ax, [DiskVector]
    mov [DisketteVector], ax
    mov ax, [DiskVector+2]
    mov [DisketteVector+2], ax
    mov word [DiskVector], DiskServices-ROM_BASE
    mov [DiskVector+2], cs
    mov ax, DiskInterrupt-ROM_BASE
    mov [Irq5Vector], ax
    mov [Irq5Vector+2], cs
    mov word [BootVector], BootServices-ROM_BASE
    mov [BootVector+2], cs
    mov word [DriveTableVector], DriveTable-ROM_BASE
    mov [DriveTableVector+2], cs
    sti

    ; The first controller, and no drive counted.
    mov ax, BIOS_DATA
    mov ds, ax
    mov byte [DiskResult], 0
    mov byte [DriveCount], 0
    mov byte [PortOffset], 0

    ; Reset the controller, with 37 tries.
    mov cx, 37
    ;; Also: L4 (XTTR83)
    TryReset:
    call ResetController
    jnc TestController
    loop TryReset
    jmp Fault
    ;; Also: L7 (XTTR83)
    TestController:
    mov cx, 1
    mov dx, $0080
    mov ax, $1200                       ; the controller's memory
    int $13
    jnc MemoryGood
    jmp Fault
    ;; Also: P7 (XTTR83)
    MemoryGood:
    mov ax, $1400                       ; the controller itself
    int $13
    jnc ControllerGood
    jmp Fault

    ; The first drive has 24.5 seconds from now to be ready, and after a warm start 2.
    ;; Also: P9 (XTTR83)
    ControllerGood:
    mov word [Ticks], 0
    cmp word [RestartFlag], WARM_START
    jne StartTimer
    mov word [Ticks], LAST_TICK-36
    ;; Also: P8 (XTTR83)
    StartTimer:
    cli
    in al, InterruptMask
    and al, $FE
    out InterruptMask, al
    sti
    ;; Also: P4 (XTTR83)
    WaitForDrive:
    call ResetController
    jc NotReady
    mov ax, $1000                       ; is the drive ready?
    int $13
    jnc HasDrive
    ;; Also: P10 (XTTR83)
    NotReady:
    mov ax, [Ticks]
    cmp ax, LAST_TICK
    jb WaitForDrive
    jmps Fault

    ; Move its heads to cylinder 0, give the controller the parameters, and test the sector buffer with this ROM.
    ;; Also: P2 (XTTR83)
    HasDrive:
    mov ax, $1100
    int $13
    jc Fault
    mov ax, $0900
    int $13
    jc Fault
    mov ax, ROM_BASE>>4
    mov es, ax
    sub bx, bx
    mov ax, $0F00                       ; write the buffer
    int $13
    jc Fault
    inc byte [DriveCount]

    ; When the controller still answers with the expansion unit off, it is in the system unit, whose power and so drives
    ; came on together: the others have 1.4 seconds then, and else what the first one left.
    mov dx, ExpansionEnable
    mov al, 0
    out dx, al
    mov dx, DiskStatus
    in al, dx
    and al, STATE
    cmp al, STATE
    je ExpansionOn
    mov word [Ticks], LAST_TICK-26
    ;; Also: BOX_ON (XTTR83)
    ExpansionOn:
    mov dx, ExpansionEnable
    mov al, $FF
    out dx, al

    ; The other drives: the same, but one that isn't there is no fault.
    mov cx, 1
    mov dx, $0081
    ;; Also: P3 (XTTR83)
    NextDrive:
    sub ax, ax
    int $13
    jc Finish
    mov ax, $1100
    int $13
    jnc OtherDrive
    mov ax, [Ticks]
    cmp ax, LAST_TICK
    jb NextDrive
    jmps Finish
    ;; Also: P5 (XTTR83)
    OtherDrive:
    mov ax, $0900
    int $13
    jc Finish
    inc byte [DriveCount]
    cmp dx, $0080+MOST_DRIVES-1
    jae Finish
    inc dx
    jmps NextDrive

    ;; The controller or the first drive is bad.
    ;; Also: F17 (XTTR83)
    FaultMessage:
    .byte "1701", 13, 10

    ;; The length of <FaultMessage>.
    ;; Also: F17L (XTTR83)
    FAULT_LENGTH = *-FaultMessage

    ; BP is not 0, which tells the XT's BIOS that there was a fault.
    ;; Also: ERROR_EX (XTTR83)
    Fault:
    mov bp, $000F
    sub si, si
    mov cx, FAULT_LENGTH
    mov bh, 0
    ;; Also: OUT_CH (XTTR83)
    NextCharacter:
    cs
    mov al, [si+FaultMessage-ROM_BASE]
    mov ah, 14
    int $10
    inc si
    loop NextCharacter
    stc
    ;; Also: POD_DONE (XTTR83)
    Finish:
    cli
    in al, InterruptMask                ; the timer off again
    or al, 1
    out InterruptMask, al
    sti
    call QuietControllers
    retf
.endproc

;; Where <Ticks> ends the wait for a drive.
LAST_TICK = 446

;; The drives that <Entry> looks for.
;; Also: S_MAX_FILE (XTTR83)
MOST_DRIVES = 2

;; Resets the controller, and waits until all its states are off.
;; In: DS = <BIOS_DATA>
;; Out: carry = set when they don't go off
;; Keeps: AH, BX, CX, DX
;; Also: HD_RESET_1 (XTTR83)
.proc ResetController
    push cx
    push dx
    mov cx, 256
    ;; Also: L6 (XTTR83)
    Again:
    call SetDataPort
    inc dx                              ; <DiskStatus>
    out dx, al
    jmps *+2                            ; time for the controller
    jmps *+2
    jmps *+2
    in al, dx
    and al, STATUS_ALL
    jz Done                             ; AND has cleared carry
    loop Again
    stc
    ;; Also: R3 (XTTR83)
    Done:
    pop dx
    pop cx
    ret
.endproc

;; Interrupt $19: starts the system from drive 0's diskette, or else from the first fixed disk, when its first sector
;; has <BOOT_MARK>. Without either, or when a diskette's sector doesn't look like a program, it is Cassette
;; BASIC that starts.
;; Also: BOOT_STRAP (XTTR83)
.proc BootServices
    sub ax, ax
    mov ds, ax

    ; A BIOS that doesn't know function $C0 is an old one, which gets this ROM's table for the diskette drives.
    mov ah, $C0
    int $15
    cli
    mov word [DriveTableVector], DriveTable-ROM_BASE
    mov [DriveTableVector+2], cs
    jnc HasTable
    mov word [DisketteTableVector], DisketteTable-ROM_BASE
    mov [DisketteTableVector+2], cs
    ;; Also: H0 (FDATR86)
    HasTable:
    sti

    ; Clear the sector's place.
    sub dx, dx                          ; drive 0, head 0
    mov es, dx
    mov bx, BootSector
    cld
    xor ax, ax
    mov cx, 512/2
    mov di, bx
    rep
    stosw

    ; Four tries with the diskette, unless the drive doesn't answer at all.
    mov cx, 4
    ;; Also: H1 (XTTR83)
    TryDiskette:
    push cx
    sub ax, ax
    int $13
    jc Check
    mov ax, $0201                       ; read one sector
    mov cx, 1                           ; cylinder 0, sector 1
    int $13
    ;; Also: H2 (XTTR83)
    Check:
    pop cx
    jnc CheckProgram
    cmp ah, ERROR_TIME_OUT
    jz TryFixedDisk
    loop TryDiskette
    jmps TryFixedDisk

    ; A diskette's sector that begins with a byte below 6, or with nine words that are all the same, is no program.
    ;; Also: H3 (FDATR86)
    CheckProgram:
    cmp byte [BootSector], 6
    jb StartBasic
    mov di, BootSector
    mov cx, 8
    mov ax, [BootSector]
    ;; Also: H4 (FDATR86)
    NextWord:
    add di, 2
    cmp ax, [di]
    loope NextWord
    jz StartBasic
    ;; Also: H4 (XTTR83), H5 (FDATR86)
    StartSector:
    jmpf 0:BootSector

    ; Three tries with the fixed disk, after a reset of the diskettes' drives.
    ;; Also: H5 (XTTR83), H6 (FDATR86)
    TryFixedDisk:
    sub ax, ax
    int $13
    mov cx, 3
    mov dx, $0080
    ;; Also: H6 (XTTR83), H7 (FDATR86)
    NextTry:
    push cx
    sub ax, ax
    int $13
    jc CheckMark
    mov ax, $0201
    mov cx, 1
    int $13
    ;; Also: H7 (XTTR83), H8 (FDATR86)
    CheckMark:
    pop cx
    jc Failed
    mov ax, [BootSector+SECTOR_MARK]
    cmp ax, BOOT_MARK
    jz StartSector
    ;; Also: H8 (XTTR83), H9 (FDATR86)
    Failed:
    loop NextTry
    ;; Also: H10 (FDATR86)
    StartBasic:
    int $18
    ; Should BASIC return, the next byte is an IRET.
.endproc

;; The diskette drives' table, the same as the BIOS's own. Its first byte is the last instruction of <BootServices> too.
;; Also: DISKETTE_TBL (XTTR83)
DisketteTable:
    .byte $CF                           ; the step rate, and the time until the heads go up
    .byte 2                             ; heads down in 4 ms, and DMA
    .byte 37                            ; ticks until the motor goes off
    .byte 2                             ; 512 bytes a sector
    .byte 8                             ; the last sector of a track
    .byte $2A                           ; the gap between sectors
    .byte $FF                           ; the data's length, which 512 bytes don't use
    .byte $50                           ; the gap for a format
    .byte $F6                           ; what a format fills sectors with
    .byte 25                            ; milliseconds for the heads to settle
    .byte 4                             ; eighths of a second for the motor to start
