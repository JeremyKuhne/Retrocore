; retrocore: style=strict

;; What the PC's BIOS finds of the ROM when it starts: the ROM's head, the table of drives, and the installation. It
;; puts the ROM's services in place of the BIOS's, and counts the drives.

;; The mark of a ROM, and its size in 512 bytes.
RomHead:
    .word $AA55
    .byte 16

;; Where the PC's BIOS calls the ROM: after the first three bytes.
.proc Entry
    jmps SkipDrives
.endproc

;; Where a user starts the formatting program, with a debugger, as C800:5.
.proc FormatEntry
    jmp Format
.endproc

Copyright:
    .byte "06/28/89(C) Copyright 1989 Western Digital Corp."

;; The kinds of drives for port $322's bits 4 and 5 both set, which look to the BIOS like drives of 17 sectors a track.
;; Drive 0's kind is in bits 0 and 1 of the port, drive 1's in bits 2 and 3. A kind has 16 bytes: the cylinders, a word,
;; the heads, a byte, two words with the first cylinder of the reduced current and of the precompensation, a byte with
;; the longest error that is corrected, in bits, a byte with the step rate, and the cylinders again, a word. The drive
;; really has 782 cylinders of 27 sectors a track, and the next byte says with how many heads.
WholeTrackDrives:
    .word 612
    .byte 4
    .word 450, 450
    .byte 11, 5
    .word 612
    .byte 2, 0, 0, 0, 0

    .word 615
    .byte 6
    .word 616, 616
    .byte 11, 5
    .word 615
    .byte 3, 0, 0, 0, 0

    .word 977
    .byte 5
    .word 978, 978
    .byte 11, 5
    .word 977
    .byte 4, 0, 0, 0, 0

    .word 615
    .byte 4
    .word 616, 616
    .byte 11, 5
    .word 615
    .byte 2, 0, 0, 0, 0

.proc SkipDrives
    jmps Install
.endproc

;; The same for the other values of bits 4 and 5. The cylinders have 27 sectors a track, and <CheckWholeTracks> says
;; which table it is.
Drives:
    .word 615
    .byte 4
    .word 616, 616
    .byte 11, 7
    .word 616
    .byte 2, 0, 0, 0, 0

    .word 782
    .byte 3
    .word 784, 784
    .byte 11, 7
    .word 782
    .byte 3, 0, 0, 0, 0

    .word 782
    .byte 4
    .word 784, 784
    .byte 11, 7
    .word 782
    .byte 4, 0, 0, 0, 0

    .word 782
    .byte 2
    .word 784, 784
    .byte 11, 7
    .word 782
    .byte 2, 0, 0, 0, 0

;; Installs the services, for the PC's BIOS. In the segment $C800 it is the first controller, with ports from $320, and
;; in another one the second one, with ports from $324. It then resets the controller, counts the drives that are ready,
;; and returns to the BIOS.
.proc Install
    xor ax, ax
    mov ds, ax

    ; AL is what the ports are from $320 on: 0 for the first controller, or 4.
    cli
    mov ax, cs
    mov al, 0
    cmp ah, $C8
    je HavePorts

    ; The second controller counts the first one's two drives again: only those that are ready stay in the BIOS's count.
    push ax
    mov al, [FirstController+DriveCount]
    cmp al, 2
    jl SecondCard
    xor ax, ax
    mov dx, $0080
    TestDrive:
    push ax
    mov cx, 1
    mov al, cl
    mov ah, $10
    int $13
    pop ax
    jb NextDrive
    inc al
    NextDrive:
    inc dl
    test dl, 1
    jne TestDrive
    cmp al, 2
    je SecondCard
    mov [FirstController+DriveCount], al
    SecondCard:
    pop ax
    mov al, 4
    HavePorts:
    xchg ah, al
    push ax

    ; Bit 6 of port $322 or $326: the controller interrupts by IRQ 5, or else by IRQ 2.
    mov dx, DiskSwitches
    add dl, ah
    in al, dx
    and al, $40
    pop ax
    je OnIrq2
    mov word [Irq5Vector], ControllerInterrupt-ROM_BASE
    mov [Irq5Vector+2], cs
    jmps TakeServices
    OnIrq2:
    mov word [Irq2Vector], ControllerInterrupt-ROM_BASE
    mov [Irq2Vector+2], cs

    ; Interrupt $13 goes to $40, unless that is taken already, which means that there is a first controller.
    TakeServices:
    les bx, [DiskVector]
    mov cx, [DisketteVector]
    or cx, [DisketteVector+2]
    jne MaybeSecond
    TakeFirst:
    mov [DisketteVector], bx
    mov [DisketteVector+2], es
    mov word [BootVector], BootServices-ROM_BASE
    mov [BootVector+2], cs
    mov word [DiskVector], DiskServices-ROM_BASE
    mov [DiskVector+2], cs

    ; Interrupt $41 is the first controller's table of drives.
    mov word [DriveTableVector], WholeTrackDrives-ROM_BASE
    call CheckWholeTracks
    je HaveTable
    mov word [DriveTableVector], Drives-ROM_BASE
    HaveTable:
    mov [DriveTableVector+2], cs
    mov bx, FirstController
    jmps HaveVariables
    nop

    ; The first controller again: it is installed anew.
    MaybeSecond:
    cmp al, $C8
    je TakeFirst

    ; The second one's services come before the first one's, which go to interrupt $47.
    mov [FirstServicesVector], bx
    mov [FirstServicesVector+2], es
    mov word [DiskVector], SecondDiskServices-ROM_BASE
    mov [DiskVector+2], cs
    mov bx, SecondController

    ; Bit 7 is 0 on an AT, whose interrupt $46 is the second table of drives.
    in al, dx
    and al, $80
    jne HaveVariables
    mov word [SecondTableVector], WholeTrackDrives-ROM_BASE
    mov [SecondTableVector+2], cs
    call CheckWholeTracks
    je HaveVariables
    mov word [SecondTableVector], Drives-ROM_BASE

    ; The count so far is the number of this controller's first drive.
    HaveVariables:
    sti
    mov al, [FirstController+DriveCount]
    mov [bx+DriveCount], al
    mov cl, 4
    shl al, cl
    or al, ah
    mov [bx], al

    ; The clock's ticks measure the time from now on. A warm start begins with 178, so it waits less.
    mov ax, 178
    cmp word [RestartFlag], WARM_START
    je StartClock
    xor ax, ax
    StartClock:
    mov [Ticks], ax

    ; The clock's interrupt may come.
    cli
    in al, InterruptMask
    and al, $FE
    out InterruptMask, al
    sti
    mov si, bx

    ; Any write to the status port resets the controller, and one to the next port selects it.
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
    jne Finish
    and al, $0D
    xor al, $0D
    je Selected
    loop WaitForSelection
    dec ah
    jne WaitForSelection

    ; Recalibrate, and test the controller.
    Selected:
    mov dl, $80
    add dl, [bx+DriveCount]
    mov cx, 1
    mov dh, ch
    mov ah, $11
    int $13
    xor ax, ax
    mov ah, $14
    int $13
    mov al, 1
    jb Finish

    ; Function $10: is the drive ready? It has until tick 446, 24 seconds.
    WaitForDrive:
    mov ah, $10
    int $13
    jae DriveReady
    cmp word [Ticks], 446
    jb WaitForDrive
    jmps DriveDone

    ; The first drive counts twice when it is split.
    DriveReady:
    mov ah, 0
    int $13
    jb Finish
    mov ah, $11
    int $13
    jb DriveDone
    inc byte [bx+DriveCount]
    test byte [bx+DriveOptions], NOT_SPLIT
    jne DriveDone
    inc byte [bx+DriveCount]
    jmps StoreCount
    nop

    ; What the screen shows when no drive is ready.
    NoDriveText:
    .byte "1701", $0A
    .byte $0D
    DriveDone:
    cmp dl, $80
    jne TryNext
    cmp word [RestartFlag], WARM_START
    je TryNext

    ; After drive $80 the second drive gets 89 ticks, 5 seconds. After a warm start, or on a second controller behind
    ; other drives, it gets what is left of the first one's, but a try at least.
    mov word [Ticks], 357

    ; The second one's number is odd, counted from the controller's first one.
    TryNext:
    inc dl
    mov ah, dl
    cmp bx, FirstController
    je CheckNumber
    sub ah, [FirstController+DriveCount]
    CheckNumber:
    test ah, 1
    jne WaitForDrive

    ; No drive at all: 1701 on the screen, and BP as the BIOS's flag for errors.
    Finish:
    cmp byte [bx+DriveCount], 0
    jne StoreCount
    mov si, NoDriveText-ROM_BASE
    mov cx, 6
    cld
    ShowCharacter:
    cs
    lodsb
    mov ah, $0E
    int $10
    loop ShowCharacter
    mov bp, $000F
    StoreCount:
    mov cl, [bx+DriveCount]
    mov [FirstController+DriveCount], cl
    retf
.endproc
