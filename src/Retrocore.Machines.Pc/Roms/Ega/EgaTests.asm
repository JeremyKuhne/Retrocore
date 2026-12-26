; retrocore: style=strict

;; The tests at startup: of the other display adapter, of the EGA's signals and of its memory.

;; Looks for a CRT controller: writes $7F to a register of it and reads it back.
;;
;; It never finds one. <ReadCursorHigh> gives the port's high byte back in AH, so AX is at best $037F, and it is
;; compared with $007F. So <TestAdapters> goes on to the EGA at once, and all of <TestOtherAdapter> is never run.
;; In: AX = the controller's first port
;; Out: AX = 0; it should be 1 when there is one
;; Keeps: BX, DX
;; Also: CD_PRESENCE_TST (EGATR84)
.proc FindAdapter
    push bx
    mov bx, $007F                       ; the value that should come back
    mov di, bx
    push ax
    call ReadCursorHigh
    mov si, ax                          ; what was there, which isn't put back
    pop ax
    push ax
    call WriteCursorHigh
    pop ax
    push ax
    call ReadCursorHigh
    cmp ax, di
    pop ax
    jne Missing
    jmps Found
    nop
    Missing:
    xor ax, ax
    pop bx
    ret
    Found:
    mov ax, 1
    pop bx
    ret
.endproc

;; Reads the high byte of the cursor's address from a CRT controller.
;; In: AX = the controller's first port
;; Out: AL = the byte, AH = the port's high byte
;; Keeps: BX, CX, DX
;; Also: RD_CURSOR (EGATR84)
.proc ReadCursorHigh
    push dx
    mov dx, ax
    mov al, CRTC_CURSOR
    out dx, al
    inc dx
    in al, dx
    pop dx
    ret
.endproc

;; Writes $7F as the high byte of the cursor's address.
;; In: AX = the controller's first port
;; Keeps: AX, BX, CX, DX
;; Also: WR_CURSOR (EGATR84)
.proc WriteCursorHigh
    push ax
    push dx
    mov dx, ax
    mov ah, CRTC_CURSOR
    mov al, $7F
    call OutIndexed
    pop dx
    pop ax
    ret
.endproc

;; Tests the other display adapter, if there is one, and then the EGA.
;; Out: BP = 0, or 1 when a test of the EGA failed
;; Also: POST (EGATR84)
.proc TestAdapters
    ; With a color monitor on the EGA, the other adapter can only be an MDA.
    call SetDataSegment
    test byte [EgaState], MONOCHROME_MONITOR
    jne LookForCga
    mov ax, $03B4
    call FindAdapter
    cmp ax, 1
    je FoundMda
    jmp TestEga
    FoundMda:
    mov ah, DISPLAY_MONOCHROME
    jmps TestOtherAdapter

    ; With a monochrome one, only a CGA.
    LookForCga:
    mov ax, $03D4
    call FindAdapter
    cmp ax, 1
    je FoundCga
    jmp TestEga
    FoundCga:
    mov ah, DISPLAY_COLOR_80
    ; Falls into <TestOtherAdapter>.
.endproc

;; Tests an MDA or a CGA, as the PC's BIOS tests its first display: the memory, a bar at the top of the screen, and the
;; two signals in the status. A fault only sounds, a long beep and two short ones. <FindAdapter> keeps it from ever
;; running.
;; In: AH = <DISPLAY_MONOCHROME> for an MDA, <DISPLAY_COLOR_80> for a CGA; DS = 0
;; Also: OVER (EGATR84)
.proc TestOtherAdapter
    push ax

    ; BX = the memory's segment, DX = the mode register, CX = the memory's bytes, AL = a mode with no picture.
    mov bx, $B000
    mov dx, MonochromeModePort
    mov cx, $1000
    mov al, 1
    cmp ah, DISPLAY_MONOCHROME
    je HaveAdapter
    mov bh, $B8
    mov dl, <ColorModePort
    mov ch, $40
    dec al
    HaveAdapter:
    out dx, al

    ; A machine that starts again keeps its memory.
    mov bp, [RestartFlag]
    cmp bp, WARM_START
    mov es, bx
    je MemoryDone
    mov ds, bx
    call TestMemory
    jne Fault

    ; The bar: 40 spaces, black on white.
    MemoryDone:
    pop ax
    push ax
    mov ax, $7020
    sub di, di
    mov cx, $0028
    rep
    stosw

    ; DX = the status.
    pop ax
    push ax
    cmp ah, DISPLAY_MONOCHROME
    mov dx, MonochromeStatus
    je HaveStatus
    mov dl, <ColorStatus
    HaveStatus:
    mov ah, 8                           ; the vertical retrace on a CGA, the dots on an MDA

    ; The signal must come, and go again.
    NextSignal:
    sub cx, cx
    WaitForSignal:
    in al, dx
    and al, ah
    jne SawSignal
    loop WaitForSignal
    jmps Fault
    SawSignal:
    sub cx, cx
    WaitForEnd:
    in al, dx
    and al, ah
    je SignalGood
    loop WaitForEnd
    Fault:
    mov dx, $0102                       ; one long beep, two short ones
    call ErrorBeep
    jmps Done
    SignalGood:
    mov cl, 3                           ; bit 3, then bit 0
    shr ah, cl
    jne NextSignal
    Done:
    pop ax
    jmps TestEga
.endproc

;; Tests 16K of memory, as <TestMemory> does. Nothing calls it.
;; In: DS = the memory's segment, ES = the same
;; Out: zero = clear, AL = the bits that were wrong
;; Also: STGTST (EGATR84)
.proc TestMemory16K
    mov cx, $4000
    ; Falls into <TestMemory>.
.endproc

;; Tests memory: fills it with $AA, and goes over it down and up by turns, reading what the last pass wrote and writing
;; something else.
;;
;; It ends only at a fault. In the PC's BIOS, which has the same test, `PassUp` gives DX new bytes to write, 1 and 0,
;; and the pass that reads 0 is the last. That instruction is missing here, so the bytes go on being $55 and $FF. No
;; machine comes to it, as <TestOtherAdapter> is never run.
;; In: CX = the number of bytes, DS = the memory's segment, ES = the same
;; Out: zero = clear, AL = the bits that were wrong
;; Also: STGTST_CNT (EGATR84)
.proc TestMemory
    cld
    mov bx, cx
    mov ax, $AAAA                       ; AH = what to read next; AL = the same, to fill with
    mov dx, $FF55                       ; DL and DH = what to write next, and after that
    sub di, di
    rep
    stosb

    ; The last byte, and down from there.
    PassDown:
    dec di
    std
    Pass:
    mov si, di
    mov cx, bx
    NextByte:
    lodsb
    xor al, ah                          ; the byte's wrong bits
    jne Done
    mov al, dl
    stosb
    loop NextByte
    and ah, ah                          ; had it read 0, the test would end
    je Good

    ; The byte just written is the one to read next.
    mov ah, al
    xchg dh, dl
    and ah, ah                          ; it never is
    jne PassUp
    mov dl, ah                          ; so that the last pass would write 0 again
    jmps PassDown

    ; A pass that ends below 0 goes up again, and one that ends above the memory goes down.
    PassUp:
    cld
    inc di
    je Pass
    dec di
    jmps PassDown
    Good:
    mov al, 0
    Done:
    cld
    ret
.endproc

;; Tests the EGA's signals in mode 7, or in mode 1 with a color monitor: that the vertical retrace comes and goes, how
;; many lines there are, how long a picture takes, and that the attribute controller gives out what is on the screen.
;; The memory comes next. A fault sounds a long beep and three short ones.
;;
;; Each fault puts a number in BL, 0 to 7 or $10 and $20 with the outputs that were read, but nothing uses it:
;; <ErrorBeep> changes BL.
;; Out: BP = 0, or 1 when a test failed
;; Also: POD14 (EGATR84)
.proc TestEga
    ; The timer is to count once, and has the low byte of its count now. The high one starts it.
    sub sp, 10                          ; [bp+2] = the lines, [bp+4] and [bp+6] = the time's limits
    mov bp, sp
    call SetDataSegment
    mov al, TIMER0_ONCE
    out TimerControl, al
    mov al, 0
    out Timer0, al
    test byte [EgaState], MONOCHROME_MONITOR
    je ColorMonitor

    ; A monochrome monitor: 350 lines, 18334 to 29287 counts of the timer, or 15 to 25 thousandths of a second. The
    ; timer counts down from 0. A line gets 40 columns.
    call StartMonochrome
    mov word [bp+2], 350
    mov word [bp+4], $8D99
    mov word [bp+6], $B862
    mov dl, <MonochromeCrtc
    mov ah, CRTC_LAST_COLUMN
    mov al, $27
    call OutIndexed
    mov dl, <MonochromeStatus
    jmps HaveMonitor

    ; A color one: 200 lines, or 350 with an Enhanced Color Display, whose lines get 21 columns.
    ColorMonitor:
    call StartColor40
    call IsEnhanced
    jae Lines200
    mov dl, <ColorCrtc
    mov ah, CRTC_LAST_COLUMN
    mov al, $14
    call OutIndexed
    mov word [bp+2], 350
    jmps ColorLimits
    nop
    Lines200:
    mov word [bp+2], 200

    ; 15264 to 24404 counts, or 13 to 20 thousandths of a second.
    ColorLimits:
    mov word [bp+4], $A0AC
    mov word [bp+6], $C460
    mov dl, <ColorStatus

    ; Page 0.
    HaveMonitor:
    mov ax, $0500
    int $10

    ; The vertical retrace must come.
    sub cx, cx
    WaitForRetrace:
    in al, dx
    test al, 8
    jne InRetrace
    loop WaitForRetrace
    mov bl, 0
    jmp Fault

    ; The timer starts, and the retrace must end.
    InRetrace:
    mov al, 0
    out Timer0, al
    sub bx, bx
    xor cx, cx
    WaitForPicture:
    in al, dx
    test al, 8
    je NextLine
    loop WaitForPicture
    mov bl, 1
    jmp Fault

    ; A line's dots must come, not in a vertical retrace.
    NextLine:
    sub cx, cx
    WaitForLine:
    in al, dx
    test al, 1
    je InLine
    test al, 8
    jne PictureDone
    loop WaitForLine
    mov bl, 2
    jmp Fault
    RetraceInLine:
    mov bl, 3
    jmp Fault
    LineTooLong:
    mov bl, 4
    jmp Fault
    InLine:
    test al, 8
    jne RetraceInLine

    ; The line must end.
    WaitForLineEnd:
    in al, dx
    test al, 1
    loope WaitForLineEnd
    jcxz LineTooLong
    inc bx                              ; BX counts the lines
    je PictureDone
    test al, 8
    je NextLine

    ; The timer's count is held to be read. First the lines are looked at.
    PictureDone:
    mov al, TIMER0_LATCH
    out TimerControl, al
    cmp bx, [bp+2]
    je LinesGood
    mov bl, 5
    jmps Fault
    LinesGood:
    in al, Timer0
    mov ah, al
    nop
    in al, Timer0
    xchg ah, al
    nop
    nop

    ; The limits are above $8000 and the numbers compared as signed ones. A count below $8000, for a picture that is far
    ; too long, passes here and fails as too short.
    cmp ax, [bp+4]
    jge NotTooLong
    mov bl, 6
    jmps Fault
    NotTooLong:
    cmp ax, [bp+6]
    jle TimeGood
    mov bl, 7
    jmps Fault

    ; 80 white blocks. Color 15 gets all six of its bits.
    TimeGood:
    mov ax, $09DB
    mov bx, 15
    mov cx, 80
    int $10
    in al, dx                           ; makes the attribute controller take a register's number next
    push dx
    mov dl, <AttributeController
    mov ah, $0F
    mov al, $3F
    call OutIndexed

    ; AL = the register's value: in bits 4 and 5 which two outputs the status shows, and all four planes on. AH is the
    ; same, but 0 the first time.
    mov ax, $000F
    pop dx
    NextOutputs:
    push ax
    push dx
    mov dl, <AttributeController
    mov ah, COLOR_PLANES+PICTURE_ON
    call OutIndexed
    pop dx
    pop ax

    ; Both kinds of value must come: a bit set, and both clear.
    sub cx, cx
    WaitForSet:
    in al, dx
    test al, $30
    jne SawSet
    loop WaitForSet
    mov bl, $10
    or bl, ah
    jmps Fault
    nop
    SawSet:
    sub cx, cx
    WaitForClear:
    in al, dx
    test al, $30
    je SawClear
    loop WaitForClear
    mov bl, $20
    or bl, ah
    jmps Fault

    ; The first two are tested twice, as AH was 0 and becomes $0F.
    SawClear:
    inc ah
    cmp ah, $30
    je SignalsGood
    or ah, $0F
    mov al, ah
    jmps NextOutputs
    Fault:
    mov cx, 6                           ; it isn't needed
    mov dx, $0103                       ; one long beep, three short ones
    call ErrorBeep

    ; The timer goes back to its square wave, with 65536 as the count.
    add sp, 10
    mov al, TIMER0_SQUARE
    out TimerControl, al
    sub al, al
    out Timer0, al
    nop
    nop
    out Timer0, al
    mov bp, 1
    jmp ReturnToStartup

    ; The same, and on to the memory.
    SignalsGood:
    call SetDataSegment
    mov ax, $0500
    int $10
    mov al, TIMER0_SQUARE
    out TimerControl, al
    sub al, al
    out Timer0, al
    nop
    nop
    out Timer0, al
    add sp, 10
    mov bp, 0
    ; Falls into <TestEgaMemory>.
.endproc

;; Tests the EGA's memory, a plane at a time, and finds how much there is. Then the displays get their modes again. A
;; fault sounds a long beep and three short ones.
;; Out: BP = 0, or 1 when the memory failed
;; Also: MEM_TEST (EGATR84)
.proc TestEgaMemory
    push ds
    call SetDataSegment

    ; Mode 15 with a monochrome monitor, or mode 14. The size isn't known yet, so <MEMORY_BITS> are all set for mode 15,
    ; to get the values for more than 64K.
    test byte [EgaState], MONOCHROME_MONITOR
    je ColorMonitor
    or byte [Equipment], DISPLAY_MONOCHROME
    mov ax, $000F                       ; AX gets it again
    or byte [EgaState], MEMORY_BITS
    mov ax, $000F
    jmps SetGraphics
    ColorMonitor:
    and byte [Equipment], <~DISPLAY_BITS
    or byte [Equipment], DISPLAY_COLOR_80
    mov ax, $000E
    SetGraphics:
    int $10

    ; [bp+2] = the memory of all planes, [bp+4] = that of one, both in units of 1024 bytes.
    sub sp, 6
    mov bp, sp
    mov ax, PLANES_SEGMENT
    mov ds, ax
    mov es, ax
    mov word [bp+2], 0
    mov word [bp+4], 0

    ; Plane 0. Showing no planes keeps the test off the screen.
    mov dh, EGA_PORTS
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+1
    call OutIndexed
    mov dl, <GraphicsController
    mov ax, READ_PLANE*256+0
    call OutIndexed
    push dx
    mov dl, <ColorStatus
    in al, dx
    mov dl, <AttributeController
    mov ax, (COLOR_PLANES+PICTURE_ON)*256
    call OutIndexed
    call FindSize
    cmp ah, 0
    je Size0Good
    jmp EgaMemoryFault
    Size0Good:
    call TestPlane
    cmp ah, 0
    je Plane0Good
    jmp EgaMemoryFault

    ; Plane 1.
    Plane0Good:
    pop dx
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+2
    call OutIndexed
    mov dl, <GraphicsController
    mov ax, READ_PLANE*256+1
    call OutIndexed
    push dx
    mov dl, <ColorStatus
    in al, dx
    mov dl, <AttributeController
    mov ax, (COLOR_PLANES+PICTURE_ON)*256
    call OutIndexed
    mov word [bp+4], 0
    call FindSize
    cmp ah, 0
    je Size1Good
    jmp EgaMemoryFault
    Size1Good:
    call TestPlane
    cmp ah, 0
    je Plane1Good
    jmp EgaMemoryFault

    ; Plane 2.
    Plane1Good:
    pop dx
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+4
    call OutIndexed
    push dx
    mov dl, <GraphicsController
    mov ax, READ_PLANE*256+2
    call OutIndexed
    mov dl, <ColorStatus
    in al, dx
    mov dl, <AttributeController
    mov ax, (COLOR_PLANES+PICTURE_ON)*256
    call OutIndexed
    mov word [bp+4], 0
    call FindSize
    cmp ah, 0
    je Size2Good
    jmps EgaMemoryFault
    nop
    Size2Good:
    call TestPlane
    cmp ah, 0
    je Plane2Good
    jmps EgaMemoryFault
    nop

    ; Plane 3.
    Plane2Good:
    pop dx
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+8
    call OutIndexed
    mov dl, <GraphicsController
    mov ax, READ_PLANE*256+3
    call OutIndexed
    push dx
    mov dl, <ColorStatus
    in al, dx
    mov dl, <AttributeController
    mov ax, (COLOR_PLANES+PICTURE_ON)*256
    call OutIndexed
    mov word [bp+4], 0
    call FindSize
    cmp ah, 0
    jne EgaMemoryFault
    call TestPlane
    cmp ah, 0
    jne EgaMemoryFault
    push bp
    mov bp, 0

    ; SI = where the numbers are. The memory less 64K, in units of 64K, goes to <MEMORY_BITS>.
    TestDone:
    pop si
    pop dx
    call SetDataSegment
    ss
    mov bx, [si+2]
    mov cl, 6
    shr bx, cl                          ; units of 64K
    dec bx
    mov cl, 5                           ; bits 5 and 6
    shl bx, cl
    and bl, $60
    and byte [EgaState], <~MEMORY_BITS
    or [EgaState], bl
    or byte [EgaState], WAIT_FOR_RETRACE

    ; The displays' modes again. BP comes through them.
    mov bl, [EgaSwitches]
    call SetUpDisplays
    add sp, 6
    pop ds
    jmp ReturnToStartup
.endproc

;; Sounds a fault of the EGA's memory and ends <TestEgaMemory>.
;; Out: BP = 1
;; Also: EGA_MEM_ERROR (EGATR84)
.proc EgaMemoryFault
    mov dx, $0103                       ; one long beep, three short ones
    call ErrorBeep
    push bp
    mov bp, 1
    jmps TestEgaMemory::TestDone
.endproc

;; Tests the plane that is chosen, and adds its size to the total.
;; In: BP = <TestEgaMemory>'s numbers, where the word at BP+2 is the total and the one at BP+4 is the plane's size
;; Out: AH = 0 when it is good
;; Also: MEMORY_OK (EGATR84)
.proc TestPlane
    mov bx, PLANES_SEGMENT
    mov ds, bx
    mov es, bx

    ; CX = its words.
    mov ax, [bp+4]
    mov ch, al
    sub cl, cl
    shl cx, 1
    call TestWords
    cmp ah, 0
    jne Done
    mov ax, [bp+4]
    add [bp+2], ax
    mov ax, 0
    Done:
    ret
.endproc

;; Tests the chosen plane, and leaves it full of zeros: every value in its first byte, and then $AA55 and $55AA in all
;; its words. A machine that starts again only gets the zeros.
;; In: CX = the number of words, ES = the segment
;; Out: AH = 0 when it is good
;; Also: PODSTG (EGATR84)
.proc TestWords
    push bp
    cld
    sub di, di
    sub ax, ax
    call SetDataSegment
    mov bx, [RestartFlag]               ; while DS is still 0
    cmp bx, WARM_START
    mov dx, es
    mov ds, dx
    je ClearOnly
    cmp bx, OTHER_WARM_START
    je ClearOnly

    ; Each value from 0 to 255 in the first byte.
    NextValue:
    mov [di], al
    mov al, [di]
    xor al, ah
    jne Fault
    inc ah
    mov al, ah
    jne NextValue

    ; Up: $AA55 in every word.
    mov bp, cx
    mov ax, $AA55
    mov bx, ax
    mov dx, $55AA
    rep
    stosw

    ; Down: read it, and write $55AA.
    dec di
    dec di
    std
    mov si, di
    mov cx, bp
    NextDown:
    lodsw
    xor ax, bx
    jne Fault
    mov ax, dx
    stosw
    loop NextDown

    ; Up: read that, and write 0, which is what comparing it leaves.
    mov cx, bp
    cld
    inc si
    inc si
    mov di, si
    NextUp:
    lodsw
    xor ax, dx
    jne Fault
    stosw
    loop NextUp

    ; Down: read the zeros.
    std
    dec si
    dec si
    mov cx, bp
    NextZero:
    lodsw
    or ax, ax
    jne Fault
    loop NextZero
    jmps Done

    ; AH = 1 when a word's high byte was wrong, and 2 more for the low one. For the first byte's test, AH still has the
    ; value, so it comes to 3, or to 2 when that was 0.
    Fault:
    mov cx, ax
    xor ah, ah
    or ch, ch
    je HighByteGood
    mov ah, 1
    HighByteGood:
    or cl, cl
    je Done
    add ah, 2
    Done:
    pop bp
    cld
    ret

    ; All four planes at once.
    ClearOnly:
    push ax
    push dx
    mov dh, EGA_PORTS
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+$0F
    call OutIndexed
    pop dx
    pop ax
    rep
    stosw

    ; The flag is written with the value it has.
    call SetDataSegment
    mov [RestartFlag], bx
    mov ds, dx
    jmps Done
.endproc

;; Finds how much memory the chosen plane has, 16K at a time up to 64K, and fills it with zeros.
;;
;; When the first word already fails, AX has its wrong bits, so a fault that is only in the low byte leaves AH at 0,
;; with no memory counted. <TestWords> then finds it, unless the machine only starts again.
;; In: DS = <PLANES_SEGMENT>, BP = <TestEgaMemory>'s numbers, where the word at BP+4 is 0 and gets the size in units of
;;     1024 bytes
;; Out: AH = 0 when there is any memory
;; Also: HOW_BIG (EGATR84)
.proc FindSize
    mov dx, ds
    sub bx, bx
    NextBlock:
    mov es, dx
    sub di, di
    mov ax, $AA55
    mov cx, ax
    es
    mov [di], ax
    mov al, $0F                         ; AL gets the word's low byte next
    es
    mov ax, [di]
    xor ax, cx
    jne AtEnd
    mov cx, $2000                       ; 16K, in words; AX is 0
    rep
    stosw
    add dx, $400
    add bx, 16
    cmp dh, $B0
    jne NextBlock
    jmps AtEnd
    nop
    AtEnd:
    cmp dh, $A0
    je Done
    HasMemory:
    add [bp+4], bx
    mov ax, 0
    Done:
    ret
.endproc

;; Sounds a fault: long beeps, and then short ones.
;; In: DH = the long beeps, DL = the short ones
;; Keeps: SI, DI, BP, DS, ES
;; Also: ERR_BEEP (EGATR84)
.proc ErrorBeep
    pushf
    cli
    push ds
    call SetDataSegment
    or dh, dh
    je NextShort
    NextLong:
    mov bl, 6
    call Beep
    LongPause:
    loop LongPause
    dec dh
    jne NextLong
    NextShort:
    mov bl, 1
    call Beep
    ShortPause:
    loop ShortPause
    dec dl
    jne NextShort

    ; Two more pauses at the end.
    LastPause1:
    loop LastPause1
    LastPause2:
    loop LastPause2
    pop ds
    popf
    ret
.endproc
