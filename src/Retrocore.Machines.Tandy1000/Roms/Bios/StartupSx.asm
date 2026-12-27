; retrocore: style=strict

;; The 1000 SX's first 3K: what it shows at the start, the shapes of characters 128 to 255, and the tests at the start.
;; They run without any memory but the display's, so at first they keep everything in registers, and routines return by
;; SI or DI.

;; What the machine shows at the start, from the second character to the $.
Message:
    .byte "!BIOS ROM version 01.02.00", $0D, $0A, "Compatibility Software", CARRIAGE_RETURN, LINE_FEED
    .byte "Copyright (C) 1984,1985,1986", $0D, $0A, "Phoenix Software Associates Ltd."
    .byte $0D, $0A, "and Tandy Corporation.", $0D, $0A, "All rights reserved.", $0D
    .byte $0A, '$'

; The shapes of characters 128 to 255.
.include "HighFont.asm"

;; The tests at the start, from <Restart>. First the ports are set up, with the display in 40 columns, before its memory
;; is used.
;; In: SI = <RestartFlag>, DI = the locks of <ShiftState>
.proc TestMachine
    cli
    cld
    mov cx, 480
    Pause:
    loop Pause

    ; With memory of its own, 256K, the display is told so. The printer's port keeps a copy, because <MemoryControl>
    ; can't be read.
    in al, BoardStatus
    mov dx, PRINTER_PORT
    test al, OWN_DISPLAY_MEMORY
    je SharedMemory
    mov al, $18
    jmps PutMemory
    SharedMemory:
    mov al, 8
    PutMemory:
    out MemoryControl, al
    out dx, al

    ; The processor runs at 7.16 MHz.
    in al, BoardStatus
    or al, FAST_PROCESSOR
    out BoardStatus, al

    ; The drives don't change places, and no motor runs.
    mov al, 3
    mov dx, DisketteControl
    out dx, al
    xor al, al
    dec dx
    out dx, al

    ; The status is read, after which $3C0 takes the number of a register of an Enhanced Graphics Adapter's colors: 0
    ; turns its picture off.
    mov dx, VideoArray
    in al, dx
    mov dl, $BA
    in al, dx
    xor al, al
    mov dl, $C0
    out dx, al

    ; The display: no picture yet, plain colors.
    mov al, $20
    mov dx, ColorMode
    out dx, al
    mov dx, VideoArray
    mov al, ARRAY_MODE
    out dx, al
    mov dx, VideoArrayData
    mov al, 0
    out dx, al
    mov dx, MonochromeMode
    mov al, $21
    out dx, al

    ; The memory's first part.
    mov al, 0
    mov dx, HighPageRegister
    out dx, al
    mov dx, LightPenReset
    out dx, al

    ; What must last goes into the display's memory.
    mov ax, TEST_DATA
    mov ds, ax
    mov [TestRestartFlag], si
    mov [TestShiftState], di

    ; The video array: no border, all bits of a color count, and for now each color shows
    ; its number.
    mov al, 0
    mov dx, VideoArray
    out dx, al
    add dx, 4
    out dx, al
    mov dx, ColorPort
    out dx, al
    mov al, ARRAY_MODE
    mov dx, VideoArray
    out dx, al
    xor al, al
    mov dx, VideoArrayData
    out dx, al
    mov al, BORDER_COLOR
    mov dx, VideoArray
    out dx, al
    mov al, 0
    mov dx, VideoArrayData
    out dx, al
    mov al, PALETTE_MASK
    mov dx, VideoArray
    out dx, al
    mov al, $FF
    mov dx, VideoArrayData
    out dx, al
    mov bl, PALETTE
    mov dx, VideoArray
    NextColor:
    mov al, bl
    out dx, al
    add dx, 4
    out dx, al
    sub dx, 4
    inc bl
    cmp bl, 32
    jne NextColor
    xor al, al
    out dx, al

    ; A blank picture of 40 columns, by <ClearDisplay>, which returns by DI.
    mov ax, COLOR_MEMORY
    mov es, ax
    mov dx, COLOR_CRTC
    mov si, ModeTable-ROM_BASE
    mov di, FindCards-ROM_BASE
    jmp ClearDisplay
.endproc

;; Turns the sound off, and looks for adapters on the bus, with the board's display off.
;; Out: SS = the cards: bit 0, a color one, and bit 1, a monochrome one
.proc FindCards
    ; The sound chip's three voices and its noise are off.
    mov al, $FF
    out SoundChip, al
    mov al, $BF
    out SoundChip, al
    mov al, $DF
    out SoundChip, al
    mov al, $9F
    out SoundChip, al

    ; Bit 0 of <MemoryControl>: the board's display is off.
    in al, BoardStatus
    mov dx, PRINTER_PORT
    test al, OWN_DISPLAY_MEMORY
    je SharedMemory
    mov al, $19
    jmps PutMemory
    SharedMemory:
    mov al, 9
    PutMemory:
    out MemoryControl, al
    out dx, al

    ; Does the memory of either adapter keep a word? SS holds the answer.
    xor ax, ax
    mov ss, ax
    mov dx, $5A5A
    xor bx, bx
    mov ax, MONOCHROME_MEMORY
    mov es, ax
    es
    mov [bx], dx
    jmps TryMonochrome
    TryMonochrome:
    es
    mov cx, [bx]
    cmp cx, dx
    jne TryColor
    mov ax, 2
    mov ss, ax

    ; And the color one's?
    TryColor:
    mov ax, COLOR_MEMORY
    mov es, ax
    es
    mov [bx], dx
    jmps ReadColor
    ReadColor:
    es
    mov cx, [bx]
    cmp cx, dx
    jne SetUpMonochrome
    mov ax, ss
    or ax, 1
    mov ss, ax

    ; The monochrome adapter gets a blank picture,
    SetUpMonochrome:
    mov ax, ss
    test al, 2
    je SetUpColor
    mov ax, MONOCHROME_MEMORY
    mov es, ax
    mov dx, MONOCHROME_CRTC
    mov si, ModeTable+48-ROM_BASE
    mov di, MonochromeOn-ROM_BASE
    jmp ClearDisplay
    MonochromeOn:
    mov dx, MonochromeMode
    mov al, $29
    out dx, al

    ; and the color adapter, or else the board's display, which goes on again.
    SetUpColor:
    mov ax, ss
    test al, 1
    jne CardTable
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    mov al, 8
    je PutMemoryAgain
    mov al, $18
    PutMemoryAgain:
    out MemoryControl, al
    mov dx, PRINTER_PORT
    out dx, al
    mov al, $3F
    mov dx, PageRegister
    out dx, al
    mov si, ModeTable-ROM_BASE
    jmps ClearColor
    CardTable:
    mov si, CardModeTable-ROM_BASE
    ClearColor:
    mov ax, COLOR_MEMORY
    mov es, ax
    mov dx, COLOR_CRTC
    mov di, PictureOn-ROM_BASE
    jmp ClearDisplay
    PictureOn:
    mov al, $28
    mov dx, ColorMode
    out dx, al

    ; With a monochrome monitor as well the texts go to that adapter.
    mov ax, ss
    test al, 2
    je TestDisplayMemory
    in al, BoardStatus
    test al, MONOCHROME_MONITOR
    je TestDisplayMemory
    mov ax, MONOCHROME_MEMORY
    mov es, ax
    ; Falls into <TestDisplayMemory>.
.endproc

;; Tests the first 384 bytes of <TEST_DATA> with $0000, $5555, $AAAA and $FFFF.
;; In: ES = the segment of the display that shows texts
.proc TestDisplayMemory
    mov ax, TEST_DATA
    mov ds, ax

    ; These two must come back.
    mov si, [TestRestartFlag]
    mov bx, [TestShiftState]
    mov ax, 0
    NextPattern:
    mov di, 0
    Fill:
    mov [di], ax
    add di, 2
    cmp di, $0180
    jb Fill
    mov cx, 280
    Pause:
    loop Pause
    mov di, 0
    Compare:
    mov dx, [di]
    cmp ax, dx
    jne ShowDisplayError
    add di, 2
    cmp di, $0180
    jb Compare
    add ax, $5555
    jae NextPattern
    mov [TestRestartFlag], si
    mov [TestShiftState], bx
    jmp TestPrinterPort
.endproc

;; Shows where the display's memory fails, and stops. SS, SP and DS hold what the registers have no room for.
;; In: AX = what was written, DX = what was read, DI = the offset
.proc ShowDisplayError
    mov ss, ax
    mov sp, dx
    mov ax, di
    mov ds, ax
    mov si, DisplayErrorTexts-ROM_BASE
    mov di, $0370
    ShowPlace:
    cs
    lodsb
    or al, al
    je PutPlace
    stosb
    inc di
    jmps ShowPlace
    PutPlace:
    sub di, 10
    mov ax, ds
    mov si, PlaceShown-ROM_BASE
    jmp ShowWord
    PlaceShown:
    mov si, DataErrorText-ROM_BASE
    mov di, $03C0
    ShowData:
    cs
    lodsb
    or al, al
    je PutWritten
    stosb
    inc di
    jmps ShowData
    PutWritten:
    sub di, 34
    mov ax, ss
    mov si, WrittenShown-ROM_BASE
    jmp ShowWord
    WrittenShown:
    add di, 16
    mov ax, sp
    mov si, Stop-ROM_BASE
    jmp ShowWord
    Stop:
    jmps Stop
.endproc

;; What <ShowDisplayError> shows, with room for the numbers.
DisplayErrorTexts:
    .byte "Vid Addr:   Base:BBE80h Off:  xxxxh", $00
DataErrorText:
    .byte "Data Err: Written: xxxxh Read: xxxxh", $00

;; Sets a stack up in the display's memory, and tests the printer's port.
;; In: SS = the cards, ES = the segment of the display that shows texts
.proc TestPrinterPort
    mov ax, TEST_DATA
    mov ds, ax
    mov ax, ss
    mov [TestCards], al
    mov [TestDisplay], es
    mov ax, TEST_STACK
    mov ss, ax
    mov sp, $00FE

    ; The copy of <MemoryControl>. In <TestMemoryBlocks> it is what that gets when the display's memory is all there
    ; is; the blocks before it are added later.
    mov dx, PRINTER_PORT
    in al, dx
    test al, OWN_DISPLAY_MEMORY
    jne OwnMemory
    and al, $F1
    mov [TestMemoryBlocks], al
    jmps Test
    OwnMemory:
    sub al, 2
    and al, $F3
    mov [TestMemoryBlocks], al
    Test:
    mov dx, PRINTER_PORT
    mov al, $55
    out dx, al
    jmps ReadBack
    ReadBack:
    in al, dx
    cmp al, $55
    je TestDma
    mov si, PrinterPortError-ROM_BASE
    mov di, $03C0
    call ShowText
    Stop:
    jmps Stop
.endproc

PrinterPortError:
    .byte "Err I/O of port 378h", $00

;; Resets the DMA controller, tests channel 0's address, and starts the refresh.
.proc TestDma
    ; All pages 0.
    xor al, al
    out DmaPage2, al
    out DmaPage3, al
    out DmaPage1, al
    out DmaReset, al
    mov cx, 2
    Pause:
    loop Pause
    mov al, 4
    out DmaCommand, al
    mov dx, 0
    mov ah, 0
    mov cx, 1
    NextBit:
    mov al, cl
    out dx, al
    mov al, ah
    out dx, al
    nop
    in al, dx
    cmp al, cl
    jne TestTimer
    in al, dx
    cmp al, 0
    jne TestTimer
    rcl cl, 1
    jae NextBit

    ; All addresses and counts are 0.
    mov dx, 0
    xor al, al
    ClearNext:
    out dx, al
    out dx, al
    inc dx
    cmp dx, 8
    jne ClearNext

    ; The modes of the channels: 0, which refreshes the memory, starts by itself again and again.
    mov dx, DmaMode
    mov al, $58
    out dx, al
    mov al, $49
    out dx, al
    mov al, $4A
    out dx, al
    mov al, $4B
    out dx, al

    ; Channel 0 alone.
    mov al, $0E
    out DmaAllMasks, al
    mov al, $FF
    out DmaCount0, al
    mov al, 0
    out DmaCommand, al
    ; Falls into <TestTimer>.
.endproc

;; Tests counter 2 with each bit. After an error it goes round forever, so that the signals can be measured.
.proc TestTimer
    mov ch, 0
    Again:
    mov al, $30
    out BoardControl, al
    mov cl, 1

    ; One byte of $FF, and the bit.
    NextBit:
    mov al, $B0
    out TimerControl, al
    mov al, $FF
    out Timer2, al
    mov al, cl
    out Timer2, al

    ; A latch command holds the count.
    mov al, $80
    out TimerControl, al
    mov al, $B0
    out TimerControl, al
    in al, Timer2
    jmps ReadHigh
    ReadHigh:
    in al, Timer2
    cmp ch, 1
    je NextOne
    cmp al, cl
    jne Bad
    NextOne:
    rcl cl, 1
    jae NextBit
    cmp ch, 1
    je Again
    jmps FindMemorySize
    Bad:
    mov si, TimerError-ROM_BASE
    mov di, $03C0
    call ShowText
    mov ch, 1
    jmps Again
.endproc

TimerError:
    .byte "Err I/O of 8253", $00

;; Starts the refresh and the clock, and finds out how much memory there is, 64K at a time.
.proc FindMemorySize
    ; Counter 1 counts to 18.
    mov al, $74
    out TimerControl, al
    mov al, $12
    out Timer1, al
    mov al, 0
    out Timer1, al
    mov cx, 50
    Pause:
    loop Pause

    ; Counter 0 counts to 65,536.
    mov al, $30
    out TimerControl, al
    mov al, 0
    out Timer0, al
    jmps StartClock
    StartClock:
    out Timer0, al
    mov al, $B0
    out TimerControl, al
    mov al, 0
    out Timer2, al
    jmps StartTimer2
    StartTimer2:
    out Timer2, al

    ; The first word of each block, turned over twice.
    mov ax, 0
    mov es, ax
    xor si, si
    NextBlock:
    es
    mov ax, [si]
    not ax
    es
    mov [si], ax
    mov cx, 280
    Pause1:
    loop Pause1
    es
    cmp ax, [si]
    jne BadBlock
    not ax
    es
    mov [si], ax
    mov cx, 280
    Pause2:
    loop Pause2
    es
    cmp ax, [si]
    jne BadBlock

    ; Up to $80000, or $60000 when the display has 256K of its own.
    GoodBlock:
    mov bx, es
    add bx, $1000
    mov es, bx
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    jne OwnMemory
    cmp bx, $8000
    je Found
    jmps NextBlock
    OwnMemory:
    cmp bx, $6000
    je Found
    jmps NextBlock

    ; How many bits were wrong. Any number ends the search, even none, as the test is for one below 0.
    BadBlock:
    es
    xor ax, [si]
    mov bl, 0
    mov cx, 17
    CountBits:
    dec cx
    jcxz CheckCount
    rcl ax, 1
    jae CountBits
    inc bl
    jmps CountBits
    CheckCount:
    cmp bl, 0
    jb GoodBlock

    ; DX: the segment after the last block. CL: how many blocks. BH: <MemoryControl> with the display's place.
    Found:
    mov dx, es
    mov bl, dh
    mov al, dh
    mov cl, 4
    shr al, cl
    mov cl, al
    add al, [TestMemoryBlocks]
    mov bh, al
    mov [TestMemoryEnd], dx
    mov [TestMemoryBlocks], cl
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je ShowMemorySize

    ; The display's memory moves, so what it shows is copied.
    xor si, si
    xor di, di
    mov ax, $7C00
    mov es, ax
    mov ax, $9C00
    mov ds, ax
    mov cx, $4000
    rep
    movsb
    mov ax, TEST_DATA
    mov ds, ax

    ; When the display's 256K begin at 0 or at $40000, both bits 17 of <HighPageRegister> choose their last part.
    or bl, bl
    je HighBits
    cmp bl, $40
    jne ShowMemorySize
    HighBits:
    mov al, $28
    jmps ShowMemorySize::PutHighBits
.endproc

;; Moves the display to the memory's end, and shows how much memory there is.
;; In: BH = the value for <MemoryControl>
.proc ShowMemorySize
    mov al, 0
    PutHighBits:
    mov dx, HighPageRegister
    out dx, al
    mov al, bh
    out MemoryControl, al
    mov es, [TestDisplay]
    mov si, MemorySizeText-ROM_BASE
    mov di, 4
    call ShowText

    ; SI: the text of three digits.
    mov al, [TestMemoryBlocks]
    mov cx, 3
    mul cl
    xor ah, ah
    mov si, ax
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    jne OwnMemory
    mov bx, MemorySizes-ROM_BASE
    jmps ShowNumber
    OwnMemory:
    mov bx, OwnMemorySizes-ROM_BASE
    ShowNumber:
    mov di, $0020
    NextDigit:
    cs
    mov al, [bx+si]
    stosb
    inc di
    inc si
    loop NextDigit
    jmps TestKeyboardPort
.endproc

MemorySizeText:
    .byte "Memory Size =    k", $00

;; The sizes with 128K for the display and what else is there, for no block of 64K before it and more. They go on with
;; those of <OwnMemorySizes>.
MemorySizes:
    .byte "128192"

;; The same with 256K for the display.
OwnMemorySizes:
    .byte "256320384448512576640"

;; Tests the port that clears the keyboard with each bit, until it works.
.proc TestKeyboardPort
    mov cl, 1
    NextBit:
    mov al, cl
    out BoardControl, al
    nop
    in al, BoardControl
    cmp al, cl
    jne Bad
    rcl cl, 1
    jae NextBit
    jmps TestInterruptController
    Bad:
    mov si, KeyboardPortError-ROM_BASE
    mov di, $03C0
    call ShowText
    jmps TestKeyboardPort
.endproc

KeyboardPortError:
    .byte "Err I/O from kbd port 61h", $00

;; Sets the interrupt controller up, and tests its mask with each bit.
.proc TestInterruptController
    ; The keyboard is cleared.
    mov al, $88
    out BoardControl, al
    mov al, 8
    out BoardControl, al

    ; One controller, edges, and interrupts from 8 on.
    mov al, $13
    out InterruptControl, al
    mov al, 8
    mov dx, InterruptMask
    out dx, al
    mov al, 1
    out dx, al

    ; All eight are held off.
    mov al, $FF
    out dx, al
    mov cl, al
    mov al, $40
    out InterruptControl, al
    in al, dx
    cmp al, cl
    jne Bad
    mov cl, 1
    NextBit:
    mov al, cl
    out dx, al
    in al, dx
    cmp al, cl
    jne Bad
    rcl cl, 1
    jae NextBit

    ; All but the keyboard's.
    mov al, $FD
    out dx, al
    mov cl, al
    in al, dx
    cmp al, cl
    jne Bad

    ; Eight ends, for eight interrupts that may be in service.
    mov cx, 8
    EndAll:
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    loop EndAll
    jmps TestMemory
    Bad:
    mov si, InterruptControllerError-ROM_BASE
    mov di, $03C0
    call ShowText
    Stop:
    jmps Stop
.endproc

InterruptControllerError:
    .byte "Err I/O of 8259", $00

;; Never gets here.
.proc StopHere
    jmps StopHere
.endproc

;; Fills the memory with a pattern that is different at each address, and compares it. <WARM_START> leaves that out.
.proc TestMemory
    ; The keyboard may have sent something 17 times.
    mov cx, 17
    ClearKeyboard:
    xchg bx, cx
    mov al, $80
    out BoardControl, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov al, 8
    out BoardControl, al
    mov cx, 169
    Pause:
    loop Pause
    xchg bx, cx
    loop ClearKeyboard

    ; No error yet.
    mov ax, 1
    mov [TestWritten], ax
    xor ax, ax
    mov [TestErrors], ax
    cmp word [TestRestartFlag], WARM_START
    jne Fill
    jmp ClearMemory

    ; A word is its offset, its segment and $5A5A, by exclusive or.
    Fill:
    mov cx, $5A5A
    mov bp, 0
    FillBlock:
    mov bx, $FFFE
    FillFrom:
    mov es, bp
    mov si, $FFFE
    FillNext:
    mov ax, bx
    xor ax, cx
    xor ax, bp
    es
    mov [bx], ax
    dec bx
    dec bx
    cmp bx, si
    jne FillNext
    add bp, $1000

    ; With a color adapter on the bus the board's display takes no memory.
    test byte [TestCards], 1
    je WithoutCard
    mov bx, $2000
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je LastBlock
    shl bx, 1
    LastBlock:
    add bx, [TestMemoryEnd]
    cmp bx, bp
    jne FillBlock
    jmps Compare
    nop

    ; The last block without the display's 16K.
    WithoutCard:
    mov bx, $1000
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je LastWithoutCard
    mov bx, $3000
    LastWithoutCard:
    add bx, [TestMemoryEnd]
    cmp bx, bp
    je FillPart
    jb Compare
    jmps FillBlock
    FillPart:
    mov bx, $BFFE
    jmps FillFrom
    Compare:
    mov bp, 0
    CompareBlock:
    mov bx, $FFFE

    ; SI: what must be there. DI: what is.
    CompareNext:
    mov es, bp
    mov ax, bx
    xor ax, cx
    xor ax, bp
    mov si, ax
    es
    mov di, [bx]
    cmp si, di
    je Same
    call ShowMemoryError
    Same:
    dec bx
    dec bx
    cmp bx, -2
    jne CompareNext
    add bp, $1000
    test byte [TestCards], 1
    je ComparedWithoutCard
    mov bx, $2000
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je LastCompared
    shl bx, 1
    LastCompared:
    add bx, [TestMemoryEnd]
    cmp bx, bp
    jne CompareBlock
    jmps ClearMemory
    nop
    ComparedWithoutCard:
    mov bx, $1000
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je LastWithoutCard2
    mov bx, $3000
    LastWithoutCard2:
    add bx, [TestMemoryEnd]
    cmp bx, bp
    je ComparePart
    jb ClearMemory
    jmps CompareBlock
    ComparePart:
    mov bx, $BFFE
    jmps CompareNext
.endproc

;; Fills the memory with 0.
.proc ClearMemory
    mov bp, [TestMemoryEnd]
    mov bx, $1000
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je HaveEnd
    mov bx, $3000
    HaveEnd:
    add bp, bx
    xor ax, ax
    mov es, ax
    NextBlock:
    mov cx, $8000
    ClearPart:
    xor ax, ax
    mov di, ax
    rep
    stosw
    mov ax, es
    add ax, $1000
    cmp ax, bp
    mov es, ax
    je LastBlock
    jae EndTests
    jmps NextBlock

    ; All but the display's 16K and a word, or with a color adapter on the bus all but the last 386 bytes.
    LastBlock:
    mov cx, $5FFF
    test byte [TestCards], 1
    je FarClear
    mov cx, $7F3F
    FarClear:
    jmps ClearPart
.endproc

;; Goes on with <StartMachine>, or stops after an error in the memory.
.proc EndTests
    mov ax, [TestWritten]
    cmp ax, 1
    jne Stop
    jmp StartMachine
    Stop:
    jmps Stop
.endproc

MemoryErrorText:
    .byte "Memory Err Info:", $00

MemoryErrorTitles:
    .byte "Written  Read    Base   Offset", $00

;; Shows an error of the memory in a line of its own, and after 15 of them in the last one.
;; In: SI = what was written, DI = what was read, BP = the segment, BX = the offset
;; Keeps: BX, CX, BP
.proc ShowMemoryError
    mov es, [TestDisplay]
    mov [TestWritten], si
    mov si, di
    push si
    mov di, $014A
    mov si, MemoryErrorText-ROM_BASE
    call ShowText
    mov di, $019A
    mov si, MemoryErrorTitles-ROM_BASE
    call ShowText
    pop si
    mov ax, [TestErrors]
    cmp al, 15
    je HaveLine
    inc ax
    mov [TestErrors], ax
    HaveLine:
    mov ax, [TestErrors]
    mov ah, 80
    mul ah
    mov di, $01EC
    add di, ax
    push cx
    push bx
    push si
    mov ax, [TestWritten]
    mov si, WrittenShown-ROM_BASE
    jmps ShowWord
    WrittenShown:
    add di, 8
    pop ax
    mov si, ReadShown-ROM_BASE
    jmps ShowWord
    ReadShown:
    add di, 8
    mov ax, bp
    mov si, SegmentShown-ROM_BASE
    jmps ShowWord
    SegmentShown:
    add di, 8
    pop ax
    push ax
    mov si, OffsetShown-ROM_BASE
    jmps ShowWord
    OffsetShown:
    pop bx
    pop cx
    mov si, [TestWritten]
    ret
.endproc

;; Shows a number in hexadecimal, and returns by SI, as it can run without a stack.
;; In: AX = the number, ES:DI = the place on the display, SI = where to go on
;; Out: DI = the place after it, CX = 0
;; Keeps: SI
.proc ShowWord
    mov dx, ax
    mov cx, 4
    NextDigit:
    mov bx, cx
    mov cl, 4
    rol dx, cl
    mov cx, bx
    mov al, dl
    and al, $0F

    ; This makes 0 to 9 and A to F of a number.
    add al, $90
    daa
    adc al, 64
    daa
    stosb
    inc di
    loop NextDigit
    jmp si
.endproc

;; Shows a text that ends with a 0.
;; In: SI = the text's offset in the BIOS's segment, ES:DI = the place on the display
;; Out: DI = the place after it
;; Keeps: AH, BX, CX, DX
.proc ShowText
    cs
    lodsb
    or al, al
    je Return
    stosb
    inc di
    jmps ShowText
    Return:
    ret
.endproc

;; Fills the display with blanks and sets its 6845 up. It returns by DI, as it runs without a stack.
;; In: ES = the display's segment, DX = the 6845's port, SI = the 16 values for its registers, DI = where to go on
;; Out: DI = the same, CX = 0
.proc ClearDisplay
    mov bx, di
    xor di, di
    mov cx, $07D0
    mov ax, $0720
    rep
    stosw
    mov di, bx
    mov cx, 16
    xor bx, bx
    NextRegister:
    mov al, bl
    out dx, al
    inc dx
    cs
    lodsb
    out dx, al
    dec dx
    inc bx
    loop NextRegister
    jmp di
.endproc
