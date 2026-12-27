; retrocore: style=strict

;; What starts the machine, after <PowerOn> and after the tests of the memory: the vectors, the ports that are there,
;; the ROMs on the bus, and the keys that choose how it starts.

;; Where the machine starts, and starts again. The tests must not lose the locks of the shift state when it starts
;; again.
;; In: RestartFlag = <WARM_START> to keep the locks, and in version 2 to leave the tests of the memory out
.proc Restart
    mov ax, BIOS_DATA
    mov ds, ax
.if VERSION = 2
    xor di, di
    cmp word [RestartFlag], WARM_START
    jne KeepFlag
    mov di, [ShiftState]
    and di, $6060
    KeepFlag:
    mov si, [RestartFlag]
.else
    mov ax, TEST_DATA
    mov es, ax
    xor ax, ax
    cmp word [RestartFlag], WARM_START
    jne KeepFlag
    mov ax, [ShiftState]
    and ax, $6060
    KeepFlag:
    es
    mov [TestShiftState], ax
    mov ax, [RestartFlag]
    es
    mov [TestRestartFlag], ax
.endif
    jmp TestMachine
.endproc

;; Goes on after the tests that have no memory to use: sets the vectors up, looks for what the machine has, and starts
;; the system.
;; In: TestMemoryEnd = where the memory ends, TestRestartFlag = <RestartFlag>, TestShiftState = the locks of
;;     <ShiftState>
.proc StartMachine
    mov ax, BIOS_DATA
    mov ds, ax
    mov ax, TEST_DATA
    mov es, ax
    es
    cmp word [TestRestartFlag], WARM_START
    jne SetUpTimers
    es
    mov ax, [TestShiftState]
    mov [ShiftState], ax

    ; Counter 0 for the clock: 65,536 counts, a square wave.
    SetUpTimers:
    cli
    cld
    mov ax, $0036
    mov dx, TimerControl
    out dx, al
    mov dx, Timer0
    mov al, 0
    out dx, al
.if VERSION = 1
    out dx, al

    ; Counter 1 for the refresh of the memory.
    mov al, $54
    mov dx, TimerControl
    out dx, al
    mov al, $12
    mov dx, Timer1
.endif
    out dx, al

    ; Counter 2 for the speaker.
    mov al, TIMER2_SQUARE
    out TimerControl, al
    xor al, al
    out Timer2, al
    mov al, 5
    out Timer2, al
    xor ax, ax
    mov es, ax

    ; The stack takes the end of the vectors' 1K, up to <BIOS_DATA>.
    mov ax, STARTUP_STACK
    mov ss, ax
    mov ax, STARTUP_STACK_TOP
    mov sp, ax

    ; Vectors 0 to 7, 8 to 31, and the one of <LowFontVector>.
    mov ax, cs
    mov ds, ax
    mov si, FirstVectors-ROM_BASE
    xor di, di
    mov cx, 8
    call CopyVectors
    mov si, Vectors-ROM_BASE
    mov di, 8*4
    mov cx, 24
    call CopyVectors
    mov si, LowFontOffset-ROM_BASE
    mov di, LowFontVector
    mov cx, 1
    call CopyVectors
    mov ax, TEST_DATA
.if VERSION = 2
    mov es, ax
.else
    ; The memory's end, in kilobytes, with the display's 16 and without.
    mov ds, ax
    mov dx, [TestMemoryEnd]
    mov cl, 6
    shr dx, cl
    add dx, 112
.endif
    mov ax, BIOS_DATA
    mov ds, ax
.if VERSION = 1
    mov [MemorySize], dx
    add dx, 16
    mov [TotalMemory], dx
.endif

    ; No interrupts yet. Counter 2 counts for a while, but bit 1 of <BoardControl> is 0, so the speaker is silent.
    mov al, $FF
    out InterruptMask, al
    in al, BoardControl
    or al, 1
    out BoardControl, al
    mov cx, $4000
    Pause:
    loop Pause
    and al, $EE
    out BoardControl, al
.if VERSION = 1
    mov ax, BIOS_DATA
    mov ds, ax
.endif

    ; An expansion unit gets going, if there is one.
    mov dx, ExpansionEnable
    mov al, 1
    out dx, al
    nop
.if VERSION = 2
    ; The cards that the tests found, and the fast clock.
    es
    mov al, [TestCards]
    xor ah, ah
    mov cl, 4
    shl ax, cl
    or al, 8
    mov [BoardFlags], ax

    ; One drive or more, 80 columns, the joysticks; or the monochrome display, when there is a card for it and such a
    ; monitor.
    mov bx, $102D
    in al, BoardStatus
    test al, MONOCHROME_MONITOR
    je HaveMonitor
    test word [BoardFlags], MONOCHROME_CARD
    je HaveMonitor
    or bx, $0030

    ; The memory that the sizing found, in kilobytes, and the display's 128K, or 256K when it has memory of its own.
    HaveMonitor:
    mov [Equipment], bx
    es
    mov bx, [TestMemoryEnd]
    mov cl, 6
    shr bx, cl
    add bx, $0080
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je HaveMemory
    add bx, $0080

    ; The number of the last 128K, which the display is in: bits 1 to 3 of <MemoryControl>.
    HaveMemory:
    mov [TotalMemory], bx
    mov [MemorySize], bx
    mov cl, 6
    shr bx, cl
    sub bx, 2
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je GiveMemory
    or bl, $10

    ; With the board's display off, look for an adapter's ROM up to $C7FFF.
    GiveMemory:
    mov al, bl
    or al, 1
    out MemoryControl, al
    push bx
    push ds
    push es
    mov ax, $C000
    mov ds, ax
    mov cx, 16
    call StartRoms

    ; Without a color card the board's display goes on again.
    pop es
    pop ds
    test byte [BoardFlags], COLOR_CARD
    jne FindAdapter
    pop ax
    push ax
    out MemoryControl, al

    ; An Enhanced Graphics Adapter answers this with its memory in BL. BH: 0 on a color monitor.
    FindAdapter:
    mov ah, 18
    mov bl, 16
    int $10
    pop cx
    cmp bl, 16
    je HaveAdapter
    or bh, bh
    jne MonochromeAdapter
    or byte [BoardFlags], COLOR_CARD

    ; Then the board's display shows nothing and goes off.
    mov al, cl
    out MemoryControl, al
    xor al, al
    mov dx, ColorMode
    out dx, al
    mov al, cl
    or al, 1
    out MemoryControl, al
    jmps HaveAdapter
    MonochromeAdapter:
    or byte [BoardFlags], MONOCHROME_CARD

    ; The board's display takes 16K of the memory.
    HaveAdapter:
    test word [BoardFlags], COLOR_CARD
    jne SetUpKeyboard
    sub word [MemorySize], 16
.else
    ; One drive or more, 80 columns, the joysticks.
    mov ax, $102D
    mov [Equipment], ax
.endif

    ; The keyboard's buffer is empty.
    SetUpKeyboard:
    mov ax, KeyBuffer
    mov [KeyBufferHead], ax
    mov [KeyBufferTail], ax
    mov [KeyBufferStart], ax
    add ax, $0020
    mov [KeyBufferEnd], ax

    ; The display shows the memory's last 16K.
    mov byte [ShownPages], 63

    ; Does channel 2's address keep each bit? If not, there is no DMA controller.
    mov al, $0E
    out DmaAllMasks, al
    out DmaByteOrder, al
    mov dx, 4
    TestDma:
    mov cx, 1
    TestDmaBit:
    mov ax, cx
    out dx, al
    mov al, ah
    out dx, al
    nop
    in al, dx
    mov ah, al
    in al, dx
    xchg ah, al
    cmp ax, cx
    jne NoDma
    rcl cx, 1
    jae TestDmaBit
    inc dx
    cmp dx, 6
    jne TestDma
    jmps FindDrives
    NoDma:
    or word [Equipment], $0100

    ; Now the diskette controller's interrupt may come.
    FindDrives:
    call Beep
    in al, InterruptMask
    and al, $BF
    out InterruptMask, al
    sti
.if VERSION = 2
    call FindDisketteTable
    xor dx, dx
.endif

    ; DL: the drive.
    FindDrive:
    mov ah, 0
.if VERSION = 2
    int $13

    ; The head goes to track 45, as far in as it can.
    mov ch, 45
    call MoveToTrack

    ; Then to track 5, 4 and so on. A drive of 40 tracks got no farther than its last one, so its switch for track 0
    ; closes too early.
    jb SameTracks
    mov ch, 5
    FindTrack0:
    call MoveToTrack

    ; Command 4 asks for the drive's status, whose bit 4 is that switch.
    mov al, 4
    call SendByte
    mov al, dl
    call SendByte
    push cx
    mov cx, 1
    call ReadResults
    pop cx
    test ah, $10
    jne HaveTracks
    dec ch
    jne FindTrack0

    ; A drive of 80 tracks.
    or dl, dl
    jne DriveB80Tracks
    or word [BoardFlags], DRIVE_A_80_TRACKS
    jmps HaveTracks
    DriveB80Tracks:
    or word [BoardFlags], DRIVE_B_80_TRACKS

    ; The first drive doesn't count.
    HaveTracks:
    or dl, dl
    je NextDrive
.else
    ; Drive 0 reads something, which goes to a ROM and so nowhere, and then drive 1. When that fails for another reason
    ; than the head, there is a second drive.
    mov dl, 0
    int $13
    mov ax, $0201
    mov bx, BIOS_SEGMENT
    mov es, bx
    xor bx, bx
    mov cx, $0501
    xor dx, dx
    int $13
    mov ah, 0
    mov dl, 0
    int $13
    mov ax, $0201
    mov bx, BIOS_SEGMENT
    mov es, bx
    xor bx, bx
    mov cx, $0A01
    mov dx, 1
    int $13
    jae CountDrive
    test ah, $40
    jne StopDrives
.endif
    CountDrive:
    or word [Equipment], $0040
.if VERSION = 2
    NextDrive:
    or dl, dl
    jne SameTracks
    inc dl
    jmps FindDrive

    ; With one drive, it is taken for the second one as well.
    SameTracks:
    test word [Equipment], $00C0
    jne StopDrives
    test word [BoardFlags], DRIVE_A_80_TRACKS
    je StopDrives
    or word [BoardFlags], DRIVE_B_80_TRACKS
.endif

    ; No motor runs, and the interrupt is off again.
    StopDrives:
    cli
    in al, InterruptMask
    or al, $40
    out InterruptMask, al
    mov al, $0F
    mov dx, DisketteControl
    out dx, al
.if VERSION = 2
    and byte [MotorsOn], $F0
.endif

    ; A printer's port keeps what is written to it. The monochrome adapter's is the first.
    mov bx, PrinterPorts
    mov dx, $03BC
    mov al, $A5
    out dx, al
    in al, dx
    cmp al, $A5
    jne SecondPrinter
    mov [bx], dx
    inc bx
    inc bx
    add word [Equipment], $4000

    ; The board's own.
    SecondPrinter:
    mov dx, PRINTER_PORT
    mov al, $A5
    out dx, al
    in al, dx
    cmp al, $A5
    jne ThirdPrinter
    mov [bx], dx
    inc bx
    inc bx
    add word [Equipment], $4000
    ThirdPrinter:
    mov dx, $0278
    mov al, $A5
    out dx, al
    in al, dx
    cmp al, $A5
    jne FindSerialPorts
    mov [bx], dx
    add word [Equipment], $4000

    ; Printers may take 20 times as long as the shortest time out.
    FindSerialPorts:
    mov bx, PrinterTimeouts
    mov word [bx], $1414
    mov word [bx+2], $1414

    ; A serial port keeps its divisor.
    mov bx, 0
    mov dx, $03FB
    mov al, $80
    out dx, al
    mov dx, $03F8
    mov al, $AA
    out dx, al
    in al, dx
    cmp al, $AA
    jne SecondSerialPort
    mov [bx], dx
    inc bx
    inc bx
    add word [Equipment], $0200
    SecondSerialPort:
    mov dx, $02FB
    mov al, $80
    out dx, al
    mov dx, $02F8
    mov al, $AA
    out dx, al
    in al, dx
    cmp al, $AA
    jne FindCoprocessor
    mov [bx], dx
    add word [Equipment], $0200

    ; And serial ports once as long.
    FindCoprocessor:
    mov bx, SerialTimeouts
    mov word [bx], $0101
    mov word [bx+2], $0101
.if VERSION = 2
    ; A coprocessor changes the word when it stores its control word.
    xor ax, ax
    mov [RomEntry], ax
    wait
    esc 28, bx
    wait
    wait
    esc 15, [RomEntry]
    wait
    cmp ax, [RomEntry]
    je FindRoms
    or byte [Equipment], 2
.else
    ; The first printer is reset.
    mov ah, 1
    mov dx, 0
    int $17

    ; Each serial port is set to 300 baud, and gets a character.
    mov ax, $0043
    mov dx, 0
    int $14
    mov ah, 1
    int $14
    mov ax, $0043
    mov dx, 1
    int $14
    mov ah, 1
    int $14
.endif

    ; ROMs on the bus start with $55 and $AA, and have their length after it, in units of 512 bytes.
    FindRoms:
    mov ax, $C800
    mov ds, ax
    mov cx, 88
.if VERSION = 2
    call StartRoms

    ; The two hard disks reset, and read a sector to nowhere.
    mov ah, 0
    mov dl, $80
    int $13
    mov ax, $0201
    mov bx, $FC00
    mov es, bx
    xor bx, bx
    mov cx, $0501
    mov dx, $0080
    int $13
    mov ah, 0
    mov dl, $81
    int $13
    mov ax, $0201
    xor bx, bx
    mov cx, $0501
    mov dx, $0081
    int $13
    mov ax, BIOS_DATA
    mov ds, ax

    ; Now the keyboard's interrupt may come.
    in al, InterruptMask
    and al, $FD
    out InterruptMask, al
    ReadKeys:
    sti

    ; Keys at the start change some settings, until there is none left.
    mov cx, $2000
    WaitForKey:
    loop WaitForKey
    mov ah, 1
    int $16
    jne TakeKey
    jmp KeysDone
    TakeKey:
    mov ah, 0
    int $16

    ; F12 is F2 as well.
    cmp ax, $9900
    jne MaybeF1
    mov ah, 60

    ; F1: grays instead of colors.
    MaybeF1:
    cmp ax, $3B00
    jne MaybeF2
    mov byte [GrayPalette], $FF
    jmps FarReadKeys

    ; F2: a television, with 40 columns and lines that are eight high.
    MaybeF2:
    cmp ax, $3C00
    jne MaybeF3
    ChooseTelevision:
    mov ax, [Equipment]
    and al, $CF
    or al, $10
    mov [Equipment], ax
    xor ax, ax
    mov es, ax
    mov bx, ModeTableVector
    es
    mov word [bx], TelevisionModeTable-ROM_BASE
    es
    mov [bx+2], cs
    jmps FarReadKeys

    ; F3, once: the drives change places, and so do their numbers of tracks.
    MaybeF3:
    cmp ax, $3D00
    jne MaybeF4
    test word [BoardFlags], DRIVES_SWAPPED
    jne MaybeF4
    or word [BoardFlags], DRIVES_SWAPPED
    mov dx, DriveSwap
    mov al, 2
    out dx, al
    mov bx, [BoardFlags]
    mov ax, bx
    and bl, $FC
    test al, 1
    je MaybeDriveB
    or bl, 2
    MaybeDriveB:
    test al, 2
    je SwapTracks
    or bl, 1
    SwapTracks:
    mov [BoardFlags], bx
    jmps FarReadKeys

    ; F4: the processor runs at 4.77 MHz.
    MaybeF4:
    cmp ax, $3E00
    jne FarReadKeys
    in al, BoardStatus
    and al, <(~FAST_PROCESSOR)
    out BoardStatus, al
    mov ax, [BoardFlags]
    and al, $F7
    mov [BoardFlags], ax
    FarReadKeys:
    jmp ReadKeys
    KeysDone:
    and word [BoardFlags], $FFFF & (~DRIVES_SWAPPED)
    cli
    SetFirstMode:
    in al, InterruptMask
    or al, 2
    out InterruptMask, al

    ; The mode for the display: 7 for the monochrome one, 3 for 80 columns, or 1.
    xor ax, ax
    mov bx, [Equipment]
    and bx, $0030
    mov al, 7
    cmp bl, $30
    je StartSystem
    mov al, 3
    cmp bl, $20
    je StartSystem
    mov al, 1
    StartSystem:
    int $10

    ; The timer, the keyboard and the diskette may interrupt from now on. <BootServices> never comes back.
    mov al, $BC
    out InterruptMask, al
    mov si, Message+1-ROM_BASE
    call PrintMessage
    int $19
    jmp Restart
.endif
.endproc

.if VERSION = 1

;; Starts the ROMs of adapters on the bus, which begin with $55 and $AA, and have their length after it, in units of 512
;; bytes. All bytes together make 0. Then a key can choose grays or a television, and the system starts.
;; In: DS = the first segment, CX = how many places to look at, 2K apart
.proc StartRoms
    xor si, si
    cmp word [si], $AA55
    jne Next
    push cx
    mov cl, 0
    mov ch, [si+2]
    add cx, cx
    mov al, 0
    Add:
    add al, [si]
    inc si
    loop Add
    or al, al
    jne NotRom
    mov ax, BIOS_DATA

    ; It is called after its first three bytes.
    mov es, ax
    es
    mov word [RomEntry], 3
    es
    mov [RomEntrySegment], ds
    push ds
    es
    callf [RomEntry]
    pop ds
    NotRom:
    pop cx
    Next:
    mov ax, ds
    add ax, $0080
    mov ds, ax
    loop StartRoms

    ; Now the keyboard's interrupt may come.
    in al, InterruptMask
    and al, $FD
    out InterruptMask, al
    ReadKeys:
    sti
    mov ah, 1
    int $16
    cli
    je SetFirstMode

    ; F12: a television, with 40 columns and lines that are eight high. F2 does nothing here, unlike on the SX.
    cmp ax, $9900
    mov bx, BIOS_DATA
    mov ds, bx
    je ChooseTelevision

    ; F1: grays instead of colors.
    MaybeF1:
    cmp ax, $3B00
    jne DropKey
    mov byte [GrayPalette], $FF
    jmps DropKey
    ChooseTelevision:
    mov ax, [Equipment]
    and ax, $FFCF
    or ax, $0010
    mov [Equipment], ax
    xor ax, ax
    mov es, ax
    mov bx, ModeTableVector
    mov ax, TelevisionModeTable-ROM_BASE
    es
    mov [bx], ax
    es
    mov [bx+2], cs
    DropKey:
    mov ax, [KeyBufferStart]
    mov [KeyBufferHead], ax
    mov [KeyBufferTail], ax
    SetFirstMode:
    in al, InterruptMask
    or al, 2
    out InterruptMask, al
    mov ax, BIOS_DATA
    mov ds, ax

    ; The mode for the display: 7 for the monochrome one, 3 for 80 columns, or 1.
    xor ax, ax
    mov bx, [Equipment]
    and bx, $0030
    mov al, 7
    cmp bl, $30
    je StartSystem
    mov al, 3
    cmp bl, $20
    je StartSystem
    mov al, 1
    StartSystem:
    int $10

    ; The timer, the keyboard and the diskette may interrupt from now on. <BootServices> never comes back.
    mov al, $BC
    out InterruptMask, al
    mov si, Message+1-ROM_BASE
    call PrintMessage
    int $19
    jmp Restart
.endproc
.endif

;; Copies offsets into vectors, with the BIOS's segment.
;; In: DS:SI = the offsets, ES:DI = the vectors, CX = how many, AX = the segment
;; Out: CX = 0, SI = the end of the offsets, DI = the end of the vectors
;; Keeps: AX, BX, DX
.proc CopyVectors
    movsw
    stosw
    loop CopyVectors
    ret
.endproc

;; Interrupt $18: there is no system on the diskette. Where an IBM PC has its BASIC, a Tandy asks for another diskette.
.proc StartWithoutSystem
    ; The interrupt's return isn't wanted.
    pop si
    pop si
    pop si
    mov si, InsertDisketteMessage-ROM_BASE
    call PrintMessage
    xor ah, ah
    int $16
    int $19

    ; Never gets here.
    iret
.endproc

;; What <StartWithoutSystem> shows, up to the $.
InsertDisketteMessage:
    .byte $0A, $0D, "Insert System Diskette and", $0A, $0D
    .byte "Strike any key when ready", $0A, $0D, '$'

;; Shows a text at the cursor's place.
;; In: SI = its offset in the BIOS's segment. It ends with a $.
;; Out: SI = the offset of the $
.proc PrintMessage
    cs
    mov al, [si]
    cmp al, '$'
    je Return
    push si
    mov ah, 14
    mov bl, 7
    int $10
    pop si
    inc si
    jmps PrintMessage
    Return:
    ret
.endproc

;; Interrupt $15: a Tandy has no cassette.
;; Out: AH = $86: no such function, carry = set
.proc CassetteServices
    mov ah, $86
    stc
    retf 2
.endproc

;; Any interrupt that the BIOS has no use for. When hardware made it, it is held off from now on.
;; Out: LastInterrupt = its bit in the interrupt controller, or $FF for a program's
;; Keeps: AX, DS
.proc UnexpectedInterrupt
    push ax
    push ds
    mov ax, BIOS_DATA
    mov ds, ax

    ; Which interrupt is in service?
    mov al, $0B
    out InterruptControl, al
    in al, InterruptControl
    or al, al
    je FromProgram
    mov ah, al
    in al, InterruptMask
    or al, ah
    out InterruptMask, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    jmps Return
    FromProgram:
    mov ah, $FF
    Return:
    mov [LastInterrupt], ah
    pop ds
    pop ax
    iret
.endproc

.if VERSION = 2

;; Starts the ROMs of adapters on the bus, which begin with $55 and $AA, and have their length after it, in units of 512
;; bytes. All bytes together make 0.
;; In: DS = the first segment, CX = how many places to look at, 2K apart
;; Out: DS = the segment after the last place, CX = 0
.proc StartRoms
    xor si, si
    cmp word [si], $AA55
    jne Next
    push cx
    mov cl, 0
    mov ch, [si+2]
    add cx, cx
    mov al, 0
    Add:
    add al, [si]
    inc si
    loop Add
    or al, al
    jne NotRom

    ; It is called after its first three bytes.
    mov ax, BIOS_DATA
    mov es, ax
    es
    mov word [RomEntry], 3
    es
    mov [RomEntrySegment], ds
    push ds
    es
    callf [RomEntry]
    pop ds
    NotRom:
    pop cx
    Next:
    mov ax, ds
    add ax, $0080
    mov ds, ax
    loop StartRoms
    ret
.endproc
.endif

.if VERSION = 1

;; Where the sector starts.
BootSector:
    .word $7C00, 0
.endif
