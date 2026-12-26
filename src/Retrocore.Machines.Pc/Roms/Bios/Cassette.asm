; retrocore: style=strict

;; The memory's size, what the machine has, and the cassette.

;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: DS
;; Also: MEMORY_SIZE_DET (PCTR83)
.proc ReadMemorySize
    sti
    push ds
.if VERSION = 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    mov ax, [MemorySize]
    pop ds
    iret
.if VERSION = 3
    .res $FF84D-*, $FF
.endif
.endproc

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: DS
;; Also: EQUIPMENT (PCTR83)
.proc ReadEquipment
    sti
    push ds
.if VERSION = 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    mov ax, [Equipment]
    pop ds
    iret
.if VERSION = 3
    .res $FF859-*, $FF
.endif
.endproc

;; Interrupt $15: the cassette's services.
;; In: AH = 0 to start the motor, 1 to stop it, 2 to read CX bytes to ES:BX, 3 to write CX bytes from ES:BX
;; Out: carry = set after an error, AH = 0, or 1 when the data doesn't match its check, 2 when it breaks off, 4 when
;;     none was found, $80 when there is no such function, BX = after the last byte, DX = the number of bytes read, CX =
;;     0 after writing
;; Keeps: DS
;; Also: CASSETTE_IO (PCTR83)
.proc CassetteServices
    sti
    push ds
.if VERSION = 3
    call SetDataSegment
    and byte [BreakPressed], $7F        ; Ctrl and Break ends a read
.else
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    and byte [BreakPressed], $7F
    pop ax
.endif
    call DoCassette
    pop ds
    retf 2                              ; drops the flags that the interrupt saved
.endproc

;; Does a function of <CassetteServices>.
;; Also: W1 (PCTR83)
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
;; Also: MOTOR_ON (PCTR83)
.proc StartMotor
    in al, BoardControl
    and al, $F7
    Write:
    out BoardControl, al
    sub ah, ah
    ret
.endproc

;; Out: AH = 0, carry = clear
;; Also: MOTOR_OFF (PCTR83)
.proc StopMotor
    in al, BoardControl
    or al, 8
    jmps StartMotor::Write
.endproc

;; Reads blocks of 256 bytes, each with a check of 16 bits after it. Before the first there is a leader of 1s, a 0, and
;; a byte of $16.
;; In: ES:BX = where the bytes go, CX = how many
;; Out: carry = set after an error, AH = 0, or the error as <CassetteServices> gives it, BX = after the last byte, DX =
;;     the number of bytes read
;; Also: READ_BLOCK (PCTR83)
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
.if VERSION = 3
    jnz StopSearch
.else
    jz CountDown
    jmp NotFound
.endif
    CountDown:
    dec dx
    jnz TryEdge
.if VERSION = 3
    StopSearch:
.endif
    jmp NotFound
    TryEdge:
    call ReadHalfPeriod
    jcxz WaitForEdge

    ; Half a period of a 1 is 1,184 counts of the timer, which go by twos, and half a period of a 0 is 592.
    mov dx, $0378
    mov cx, $0200                       ; this many 1s in a row are a leader
    in al, InterruptMask                ; no timer's interrupt, which would take too long
    or al, 1
    out InterruptMask, al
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
.if VERSION = 3
    test ah, $90                        ; the errors are 1 and 2, so this never jumps
.else
    test ah, 3
.endif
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
    in al, InterruptMask
    and al, $FE
    out InterruptMask, al
    call StopMotor
    pop ax

    ; Carry = set when AH isn't 0.
    cmp ah, 1
    cmc
    ret
.endproc

;; Out: AL = the byte, carry = set when the data breaks off, TapeCrc = the check with the byte in it
;; Keeps: BX, CX
;; Also: READ_BYTE (PCTR83)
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
;; Also: READ_HALF_BIT (PCTR83)
.proc ReadHalfPeriod
    mov cx, 100
    mov ah, [TapeLevel]
    Wait:
    in al, BoardStatus
    and al, $10
    cmp al, ah
    loope Wait
    mov [TapeLevel], al
    mov al, 0                           ; hold counter 0's count
    out TimerControl, al
.if VERSION >= 2
    mov bx, [EdgeTime]
.endif
    in al, Timer0
    mov ah, al
    in al, Timer0
    xchg al, ah
.if VERSION = 1
    mov bx, [EdgeTime]
.endif
    sub bx, ax                          ; it counts down
    mov [EdgeTime], ax
    ret
.endproc

;; Writes blocks of 256 bytes, as <ReadTape> reads them. The last byte is written again to fill the last block.
;; In: ES:BX = the bytes, CX = how many
;; Out: AX = 0, BX = after the last byte, CX = 0
;; Also: WRITE_BLOCK (PCTR83)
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
    clc                                 ; a 0
    call WriteTapeBit
    pop cx
    pop bx
    mov al, $16                         ; and the byte that says where the data starts
    call WriteTapeByte
    ; Falls into <WriteTapeBlock>.
.endproc

;; Writes the next 256 bytes and their check, and goes on until all are written, for <WriteTape>.
;; Also: WR_BLOCK (PCTR83)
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

    ; The check goes out with its bits turned round, the high byte first.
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
;; Also: WRITE_BYTE (PCTR83)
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
;; Out: AX = the period that was set
;; Also: WRITE_BIT (PCTR83)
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
;; Also: W31 (PCTR83)
.proc SetTimer2
    out Timer2, al
    mov al, ah
    out Timer2, al
    ret
.endproc

;; Adds a bit to <TapeCrc>, whose polynomial is $1021.
;; In: carry = the bit
;; Out: AX = <TapeCrc>
;; Also: CRC_GEN (PCTR83)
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
;; Also: BEGIN_OP (PCTR83)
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

.if VERSION = 3

;; What follows the place and the wrong bits of bad memory.
;; Also: E1 (PCTR83)
MemoryMessage:
    .byte " 201", CARRIAGE_RETURN, LINE_FEED
    .res $FFA6E-*, $FF
.endif
