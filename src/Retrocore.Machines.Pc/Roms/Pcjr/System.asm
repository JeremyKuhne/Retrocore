; retrocore: style=strict

;; The light pen, the cassette, the time and the rest of the services.

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCJR83)
PenCorrections:
    .byte 3, 3, 5, 5, 3, 3, 3, 0, 2, 3, 4

;; Function 4: reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0; and then DH = the row, DL = the column, CH = the row
;; of dots, BX = the column of dots
;; Also: READ_LPEN (PCJR83)
.proc ReadPen
    xor ah, ah
    mov dx, DisplayControl
    in al, dx
    test al, 4
    jz SwitchOn
    jmp ResetPen
    SwitchOn:
    test al, 2
    jnz Triggered
    jmp Return
    Triggered:
    mov ah, 16
    mov dx, [CrtcPort]
    mov al, ah
    out dx, al
    inc dx
    in al, dx
    mov ch, al
    dec dx
    inc ah
    mov al, ah
    out dx, al
    inc dx
    in al, dx
    mov ah, ch
    mov bl, [DisplayMode]
    sub bh, bh
    cs
    mov bl, [bx+PenCorrections-ROM_BASE]
    sub ax, bx
    cmp ax, 4000
    jb HaveAddress
    xor ax, ax
    HaveAddress:
    mov bx, [PageStart]
    shr bx, 1
    sub ax, bx
    jns HavePlace
    sub ax, ax
    HavePlace:
    mov cl, 3
    cmp byte [DisplayMode], 4
    jb Text
    mov dl, 40
    cmp byte [DisplayMode], 9
    jb HaveDivisor
    mov dl, 80
    HaveDivisor:
    div dl                              ; AL = a pair of lines, or four, AH = the column
    mov ch, al
    add ch, ch
    cmp byte [DisplayMode], 9
    jb HaveRow
    shr ah, 1
    shl al, 1
    add ch, ch

    ; CL = what makes a column of dots of a character's column.
    HaveRow:
    mov bl, ah
    sub bh, bh
    cmp byte [DisplayMode], 6
    jb HaveScale
    ja Other
    HighResolution:
    mov cl, 4
    shl ah, 1
    jmps HaveScale
    Other:
    cmp byte [DisplayMode], 9
    ja HighResolution
    je HaveScale
    mov cl, 2
    shr ah, 1
    HaveScale:
    shl bx, cl
    mov dl, ah
    mov dh, al
    shr dh, 1
    shr dh, 1
    jmps Found
    Text:
    div byte [Columns]
    mov dh, al
    mov dl, ah
    shl al, cl
    mov ch, al
    mov bl, ah
    xor bh, bh
    shl bx, cl
    Found:
    mov ah, 1
    ResetPen:
    push dx
    mov dx, [CrtcPort]
    add dx, 7
    out dx, al
    pop dx
    Return:
    pop di
    pop si
    pop ds
    pop ds
    pop ds
    pop ds
    pop es
    iret
.endproc

;; An interrupt that nothing expects: turns the hardware's off for good, and leaves its bit in <LastInterrupt>, or $FF
;; when no hardware did it.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: D11 (PCJR83)
.proc UnexpectedInterrupt
    push ds
    push ax
    call SetDataSegment
    mov al, $0B                         ; asks for the interrupts in service
    out InterruptControl, al
    nop
    in al, InterruptControl
    mov ah, al
    or al, ah
    jnz Hardware
    mov ah, $FF
    jmps HaveBit
    ;; Also: HW_INT (PCJR83)
    Hardware:
    in al, InterruptMask
    or al, ah
    out InterruptMask, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    ;; Also: SET_INTR_FLAG (PCJR83)
    HaveBit:
    mov [LastInterrupt], ah
    pop ax
    pop ds
    sti
    ; Falls into <DoNothing>.
.endproc

;; The interrupts that a program may take, until it does.
;; Also: DUMMY_RETURN (PCJR83)
.proc DoNothing
    iret
    .res $FF841-*
.endproc

;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MEMORY_SIZE_DETERMINE (PCJR83)
.proc ReadMemorySize
    sti
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    mov ax, [MemorySize]
    pop ds
    iret
.endproc

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: EQUIPMENT (PCJR83)
.proc ReadEquipment
    sti
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    mov ax, [Equipment]
    pop ds
    iret
.endproc

;; Interrupt $15: the cassette's services.
;; In: AH = 0 to start the motor, 1 to stop it, 2 to read CX bytes to ES:BX, 3 to write CX bytes from ES:BX
;; Out: carry = set after an error, AH = 0, or 1 when the data doesn't match its check, 2 when it breaks off, 4 when
;; none was found, $80 when there is no such function, BX = after the last byte, DX = the number of bytes read, CX = 0
;; after writing
;; Keeps: DS
;; Also: CASSETTE_IO (PCJR83)
.proc CassetteServices
    sti
    push ds
    call SetDataSegment
    and byte [BreakPressed], $7F        ; Ctrl and Break ends a read
    call DoCassette
    pop ds
    retf 2                              ; drops the flags that the interrupt saved
.endproc

;; Does a function of <CassetteServices>.
;; Also: W1 (PCJR83)
.proc DoCassette
    or ah, ah
    jz StartMotor
    dec ah
    jz StopMotor
    dec ah
    jz ReadTape
    dec ah
    jnz BadFunction
    jmp WriteTape
    BadFunction:
    mov ah, $80
    stc
    ret
.endproc

;; Out: AH = 0, carry = clear
;; Also: MOTOR_ON (PCJR83)
.proc StartMotor
    in al, BoardControl
    and al, $F7
    Write:
    out BoardControl, al
    sub ah, ah
    ret
.endproc

;; Out: AH = 0, carry = clear
;; Also: MOTOR_OFF (PCJR83)
.proc StopMotor
    in al, BoardControl
    or al, 8
    jmps StartMotor::Write
.endproc

;; Reads blocks of 256 bytes, each with a check of 16 bits after it. Before the first there is a leader of 1s, a 0, and
;; a byte of $16.
;; In: ES:BX = where the bytes go, CX = how many
;; Out: carry = set after an error, AH = 0, or the error as <CassetteServices> gives it, BX = after the last byte, DX =
;; the number of bytes read
;; Also: READ_BLOCK (PCJR83)
.proc ReadTape
    push bx
    push cx
    push si
    mov si, 7                           ; the leaders to try
    call StartTape
    FindLeader:
    in al, BoardStatus
    and al, $10
    mov [TapeLevel], al
    mov dx, 16250                       ; give up after so many waits without an edge
    WaitForEdge:
    test byte [BreakPressed], $80
    jnz StopSearch
    dec dx
    jnz TryEdge
    StopSearch:
    jmp NotFound
    TryEdge:
    call ReadHalfPeriod
    jcxz WaitForEdge

    ; Half a period of a 1 is 1,184 counts of the timer, which go by twos, and half a period of a 0 is 592.
    mov dx, $0378
    mov cx, $0200                       ; this many half periods of 1s in a row are a leader
    cli                                 ; all interrupts off, where the PC masks the timer's alone
    NextLeaderBit:
    test byte [BreakPressed], $80
    jnz NotFound
    push cx
    call ReadHalfPeriod
    or cx, cx
    pop cx
    jz FindLeader
    cmp dx, bx                          ; carry = set for a 1
    jcxz AfterLeaderBit                 ; the leader is long enough
    jnc FindLeader                      ; a 0 came too soon
    loop NextLeaderBit
    AfterLeaderBit:
    jc NextLeaderBit                    ; still the leader
    call ReadHalfPeriod                 ; the 0's other half
    call ReadTapeByte
    cmp al, $16
    jne BadLeader
    pop si
    pop cx
    pop bx
    push cx
    NextBlock:
    mov word [TapeCrc], $FFFF
    mov dx, 256
    NextByte:
    test byte [BreakPressed], $80
    jnz NoData
    call ReadTapeByte
    jc NoData
    jcxz Counted                        ; the rest of the block isn't wanted
    es
    mov [bx], al
    inc bx
    dec cx
    Counted:
    dec dx
    jg NextByte
    call ReadTapeByte                   ; the check
    call ReadTapeByte
    sub ah, ah
    cmp word [TapeCrc], $1D0F           ; what it comes to when all is well
    jne HaveError
    jcxz End
    jmps NextBlock
    NoData:
    mov ah, 1
    HaveError:
    inc ah
    End:
    pop dx
    sub dx, cx                          ; the bytes that were read
    push ax
    test ah, $90                        ; the errors are 1 and 2, so this never jumps
    jnz StopReading
    call ReadTapeByte
    jmps StopReading
    BadLeader:
    dec si
    jz NotFound
    jmp FindLeader
    NotFound:
    pop si
    pop cx
    pop bx
    sub dx, dx
    mov ah, 4
    push ax
    StopReading:
    sti
    call StopMotor
    pop ax

    ; Carry = set when AH isn't 0.
    cmp ah, 1
    cmc
    ret
.endproc

;; Out: AL = the byte, carry = set when the data breaks off, TapeCrc = the check with the byte in it
;; Keeps: BX, CX
;; Also: READ_BYTE (PCJR83)
.proc ReadTapeByte
    push bx
    push cx
    mov cl, 8
    NextBit:
    push cx
    call ReadHalfPeriod
    jcxz NoData
    push bx
    call ReadHalfPeriod
    pop ax
    jcxz NoData

    ; A period is 2,368 counts for a 1, and 1,184 for a 0.
    add bx, ax
    cmp bx, $06F0
    cmc
    lahf                                ; the carry is for <AddToCrc> as well
    pop cx
    rcl ch, 1
    sahf
    call AddToCrc
    dec cl
    jnz NextBit
    mov al, ch
    clc
    Done:
    pop cx
    pop bx
    ret
    NoData:
    pop cx
    stc
    jmps Done
.endproc

;; Waits for the tape's level to change, and measures how long that took.
;; Out: BX = the timer's counts since the last change, CX = 0 when there was none
;; Keeps: DX
;; Also: READ_HALF_BIT (PCJR83)
.proc ReadHalfPeriod
    mov cx, 100
    mov ah, [TapeLevel]
    Wait:
    in al, BoardStatus
    and al, $10
    cmp al, ah
    loope Wait
    mov [TapeLevel], al
    mov al, $40                         ; holds counter 1, where the PC uses counter 0
    out TimerControl, al
    mov bx, [EdgeTime]
    in al, Timer1
    mov ah, al
    in al, Timer1
    xchg al, ah
    sub bx, ax                          ; it counts down
    mov [EdgeTime], ax
    ret
.endproc

;; Writes blocks of 256 bytes, as <ReadTape> reads them. The byte after the last one fills the last block.
;; In: ES:BX = the bytes, CX = how many
;; Out: AX = 0, BX = after the last byte, CX = 0
;; Also: WRITE_BLOCK (PCJR83)
.proc WriteTape
    push bx
    push cx
    in al, BoardControl                 ; counter 2 runs, and not to the speaker
    and al, $FD
    or al, 1
    out BoardControl, al
    mov al, $B6
    out TimerControl, al
    call StartTape
    mov ax, 1184
    call SetTimer2
    mov cx, $0800                       ; 2,048 1s
    NextLeaderBit:
    stc
    call WriteTapeBit
    loop NextLeaderBit
    cli                                 ; all interrupts off, where the PC masks the timer's alone
    clc                                 ; a 0
    call WriteTapeBit
    pop cx
    pop bx
    mov al, $16                         ; and the byte that says where the data starts
    call WriteTapeByte
    ; Falls into <WriteTapeBlock>.
.endproc

;; Writes the next 256 bytes and their check, and goes on until all are written, for <WriteTape>.
;; Also: WR_BLOCK (PCJR83)
.proc WriteTapeBlock
    mov word [TapeCrc], $FFFF
    mov dx, 256
    NextByte:
    es
    mov al, [bx]
    call WriteTapeByte
    jcxz Counted
    inc bx
    dec cx
    Counted:
    dec dx
    jg NextByte

    ; The check goes out inverted, the high byte first.
    mov ax, [TapeCrc]
    not ax
    push ax
    xchg ah, al
    call WriteTapeByte
    pop ax
    call WriteTapeByte
    or cx, cx
    jnz WriteTapeBlock
    push cx
    sti
    mov cx, 32                          ; 32 1s
    NextTrailerBit:
    stc
    call WriteTapeBit
    loop NextTrailerBit
    pop cx
    mov al, $B0                         ; counter 2 stops when it gets to 0
    out TimerControl, al
    mov ax, 1
    call SetTimer2
    call StopMotor
    sub ax, ax
    ret
.endproc

;; In: AL = the byte
;; Out: TapeCrc = the check with the byte in it
;; Keeps: AX, CX
;; Also: WRITE_BYTE (PCJR83)
.proc WriteTapeByte
    push cx
    push ax
    mov ch, al
    mov cl, 8
    NextBit:
    rcl ch, 1
    pushf                               ; the bit
    call WriteTapeBit
    popf
    call AddToCrc
    dec cl
    jnz NextBit
    pop ax
    pop cx
    ret
.endproc

;; Writes a bit: a period of about a millisecond for a 1, and half of that for a 0.
;; In: carry = the bit
;; Also: WRITE_BIT (PCJR83)
.proc WriteTapeBit
    mov ax, 1184
    jc HavePeriod
    mov ax, 592

    ; Counter 2's output goes to the tape. The new period starts when it is next through.
    HavePeriod:
    push ax
    WaitForHigh:
    in al, BoardStatus
    and al, $20
    jz WaitForHigh
    WaitForLow:
    in al, BoardStatus
    and al, $20
    jnz WaitForLow
    pop ax
    ; Falls into <SetTimer2>.
.endproc

;; In: AX = the count
;; Also: W31 (PCJR83)
.proc SetTimer2
    out Timer2, al
    mov al, ah
    out Timer2, al
    ret
.endproc

;; Adds a bit to <TapeCrc>, whose polynomial is $1021.
;; In: carry = the bit
;; Out: AX = <TapeCrc>
;; Also: CRC_GEN (PCJR83)
.proc AddToCrc
    mov ax, [TapeCrc]

    ; The overflow flag is set when the check's top bit isn't the same as the new one.
    rcr ax, 1
    rcl ax, 1
    clc
    jno Shift
    xor ax, $0810
    stc
    Shift:
    rcl ax, 1
    mov [TapeCrc], ax
    ret
.endproc

;; Starts the motor, and gives it 0.4 seconds to get up to speed.
;; Out: AH = 0, BL = 0, CX = 0
;; Also: BEGIN_OP (PCJR83)
.proc StartTape
    call StartMotor
    mov bl, $42
    NextWait:
    mov cx, $0700
    Wait:
    loop Wait
    dec bl
    jnz NextWait
    ret
.endproc

;; Starts a new line on the first printer.
;; Out: AH = the printer's status, DX = 0
;; Also: CRLF (PCJR83)
.proc PrintNewLine
    xor dx, dx
    xor ah, ah
    mov al, $0D
    int $17
    xor ah, ah
    mov al, $0A
    int $17
    ret
.endproc

; Characters 0 to 127, which are the PC's.
.include "../Bios/Font.asm"

;; The address of <TimeServices> in the PC's BIOS.
.proc TimeEntry
    jmp TimeServices
.endproc

;; Checks a cartridge's cyclic check, whose polynomial is $1021.
;; In: DS = its segment, SI = its offset, CX = its length
;; Out: zero = set when it is right, DX = the check
;; Also: CRC_CHECK (PCJR83)
.proc CheckCartridge
    mov bx, cx
    mov dx, $FFFF
    cld
    xor ah, ah
    mov cl, 4
    ;; Also: CRC_1 (PCJR83)
    NextByte:
    lodsb
    xor dh, al
    mov al, dh
    rol ax, cl
    xor dx, ax
    rol ax, 1
    xchg dh, dl
    xor dx, ax
    ror ax, cl
    and al, %11100000
    xor dx, ax
    ror ax, 1
    xor dh, al
    dec bx
    jnz NextByte
    or dx, dx
    ret
.endproc

;; For <CheckSerialZeros>: writes 0 to a register of an 8250, and reads the one after it.
;; In: DX = a port of an 8250, BL = the error's number
;; Out: AL = what the next port has, BL = the error's number and 1, DX = the next port
;; Also: RR1 (PCJR83)
.proc ReadNextRegister
    xor al, al
    out dx, al
    inc bl
    ; Falls into <ReadRegisterAfter>.
.endproc

;; In: DX = a port of an 8250
;; Out: AL = what the next port has, DX = the next port
;; Also: RR2 (PCJR83)
.proc ReadRegisterAfter
    inc dx
    ; Falls into <ReadRegister>.
.endproc

;; In: DX = a port
;; Out: AL = what it has
;; Also: RR3 (PCJR83)
.proc ReadRegister
    in al, dx
    ret
    .res $FFEA5-*
.endproc

;; Interrupt 8: a tick of the timer. Counts the time, turns the diskette drives' motors off when their time is up, and
;; calls interrupt $1C, which a program may take.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT (PCJR83)
.proc TimerInterrupt
    sti
    push ds
    push ax
    push dx
    call SetDataSegment
    inc word [Ticks]
    jnz HaveTime
    inc word [TicksHigh]
    HaveTime:
    cmp word [TicksHigh], 24            ; 24 hours are $1800B0 ticks
    jnz CountMotor
    cmp word [Ticks], $00B0
    jnz CountMotor
    sub ax, ax
    mov [TicksHigh], ax
    mov [Ticks], ax
    mov byte [MidnightPassed], 1
    CountMotor:
    dec byte [MotorCount]
    jnz Finish
    and byte [MotorsOn], $F0
    mov al, DISKETTE_NO_RESET           ; no motor, and the controller not held in reset
    out DisketteControl, al
    Finish:
    int $1C
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop dx
    pop ax
    pop ds
    iret
.endproc

;; Adds the bytes of a ROM.
;; In: DS = its segment, SI = its offset, CX = its length, AL = 0
;; Out: zero = set when the sum is 0, AL = the sum, SI = the byte after it, CX = 0
;; Also: ROS_CHECKSUM (PCJR83)
.proc RomSum
    ;; Also: RC_0 (PCJR83)
    NextByte:
    add al, [si]
    inc si
    loop NextByte
    or al, al
    ret
.endproc

;; The services for interrupts 8 to $1F, their offsets alone. The startup puts them into the vectors.
;; Also: VECTOR_TABLE (PCJR83)
VectorTable:
    .word TimerInterrupt-ROM_BASE
    .word KeyboardInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word DisketteInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word DisplayServices-ROM_BASE
    .word ReadEquipment-ROM_BASE
    .word ReadMemorySize-ROM_BASE
    .word DisketteServices-ROM_BASE
    .word SerialServices-ROM_BASE
    .word CassetteServices-ROM_BASE
    .word KeyboardServices-ROM_BASE
    .word PrinterServices-ROM_BASE
    .word $0000
    .word BootServices-ROM_BASE
    .word TimeServices-ROM_BASE
    .word DoNothing-ROM_BASE
    .word DoNothing-ROM_BASE
    .word ModeTables-ROM_BASE
    .word DisketteTable-ROM_BASE
    .word HighFont-ROM_BASE

;; Shows a message, up to its <CARRIAGE_RETURN>.
;; In: SI = the message, in the BIOS's segment
;; Also: P_MSG (PCJR83)
.proc PrintMessage
    NextCharacter:
    cs
    mov al, [si]
    inc si
    push ax
    call PrintCharacter
    pop ax
    cmp al, 13
    jne NextCharacter
    ret
.endproc

;; Sounds the speaker at 896 Hz for some quarter seconds at a time.
;; In: BL = how many quarter seconds
;; Out: AL = <BoardControl> as it was, AH = the same, BL = 0, CX = 0
;; Also: BEEP (PCJR83)
.proc Beep
    mov al, %10110110
    out TimerControl, al
    mov ax, $0533
    out Timer2, al
    mov al, ah
    out Timer2, al
    in al, BoardControl
    mov ah, al
    or al, 3
    out BoardControl, al
    sub cx, cx
    Wait:
    loop Wait
    dec bl
    jnz Wait
    mov al, ah
    out BoardControl, al
    ret
    iret
.endproc

;; Interrupt 5: prints the page that shows, unless that is going on already. <PrintScreenState> tells how it went.
;; Keeps: AX, BX, CX, DX, DS
;; Also: PRINT_SCREEN (PCJR83)
.proc PrintScreen
    sti
    push ds
    push ax
    push bx
    push cx
    push dx
    mov ax, TEST_DATA
    mov ds, ax
    cmp byte [PrintScreenState], 1
    jz Done
    mov byte [PrintScreenState], 1
    mov ah, 15
    int $10

    ; CH has the rows, and CL the columns.
    mov cl, ah
    mov ch, 25
    call PrintNewLine
    push cx
    mov ah, 3
    int $10
    pop cx
    push dx                             ; where the cursor was
    xor dx, dx
    ;; Also: PRI10 (PCJR83)
    NextCharacter:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    or al, al
    jnz HaveCharacter
    mov al, ' '
    ;; Also: PRI15 (PCJR83)
    HaveCharacter:
    push dx
    xor dx, dx
    xor ah, ah
    int $17
    pop dx
    test ah, $29
    jnz Failed
    inc dl
    cmp cl, dl
    jnz NextCharacter
    xor dl, dl
    mov ah, dl
    push dx
    call PrintNewLine
    pop dx
    inc dh
    cmp ch, dh
    jnz NextCharacter
    pop dx
    mov ah, 2
    int $10
    mov byte [PrintScreenState], 0
    jmps Done
    ;; Also: ERR10 (PCJR83)
    Failed:
    pop dx
    mov ah, 2
    int $10
    mov byte [PrintScreenState], $FF
    ;; Also: EXIT (PCJR83)
    Done:
    pop dx
    pop cx
    pop bx
    pop ax
    pop ds
    iret
.endproc

;; Starts Cassette BASIC, with the interrupt of the first Esc for the Keyboard Adventure.
;; Also: BAS_ENT (PCJR83)
.proc StartBasic
    sub ax, ax
    mov ds, ax
    mov word [TimerVector+4], FirstKey-ROM_BASE
    mov [BasicVector], ax
    mov word [BasicVector+2], $F600
    int $18
.endproc

;; Starts a counter of the timer.
;; In: AL = the timer's command, AH = the counter, BX = its count
;; Out: DX = the counter's port
;; Also: INIT_TIMER (PCJR83)
.proc SetTimer
    out TimerControl, al
    mov dx, Timer0
    add dl, ah
    mov al, bl
    out dx, al
    push dx
    pop dx
    mov al, bh
    out dx, al
    ret
.endproc

;; The first instruction, at the address where the 8088 starts.
.proc PowerOn
    jmpf BIOS_SEGMENT:Reset-ROM_BASE
.endproc

;; The BIOS's date, which programs may read.
ReleaseDate:
    .byte "06/01/83"

;; A byte of $FF, what tells a program that this is a PCjr, and the byte that makes the sum of the ROM's second half 0.
MachineType:
    .byte $FF, $FD, $7A
