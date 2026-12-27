; retrocore: style=strict

;; The VGA's own startup, which the PC's BIOS calls in the middle of its tests: the vectors, the search for a second
;; display adapter, the tests, and the two displays' first modes.

;; What the PC's BIOS looks for from $C0000 on to find a display adapter's ROM: these two bytes, and then the ROM's size
;; in units of 512 bytes. All its bytes must add up to 0. <Checksum> makes them.
Signature:
    .byte $55, $AA
    .byte 48

;; Where the PC's BIOS calls the ROM, with a far call.
;; Out: BP = its value from before, or 2 or 3 when a test failed, but for the one of the monitor's load
.proc StartAdapter
    jmps SetUpAdapter
.endproc

;; The ROM's part number, the copyright and the date.
PartNumber:
    .byte "7400"
    .byte "8222554 (C)COPYRIGHT IBM Corp. 1984, 1986 "
    .byte "10/27/86"

;; Takes the display's interrupts over, finds out about a second adapter, tests the VGA and sets a mode on each display.
;;
;; A test that fails leaves an error in BP, and the startup goes on. Only the first one that fails sounds the speaker.
;; When only the monitor's load is wrong, BP is 1 and the caller doesn't get it.
;; Out: BP = its value from before, or 2 or 3 when another test failed
.proc SetUpAdapter
    push bp
    cs
    mov ds, [ZeroSegment-VGA_BASE]

    ; Function $12's $32 with AL = 1 tells an adapter that has the display's interrupt now to stop answering. The PC's
    ; own services don't have the function.
    mov ax, $1200+1
    mov bl, ADAPTER_ACCESS
    int $10

    ; The vectors. A program's interrupt $10 goes on to <VGA_INTERRUPT>, and the PC's own services, which always start
    ; at $F000:$F065, become interrupt $42.
    cli
    mov word [DisplayVector], DisplayServices-VGA_BASE
    mov [DisplayVector+2], cs
    mov word [VgaDisplayVector], HandleServices-VGA_BASE
    mov [VgaDisplayVector+2], cs
    mov word [OtherDisplayVector], $F065
    mov word [OtherDisplayVector+2], $F000
    mov word [SaveTable], DefaultSaveTable-VGA_BASE
    mov [SaveTable+2], cs
    mov word [UpperFontVector], UpperFont-VGA_BASE
    mov [UpperFontVector+2], cs
    mov word [FontVector], SmallFont-VGA_BASE
    mov [FontVector+2], cs
    sti
    mov byte [VgaState], ONLY_ADAPTER|LINES_400
    mov byte [EgaState], MEMORY_BITS
    call FindOtherAdapter

    ; The adapter is made ready through its setup mode, as a card in a PS/2 is: in that mode, bit 0 of <SetupEnable>
    ; turns it on.
    cli
    mov dx, DisplayEnable
    mov ax, DISPLAY_ENABLED_SETUP
    out dx, ax
    mov dx, SetupEnable
    mov ax, 1
    out dx, ax
    mov dx, DisplayEnable
    mov ax, DISPLAY_ENABLED
    out dx, ax

    ; An 8514/A, if there is one, lets the VGA's picture through.
    mov dx, Adapter8514Control
    xor ax, ax
    out dx, ax
    sti

    ; The registers get the values for the tests.
    push cs
    pop es
    mov di, $03B4
    mov bx, MonochromeTestMode-VGA_BASE
    test byte [EgaState], MONOCHROME_PORTS
    jne HavePorts
    mov di, $03D4
    mov bx, ColorTestMode-VGA_BASE
    HavePorts:
    mov [CrtcPort], di
    call WriteValues

    ; The feature connector's outputs are 0.
    xor al, al
    out dx, al
    call LoadTestPalette

    ; The tests, which note their errors in BP.
    xor bp, bp
    call TestSignals
    call TestMemory
    call TestConverters
    test byte [VgaState], ONLY_ADAPTER
    jne ReadConnector
    call TestOtherAdapter
    ReadConnector:
    call ReadFeatures
    and al, $F0
    mov [EgaSwitches], al               ; the features in bits 4 to 7; the switches come later
    call SetFirstModes
    call FindCombination

    ; With an error, the BP from before is thrown away.
    cmp bp, 2
    jb NoError
    pop bx
    retf
    NoError:
    pop bp
    retf
.endproc

;; Finds out whether there is a second display adapter, a CGA or an MDA, by looking for its CRT controller while the
;; VGA's is at the other address. If there is, the VGA takes the address that is left, and the other adapter gets its
;; mode now.
;;
;; In: DS = 0
.proc FindOtherAdapter
    mov bh, 0                           ; has no use; both ways set it

    ; The VGA goes to $3B4. Is something at $3D4?
    mov dx, MiscellaneousState
    in al, dx
    and al, $FE
    mov dx, MiscellaneousOutput
    out dx, al
    mov dl, <ColorCrtc
    call HasCrtController
    jne NoColorAdapter

    ; There is: a color adapter, so the VGA keeps to the monochrome addresses.
    mov al, 3                           ; 80 by 25 characters on a CGA
    mov bh, DISPLAY_COLOR_80
    or byte [EgaState], MONOCHROME_PORTS
    jmps HaveAdapter

    ; The VGA goes to $3D4. Is something at $3B4?
    NoColorAdapter:
    mov dx, MiscellaneousState
    in al, dx
    or al, 1
    mov dx, MiscellaneousOutput
    out dx, al
    mov dl, <MonochromeCrtc
    call HasCrtController
    jne Done
    mov al, 7                           ; an MDA's mode
    mov bh, DISPLAY_MONOCHROME
    and byte [EgaState], <~MONOCHROME_PORTS
    HaveAdapter:
    and byte [VgaState], <~ONLY_ADAPTER
    and byte [Equipment], <~DISPLAY_BITS
    or [Equipment], bh
    mov ah, 0
    int $42
    Done:
    ret
.endproc

;; Sets the first mode on the VGA, by its monitor and by what the other adapter leaves. When <TestConverters> found no
;; monitor on the VGA and there is another adapter, that one gets a mode after it, so that it is the display in use.
;; In: DS = 0, bit 3 of <EgaState> = 1 when the VGA has no monitor
.proc SetFirstModes
    ; A VGA that is alone goes by its monitor: a color one, 80 columns in color; a monochrome one or none, an MDA's
    ; mode.
    test byte [VgaState], ONLY_ADAPTER
    je HaveMonitor
    or byte [EgaState], MONOCHROME_PORTS
    test byte [EgaState], OTHER_ADAPTER
    jne HaveMonitor
    test byte [VgaState], MONOCHROME_MONITOR
    jne HaveMonitor
    and byte [EgaState], <~MONOCHROME_PORTS
    HaveMonitor:
    test byte [EgaState], MONOCHROME_PORTS
    jne Monochrome
    mov bx, DISPLAY_COLOR_80*256+$09
    mov al, 3
    jmps SetMode
    Monochrome:
    mov bx, DISPLAY_MONOCHROME*256+$0B
    mov al, 7
    SetMode:
    and byte [Equipment], <~DISPLAY_BITS
    or [Equipment], bh
    and byte [EgaSwitches], <~SWITCH_BITS
    or [EgaSwitches], bl
    mov bl, [EgaState]
    and byte [EgaState], <~OTHER_ADAPTER

    ; The mode is set as if there were a second adapter, so that the VGA keeps to its ports.
    mov bh, [VgaState]
    and byte [VgaState], <~ONLY_ADAPTER
    mov ah, 0
    int $10
    and bh, ONLY_ADAPTER
    or [VgaState], bh

    ; Without a monitor on the VGA, the other adapter comes last and is the one in use.
    test bl, OTHER_ADAPTER
    je Done
    test byte [VgaState], ONLY_ADAPTER
    jne Done
    mov al, 7
    mov bx, DISPLAY_MONOCHROME*256+$03
    test byte [EgaState], MONOCHROME_PORTS
    je SetOtherMode
    mov al, 3
    mov bx, DISPLAY_COLOR_80*256+$05
    SetOtherMode:
    and byte [Equipment], <~DISPLAY_BITS
    or [Equipment], bh
    and byte [EgaSwitches], $F0
    or [EgaSwitches], bl
    or byte [EgaState], OTHER_ADAPTER
    mov ah, 0
    int $10
    Done:
    ret
.endproc

;; Tests the VGA's signals: the time from the start of one vertical retrace to the start of the next and the lines
;; between them, and then six of the attribute controller's outputs. The test mode has 400 lines with half the dots'
;; frequency, so a line takes twice its usual time.
;; Out: BP = 2 when the test failed
;; Errors: a long sound and three short ones
.proc TestSignals
    mov dx, [CrtcPort]
    add dl, 6
    mov bx, 1                           ; counts the lines
    mov al, TIMER0_ONCE
    out TimerControl, al
    mov al, 0                           ; the count's low byte; it starts with the high one
    out Timer0, al

    ; The start of the second retrace is where to start from.
    mov ah, 2
    NextRetrace:
    xor cx, cx
    WaitForPicture:
    in al, dx
    test al, 8
    je InPicture
    loop WaitForPicture
    jmp Failed
    InPicture:
    cli
    WaitForRetrace:
    in al, dx
    test al, 8
    jne RetraceStarted
    loop WaitForRetrace
    jmp Failed
    RetraceStarted:
    dec ah
    jne NextRetrace

    ; The timer starts: 65536, which it counts down.
    mov al, 0
    out Timer0, al
    xor cx, cx
    WaitForLine:
    in al, dx
    test al, 9
    loopne WaitForLine
    jcxz NoSignal
    NextLine:
    mov cx, $FFFF

    ; The line must end.
    WaitForLineEnd:
    in al, dx
    test al, 1
    loope WaitForLineEnd
    jcxz NoSignal
    WaitForLineStart:
    in al, dx
    test al, 8
    jne FrameDone
    test al, 1
    loopne WaitForLineStart
    jcxz NoSignal
    inc bx
    jne NextLine
    NoSignal:
    jmps Failed
    FrameDone:
    mov al, TIMER0_LATCH
    out TimerControl, al
    in al, Timer0
    mov ah, al
    jmps ReadHighByte
    ReadHighByte:
    in al, Timer0
    xchg ah, al
    sti

    ; From 390 to 410 lines?
    cmp bx, 410
    ja Failed
    cmp bx, 390
    jb Failed

    ; From 25.9 to 31.2 ms? The timer counts 1,193,182 times in a second.
    cmp ax, $6E8C
    jb Failed
    cmp ax, $871D
    ja Failed

    ; A line of dots in color 15, whose outputs can be seen in bits 4 and 5 of the status. Each time another pair of
    ; them goes there: 0 and 2, 4 and 5, 1 and 3.
    cld
    mov ax, PLANES_SEGMENT
    mov es, ax
    xor di, di
    mov cx, 40
    mov ax, $FFFF
    rep
    stosw
    mov bh, $0F
    mov bl, <AttributeController
    NextOutputs:
    in al, dx
    xchg bl, dl
    mov al, COLOR_PLANES+PICTURE_ON
    out dx, al
    mov al, bh
    out dx, al
    xchg dl, bl
    xor cx, cx
    WaitForOn:
    in al, dx
    test al, $30
    jne OutputsOn
    loop WaitForOn
    jmps Failed
    OutputsOn:
    xor cx, cx
    WaitForOff:
    in al, dx
    test al, $30
    je OutputsOff
    loop WaitForOff
    jmps Failed
    OutputsOff:
    add bh, $10
    cmp bh, $3F
    jne NextOutputs

    ; The timer's interrupt goes on as before.
    RestoreTimer:
    mov al, TIMER0_SQUARE
    out TimerControl, al
    sub al, al
    out Timer0, al
    jmps SecondByte
    SecondByte:
    out Timer0, al
    ret
    Failed:
    sti
    mov dx, 1*256+3
    call SoundError
    mov bp, 2
    jmps RestoreTimer
.endproc

;; Finds whether there is a CRT controller at an address: it writes the low byte of the cursor's address and reads it
;; back, twice.
;; In: DX = the controller's first port
;; Out: zero = 1 when there is one, DX = the port after it
;; Keeps: CX
.proc HasCrtController
    mov al, CRTC_CURSOR+1
    out dx, al
    mov bl, $FF
    inc dx
    in al, dx
    push ax
    mov al, $1A
    out dx, al
    jmps ReadFirst
    ReadFirst:
    in al, dx
    cmp al, $1A
    jne PutBack
    mov al, $25
    out dx, al
    jmps ReadSecond
    ReadSecond:
    in al, dx
    mov bl, al
    PutBack:
    pop ax
    out dx, al
    cmp bl, $25
    ret
.endproc

;; Tests the first 64K of each plane, all four of them at once: the test mode writes them all, and a dot
;; reads as 1 when it is 1 in all of them.
;; Out: BP = 2 when the test failed
;; Errors: a long sound and three short ones
.proc TestMemory
    mov ax, PLANES_SEGMENT
    mov es, ax
    mov bx, $8000
    mov si, 0
    call TestWords
    je Done
    mov dx, 1*256+3
    call SoundError
    mov bp, 2
    Done:
    ret
.endproc

;; Tests memory: writes $AAAA to all its words and looks for it, then $5555, and then fills it.
;; In: ES = its segment, BX = the words, SI = what to fill it with
;; Out: zero = 1 when it is good
;; Keeps: BX, DX, SI
.proc TestWords
    cld
    mov ax, $AAAA
    mov cx, bx
    xor di, di
    rep
    stosw
    mov cx, bx
    xor di, di
    rep
    scasw
    jne Fill
    mov ax, $5555
    mov cx, bx
    xor di, di
    rep
    stosw
    mov cx, bx
    xor di, di
    rep
    scasw
    Fill:
    pushf
    mov ax, si
    mov cx, bx
    xor di, di
    rep
    stosw
    popf
    ret
.endproc

;; Finds whether the color adapter at $3D4 is the one of the Professional Graphics Controller, which shows the CGA's
;; registers in memory from $C6000 too. It writes to $C63D4 and reads port $3D4.
;; Out: zero = 1 when it is
;; Keeps: BX, CX
.proc HasProfessionalGraphics
    mov ax, $C600
    mov es, ax
    mov si, $03D4
    es
    mov ah, [si]
    es
    mov byte [si], $28
    mov dx, ColorCrtc
    push ds                             ; only takes time
    pop ds
    in al, dx
    es
    mov [si], ah
    cmp al, $28
    ret
.endproc

;; Puts which two displays the machine has in <DisplayCombination>, as function $1A gives them.
;; In: DS = 0
.proc FindCombination
    mov bh, VGA_MONOCHROME_DISPLAY
    test byte [EgaState], MONOCHROME_PORTS
    jne HaveVga
    mov bh, VGA_COLOR_DISPLAY
    HaveVga:
    mov bl, NO_DISPLAY
    test byte [VgaState], ONLY_ADAPTER
    jne HaveBoth
    mov bl, MDA_DISPLAY
    test byte [EgaState], MONOCHROME_PORTS
    je HaveBoth
    mov bl, CGA_DISPLAY
    call HasProfessionalGraphics
    jne HaveBoth
    mov bl, PROFESSIONAL_DISPLAY
    HaveBoth:
    call FindCombinationNumber
    mov [DisplayCombination], al
    ret
.endproc

;; Tests the digital to analog converters' colors, and then finds out what monitor there is, by the load that it puts on
;; the three signals. Bits 1 and 2 of <VgaState> and bit 3 of <EgaState> get the answer: a color monitor, none; a
;; monochrome one, <GRAY_COLORS> and <MONOCHROME_MONITOR>; no monitor, all three.
;; Out: BP = 2 when the colors can't be written and read, 1 more when the load isn't what the monitor should give
;; Errors: a long sound and three short ones
.proc TestConverters
    ; All 768 values: first $1A, and then $25.
    mov ah, $1A
    call FillColors
    call CompareColors
    jne BadColors
    mov ah, $25
    call FillColors
    call CompareColors
    je FindMonitor
    BadColors:
    mov dx, 1*256+3
    call SoundError
    mov bp, 2

    ; A mask of 0 shows color 0 everywhere, and with the screen on its three values are at the monitor's plug.
    FindMonitor:
    mov dx, ColorMask
    mov al, 0
    out dx, al
    mov ah, 0
    call FillColors
    mov ah, SHOW_PICTURE
    call SetPicture

    ; Each signal at the same level, which a color monitor's load brings under the comparator's limit.
    mov si, ColorProbe-VGA_BASE
    mov cx, 1
    call TryProbes
    je ColorMonitor

    ; Green alone, which is all that a monochrome monitor loads.
    mov si, MonochromeProbe-VGA_BASE
    mov cx, 1
    call TryProbes
    je MonochromeMonitor
    or byte [EgaState], OTHER_ADAPTER
    or byte [VgaState], GRAY_COLORS|MONOCHROME_MONITOR
    mov si, NoMonitorProbes-VGA_BASE
    mov cx, 5
    call TryProbes
    jmps Checked
    ColorMonitor:
    and byte [VgaState], <~MONOCHROME_MONITOR
    mov si, ColorProbes-VGA_BASE
    mov cx, 5
    call TryProbes
    jmps Checked
    MonochromeMonitor:
    or byte [VgaState], GRAY_COLORS|MONOCHROME_MONITOR
    mov si, MonochromeProbes-VGA_BASE
    mov cx, 5
    call TryProbes
    Checked:
    je Done
    mov dx, 1*256+3
    call SoundError
    add bp, 1
    Done:
    ret
.endproc

;; Writes the same value to all 768 values of the converters' colors.
;; In: AH = the value
;; Keeps: AH, BX
.proc FillColors
    mov dx, ColorWriteIndex
    mov al, 0
    out dx, al
    mov cx, $0300
    mov dx, ColorData
    mov al, ah
    NextValue:
    out dx, al
    jmps Written
    Written:
    loop NextValue
    ret
.endproc

;; Reads the converters' colors and looks for one value.
;; In: AH = the value
;; Out: zero = 1 when all 768 values are it
;; Keeps: AH, BX
.proc CompareColors
    mov dx, ColorReadIndex
    out dx, al
    mov cx, $0300
    mov dx, ColorData
    NextValue:
    in al, dx
    cmp al, ah
    jne Done
    loop NextValue
    Done:
    ret
.endproc

;; Puts colors at the monitor's plug one after the other, and compares what the comparator says with what it should.
;; In: SI = the first of the probes, less <VGA_BASE>; CX = how many there are
;; Out: zero = 1 when all are as they should be
.proc TryProbes
    cs
    mov al, [si]
    cs
    mov ah, [si+1]
    cs
    mov bl, [si+2]
    push cx
    call ReadComparator
    pop cx
    add si, 4
    cs
    cmp al, [si-1]
    jne Done
    loop TryProbes
    Done:
    ret
.endproc

;; What <TryProbes> goes through: red, green and blue, and what bit 4 of <SwitchStatus> should be. These five are for a
;; color monitor: 1 only while all three signals are low.
ColorProbes:
    .byte $14, $14, $14, $10
    .byte $2D, $14, $14, 0
    .byte $14, $2D, $14, 0
    .byte $14, $14, $2D, 0
    .byte $2D, $2D, $2D, 0

;; The five for a monochrome monitor, which has a load on green only.
MonochromeProbes:
    .byte $04, $12, $04, $10
    .byte $1E, $12, $04, 0
    .byte $04, $2D, $04, 0
    .byte $04, $16, $15, 0
    .byte 0, 0, 0, $10

;; The one that tells a monochrome monitor.
MonochromeProbe:
    .byte $04, $12, $04, $10

;; The one that tells a color monitor.
ColorProbe:
    .byte $12, $12, $12, $10

;; The five for no monitor, where a lower level already is too high.
NoMonitorProbes:
    .byte $04, $04, $04, $10
    .byte $10, $04, $04, 0
    .byte $04, $10, $04, 0
    .byte $04, $04, $10, 0
    .byte $10, $10, $10, 0

;; Shows a color all over the screen and reads the comparator, which sees whether the three signals are under its limit.
;; In: AL = red, AH = green, BL = blue; the mask of the colors is 0
;; Out: AL = $10 when they are, or 0
;; Keeps: SI, DI, BP
.proc ReadComparator
    push ax
    mov dx, [CrtcPort]

    ; The color changes in the vertical retrace.
    add dl, 6
    mov bh, dl
    xor cx, cx
    cli
    WaitForPicture:
    in al, dx
    test al, 8
    loopne WaitForPicture
    xor cx, cx
    WaitForRetrace:
    in al, dx
    test al, 8
    loope WaitForRetrace
    mov al, 0
    mov dx, ColorWriteIndex
    out dx, al
    pop ax
    mov dx, ColorData
    out dx, al
    jmps SetGreen
    SetGreen:
    mov al, ah
    out dx, al
    jmps SetBlue
    SetBlue:
    mov al, bl
    out dx, al

    ; The comparator is read in the middle of a line.
    mov dl, bh
    xor cx, cx
    WaitForLine:
    in al, dx
    test al, 1
    loopne WaitForLine
    mov dl, <SwitchStatus
    jmps ReadIt
    ReadIt:
    in al, dx
    and al, $10
    push ax

    ; Color 0 is black again.
    mov al, 0
    mov dx, ColorWriteIndex
    out dx, al
    jmps BlackRed
    BlackRed:
    mov dx, ColorData
    out dx, al
    jmps BlackGreen
    BlackGreen:
    out dx, al
    jmps BlackBlue
    BlackBlue:
    out dx, al
    sti
    pop ax
    ret
.endproc

;; Tests the other adapter's memory, and then the signals in its status: with a CGA the vertical retrace and the
;; horizontal one, with an MDA only the horizontal one.
;; Out: BP = 2 when the test failed
;; Errors: a long sound and two short ones
.proc TestOtherAdapter
    mov di, $B800
    mov dx, ColorModePort
    mov bx, $2000
    test byte [EgaState], MONOCHROME_PORTS
    jne HaveAdapter
    mov di, $B000
    mov dx, MonochromeModePort
    mov bx, $0800
    HaveAdapter:
    mov es, di

    ; No picture while the memory is tested.
    mov al, [ModeRegister]
    and al, <~$08
    out dx, al
    mov si, BLANK
    call TestWords
    je Tested
    mov dx, 1*256+2
    call SoundError
    mov bp, 2

    ; Forty white blanks at the top of the screen.
    Tested:
    mov ax, WHITE_BLANK
    xor di, di
    mov cx, 40
    rep
    stosw

    ; The status is two ports after the mode, but <SoundError> leaves DX = 0: after a failed test of the memory these
    ; are not the adapter's signals.
    add dl, 2
    mov ah, 8
    cmp dl, <ColorStatus
    je NextSignal
    mov ah, 1

    ; The signal comes, and goes away again.
    NextSignal:
    xor cx, cx
    WaitForOn:
    in al, dx
    and al, ah
    jne IsOn
    loop WaitForOn
    jmps Failed
    IsOn:
    sub cx, cx
    WaitForOff:
    in al, dx
    and al, ah
    je IsOff
    loop WaitForOff
    Failed:
    mov dx, 1*256+2                     ; one long beep, two short ones
    call SoundError
    mov bp, 2

    ; Bit 3, then bit 0, then none.
    IsOff:
    mov cl, 3
    shr ah, cl
    jne NextSignal

    ; The white blanks go away, and the picture comes back.
    mov dx, ColorModePort
    mov cx, 40
    test byte [EgaState], MONOCHROME_PORTS
    jne HavePort
    mov dx, MonochromeModePort
    HavePort:
    mov ax, BLANK
    xor di, di
    rep
    stosw
    mov al, [ModeRegister]
    out dx, al
    ret
.endproc

;; Sets all of the attribute controller's registers for the tests, and shows the picture.
;; In: DX = the status port, <ColorStatus> or <MonochromeStatus>
.proc LoadTestPalette
    in al, dx
    mov cx, 20
    mov dl, <AttributeController
    mov ah, 0
    mov bx, ColorTestMode+35-VGA_BASE
    NextRegister:
    mov al, ah
    out dx, al
    inc ah
    cs
    mov al, [bx]
    out dx, al
    inc bx
    loop NextRegister
    mov al, $14                         ; <COLOR_PAGE>
    out dx, al
    xor al, al
    out dx, al
    mov al, PICTURE_ON
    out dx, al
    ret
.endproc

;; Reads the feature connector's two inputs, twice: with its outputs 1, and with 2.
;; In: DS = 0
;; Out: AL = the first two in bits 4 and 5, the second two in bits 6 and 7, the other bits 0
.proc ReadFeatures
    mov dx, [CrtcPort]
    add dl, 6
    mov bl, <SwitchStatus
    mov al, 1
    out dx, al
    jmps ReadFirst
    ReadFirst:
    xchg bl, dl
    in al, dx
    and al, $60
    shr al, 1
    mov ah, al
    xchg dl, bl
    mov al, 2
    out dx, al
    jmps ReadSecond
    ReadSecond:
    xchg bl, dl
    in al, dx
    and al, $60
    shl al, 1
    or al, ah
    ret
.endproc

;; Sounds the speaker for an error: long sounds, and then short ones. After an earlier error it says nothing.
;; In: DH = the long sounds, DL = the short ones, BP = 0 when there was no error
;; Out: DX = 0
;; Keeps: BP
.proc SoundError
    pushf
    cli
    or bp, bp
    je LongSounds
    xor dx, dx
    LongSounds:
    or dh, dh
    je ShortSounds
    NextLong:
    mov bl, 5                           ; five times as long as a short one
    mov cx, ERROR_TONE
    call Beep
    xor cx, cx
    LongPause:
    loop LongPause
    dec dh
    jne NextLong
    xor cx, cx
    Pause:
    loop Pause
    ShortSounds:
    or dl, dl
    je Done
    NextShort:
    mov bl, 1
    mov cx, ERROR_TONE
    call Beep
    xor cx, cx
    ShortPause:
    loop ShortPause
    dec dl
    jne NextShort
    Done:
    popf
    ret
.endproc
