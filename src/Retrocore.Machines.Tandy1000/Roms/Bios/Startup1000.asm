; retrocore: style=strict

;; The first 1000's first 3K: what it shows at the start, the shapes of characters 128 to 255, and the tests at the
;; start. Until the display's memory is tested, they keep all but <TestShiftState> and <TestRestartFlag> in registers.

;; What the machine shows at the start, from the second character to the $.
Message:
    .byte "!BIOS ROM version 01.01.00", $0D, $0A, "Copyright 1984,1985 Tandy Corp."
    .byte $0D, $0A, "and Phoenix Compatibility Corp.", $0D, $0A
    .byte "All rights reserved.", $0D, $0A, '$'

; The shapes of characters 128 to 255.
.include "HighFont.asm"

;; The tests at the start, from <Restart>. First the ports are set up, with the display in 40 columns.
.proc TestMachine
    cli

    ; The memory with the display's is at $A0000 for now, out of the way of an expansion's. No drive is chosen, and no
    ; motor runs.
    mov al, $0A
    out MemoryControl, al
    mov al, 3
    mov dx, DisketteControl
    out dx, al

    ; The display: no picture yet, and no color.
    mov al, $24
    mov dx, ColorMode
    out dx, al
    mov al, 0
    mov dx, HighPageRegister
    out dx, al
    mov dx, LightPenReset
    out dx, al
    mov al, 0
    mov dx, VideoArray
    out dx, al
    add dx, 4
    out dx, al
    mov dx, ColorPort
    out dx, al
    mov al, ARRAY_MODE

    ; The video array: no border, all bits of a color count.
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

    ; For now each color shows its number.
    mov dx, VideoArray
    xor al, al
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

    ; The memory's last 16K.
    mov al, $3F
    mov dx, PageRegister
    out dx, al

    ; The sound chip's three voices and its noise are off.
    mov al, $FF
    out SoundChip, al
    mov al, $BF
    out SoundChip, al
    mov al, $DF
    out SoundChip, al
    mov al, $9F
    out SoundChip, al

    ; The 6845 for 40 columns.
    mov cx, 16
    mov dx, COLOR_CRTC
    mov bx, FirstModeTable-ROM_BASE
    NextRegister:
    cs
    mov al, [bx]
    out dx, al
    inc dx
    inc bx
    cs
    mov al, [bx]
    out dx, al
    dec dx
    inc bx
    dec cx
    jne NextRegister
    jmps TestDisplayMemory
    nop
.endproc

;; The numbers and the values of the 6845's registers for 40 columns of characters with eight lines.
FirstModeTable:
    .byte $00, $38
    .byte $01, $28
    .byte $02, $2D
    .byte $03, $0A
    .byte $04, $1F
    .byte $05, $06
    .byte $06, $19
    .byte $07, $1C
    .byte $08, $02
    .byte $09, $07
    .byte $0A, $06
    .byte $0B, $07
    .byte $0C, $00
    .byte $0D, $00
    .byte $0E, $00
    .byte $0F, $00

;; Clears the picture, and tests the first 384 bytes of <TEST_DATA>, with $0000, $5555, $AAAA and $FFFF and their
;; complements.
.proc TestDisplayMemory
    mov dx, ColorMode
    mov al, $2C
    out dx, al
    mov ax, COLOR_MEMORY
    mov es, ax
    cld
    mov di, 0
    mov cx, $03E8
    mov ax, $0720
    rep
    stosw
    mov ax, TEST_DATA
    mov ds, ax

    ; These two must come back.
    mov bp, [TestShiftState]
    mov si, [TestRestartFlag]
    mov ax, 0
    NextPattern:
    mov di, 0
    Fill:
    mov [di], ax
    add di, 2
    not ax
    mov [di], ax
    add di, 2
    not ax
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
    not ax
    mov dx, [di]
    cmp ax, dx
    jne ShowDisplayError
    add di, 2
    not ax
    cmp di, $0180
    jb Compare
    add ax, $5555
    jae NextPattern
    mov [TestRestartFlag], si
    mov [TestShiftState], bp
    jmp TestDma
.endproc

;; Shows where the display's memory fails, and stops. It has no stack, so SS and SP hold numbers, and each one is turned
;; into digits right here.
;; In: AX = what was written, DX = what was read, DI = the offset
.proc ShowDisplayError
    mov ss, ax
    mov sp, dx
    mov ax, di
    mov ds, ax
    mov si, DisplayErrorTexts-ROM_BASE
    mov di, $0370
    mov ax, COLOR_MEMORY
    mov es, ax
    mov ah, 7
    ShowPlace:
    cs
    mov al, [si]
    or al, al
    je PutPlace
    es
    mov [di], ax
    add di, 2
    inc si
    jmps ShowPlace

    ; The offset, back over the four x.
    PutPlace:
    sub di, 10
    mov ax, ds
    mov dx, ax
    mov al, ah
    mov cl, al
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'
    cmp al, '9'+1

    ; 10 to 15 are A to F.
    js Digit2
    add al, 7
    Digit2:
    mov ch, al
    mov al, cl
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put12
    add al, 7
    Put12:
    mov ah, ch
    mov bp, ax
    mov al, ah
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, bp
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, dx
    mov cl, al
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Digit4
    add al, 7
    Digit4:
    mov ch, al
    mov al, cl
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put34
    add al, 7
    Put34:
    mov ah, ch
    mov bp, ax
    mov al, ah
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, bp
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov si, DataFaultText-ROM_BASE
    mov di, $03C0
    mov ah, 7
    ShowData:
    cs
    mov al, [si]
    or al, al
    je PutWritten
    es
    mov [di], ax
    add di, 2
    inc si
    jmps ShowData

    ; What was written, back over the first four x of the line, and what was read, over the others.
    PutWritten:
    sub di, 34
    mov ax, ss
    mov dx, ax
    mov al, ah
    mov cl, al
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Digit6
    add al, 7
    Digit6:
    mov ch, al
    mov al, cl
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put56
    add al, 7
    Put56:
    mov ah, ch
    mov bp, ax
    mov al, ah
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, bp
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, dx
    mov cl, al
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Digit8
    add al, 7
    Digit8:
    mov ch, al
    mov al, cl
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put78
    add al, 7
    Put78:
    mov ah, ch
    mov bp, ax
    mov al, ah
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, bp
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    add di, 16
    mov ax, sp
    mov dx, ax
    mov al, ah
    mov cl, al
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Digit10
    add al, 7
    Digit10:
    mov ch, al
    mov al, cl
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put910
    add al, 7
    Put910:
    mov ah, ch
    mov bp, ax
    mov al, ah
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, bp
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, dx
    mov cl, al
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Digit12
    add al, 7
    Digit12:
    mov ch, al
    mov al, cl
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put1112
    add al, 7
    Put1112:
    mov ah, ch
    mov bp, ax
    mov al, ah
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    mov ax, bp
    mov ah, 7
    es
    mov [di], ax
    add di, 2
    Stop:
    jmps Stop
.endproc

;; What <ShowDisplayError> shows, with room for the numbers.
DisplayErrorTexts:
    .byte "Vid Addr:   Base:    BBE8h  Off: xxxxh", $00
DataFaultText:
    .byte "Data Fault: Written: xxxxh Read: xxxxh", $00

;; Sets a stack up in the display's memory, resets the DMA controller, tests channel 0's address, and starts the
;; refresh.
.proc TestDma
    mov ax, TEST_STACK
    mov ss, ax
    mov sp, $00F0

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
    mov al, KEYBOARD_AND_CONTROL
    out BoardModes, al
    nop
    mov al, $C0
    out BoardControl, al
    mov cl, 1
    NextBit:
    mov al, $90
    out TimerControl, al
    mov al, cl
    out Timer2, al

    ; A latch command holds the count.
    mov al, $80
    out TimerControl, al
    mov al, $90
    out TimerControl, al
    nop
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
    nop
    Bad:
    mov si, TimerError-ROM_BASE
    mov di, $03C0
    mov ah, 7
    ShowNext:
    cs
    mov al, [si]
    or al, al
    je Shown
    es
    mov [di], ax
    add di, 2
    inc si
    jmps ShowNext
    Shown:
    mov ch, 1
    jmps Again
.endproc

TimerError:
    .byte "Faulty write & read of 8253 Chan 2 Reg", $00

;; Starts the refresh and the clock, and finds out how much memory there is, 64K at a time.
.proc FindMemorySize
    ; Counter 1 counts to 18.
    mov al, $74
    out TimerControl, al
    mov al, $12
    out Timer1, al
    mov al, 0
    out Timer1, al

    ; Counter 0 counts to 65,536, and counter 2 waits.
    mov al, $30
    out TimerControl, al
    mov al, 0
    out Timer0, al
    out Timer0, al
    mov al, $B0
    out TimerControl, al
    mov al, 0
    out Timer2, al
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
    GoodBlock:
    mov ax, es
    add ax, $1000
    cmp ax, $8000
    je AllThere
    mov es, ax
    jmps NextBlock
    AllThere:
    mov es, ax
    jmps Found
    nop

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

    ; The memory with the display's goes after the last block, 128K.
    Found:
    mov dx, es
    mov al, dh
    mov cl, 4
    shr al, cl
    out MemoryControl, al
    mov [TestMemoryBlocks], al
    mov [TestMemoryEnd], dx
    mov ax, COLOR_MEMORY
    mov es, ax
    mov si, MemorySizeText-ROM_BASE
    mov di, 4
    mov ah, 7
    ShowNext:
    cs
    mov al, [si]
    or al, al
    je ShowNumber
    es
    mov [di], ax
    add di, 2
    inc si
    jmps ShowNext

    ; SI: the text of four characters.
    ShowNumber:
    mov al, [TestMemoryBlocks]
    mov cx, 4
    mul cl
    xor ah, ah
    mov si, ax
    mov ah, 7
    mov bx, MemorySizes-ROM_BASE
    mov di, $0022
    NextDigit:
    cs
    mov al, [bx+si]
    es
    mov [di], ax
    add di, 2
    inc si
    loop NextDigit
    jmps TestKeyboardPort
    nop
.endproc

MemorySizeText:
    .byte "MEMORY SIZE =  None  ", $00

;; The sizes with the 128K of the display's memory, for no block of 64K before it and more.
MemorySizes:
    .byte "128K192K256K320K384K448K512K576K640K704K768K832K896K960K"

;; Tests the port that clears the keyboard with each bit, until it works.
.proc TestKeyboardPort
    mov al, KEYBOARD_AND_CONTROL
    out BoardModes, al
    mov dx, BoardControl
    mov cl, 1
    NextBit:
    mov al, cl
    out dx, al
    nop
    in al, dx
    cmp al, cl
    jne Bad
    rcl cl, 1
    jae NextBit
    jmps TestInterruptController
    nop
    Bad:
    mov si, KeyboardPortError-ROM_BASE
    mov di, $03C0
    mov ah, 7
    ShowNext:
    cs
    mov al, [si]
    or al, al
    je Shown
    es
    mov [di], ax
    add di, 2
    inc si
    jmps ShowNext
    Shown:
    jmps TestKeyboardPort
.endproc

KeyboardPortError:
    .byte "Faulty write & read of 8255 PPI Chan B", $00

;; Sets the interrupt controller up, and tests its mask with each bit.
.proc TestInterruptController
    mov dx, BoardModes
    mov al, KEYBOARD_AND_CONTROL
    out dx, al

    ; The keyboard is cleared.
    mov dx, BoardControl
    mov al, $88
    out dx, al
    mov al, 8
    out dx, al
    mov dx, BoardStatus
    mov al, 0
    out dx, al

    ; One controller, edges, and interrupts from 8 on.
    mov al, $13
    out InterruptControl, al
    mov al, 8
    mov dx, InterruptMask
    out dx, al
    mov al, 1
    out dx, al
    mov al, $FF

    ; All eight are held off.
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
    nop
    Bad:
    mov si, InterruptControllerError-ROM_BASE
    mov di, $03C0
    mov ah, 7
    ShowNext:
    cs
    mov al, [si]
    or al, al
    je StopAfterError
    es
    mov [di], ax
    add di, 2
    inc si
    jmps ShowNext
.endproc

InterruptControllerError:
    .byte "Faulty write & read of 8259 Mask Reg", $00

;; Where <TestInterruptController> ends after an error.
.proc StopAfterError
    jmps StopAfterError
.endproc

;; Fills the memory with a pattern that is different at each address, compares it, and clears it.
.proc TestMemory
    xor cx, cx
    Pause:
    loop Pause

    ; The keyboard may have sent something 17 times.
    mov cx, 17
    ClearKeyboard:
    xchg bx, cx
    mov al, $88
    out BoardControl, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    mov al, 8
    out BoardControl, al
    mov cx, 169
    Pause2:
    loop Pause2
    xchg bx, cx
    loop ClearKeyboard

    ; No error yet.
    mov ax, 1
    mov [TestWritten], ax
    xor ax, ax
    mov [TestErrors], ax

    ; A word is its offset, its segment and $5A5A, by exclusive or.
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
    mov ax, bp
    add ax, $1000
    mov bp, ax
    mov ax, [TestMemoryEnd]
    add ax, $1000
    cmp ax, bp
    je FillPart
    jb Compare
    jmps FillBlock

    ; The last block without the display's 16K.
    FillPart:
    mov bx, $BFFE
    jmps FillFrom
    Compare:
    mov bp, 0
    CompareBlock:
    mov bx, $FFFE
    CompareFrom:
    mov es, bp

    ; SI: what must be there. DI: what is.
    CompareNext:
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
    mov ax, [TestMemoryEnd]
    add ax, $1000
    cmp ax, bp
    je ComparePart
    jb Clear
    jmps CompareBlock
    ComparePart:
    mov bx, $BFFE
    jmps CompareFrom
    Clear:
    cld
    mov bp, 0
    ClearBlock:
    mov cx, $8000
    ClearNext:
    mov es, bp
    mov di, 0
    xor ax, ax
    rep
    stosw
    add bp, $1000
    mov ax, [TestMemoryEnd]
    add ax, $1000
    cmp ax, bp
    je ClearPart
    jb EndTests
    jmps ClearBlock

    ; All but the display's 16K and a bit.
    ClearPart:
    mov cx, $5FFE
    jmps ClearNext

    ; On with <StartMachine>, or no further after an error.
    EndTests:
    mov ax, TEST_DATA
    mov ds, ax
    mov ax, [TestWritten]
    cmp ax, 1
    jne Stop
    jmp StartMachineFar
    Stop:
    jmps Stop
.endproc

MemoryErrorText:
    .byte "Memory Error Information:               Written  Read    Base   Offset", $00

;; Shows an error of the memory in a line of its own, and after 15 of them in the last one.
;; In: SI = what was written, DI = what was read, BP = the segment, BX = the offset
;; Out: ES = the segment
;; Keeps: BX, CX, BP
.proc ShowMemoryError
    mov [TestWritten], si
    mov si, di
    push si
    mov di, $014A
    mov si, MemoryErrorText-ROM_BASE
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
    mov ax, [TestWritten]
    call ShowWord
    add di, 8
    mov ax, si
    call ShowWord
    add di, 8
    mov ax, bp
    call ShowWord
    add di, 8
    mov ax, bx
    call ShowWord
    mov si, [TestWritten]
    ret
.endproc

;; Shows a number in hexadecimal.
;; In: AX = the number, DI = the place on the display, BP = what ES gets back
;; Out: DI = the place after it, ES = BP
;; Keeps: BX, CX, SI, BP
.proc ShowWord
    mov dx, ax
    mov ax, COLOR_MEMORY
    mov es, ax
    mov al, dh
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'

    ; 10 to 15 are A to F.
    cmp al, '9'+1
    js Put1
    add al, 7
    Put1:
    mov ah, 7
    es
    mov [di], ax
    inc di
    inc di
    mov al, dh
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put2
    add al, 7
    Put2:
    es
    mov [di], ax
    inc di
    inc di
    mov al, dl
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put3
    add al, 7
    Put3:
    es
    mov [di], ax
    inc di
    inc di
    mov al, dl
    and al, $0F
    add al, '0'
    cmp al, '9'+1
    js Put4
    add al, 7
    Put4:
    es
    mov [di], ax
    inc di
    inc di
    mov ax, bp
    mov es, ax
    ret
.endproc

;; Shows a text that ends with a 0.
;; In: SI = the text's offset in the BIOS's segment, DI = the place on the display, BP = what ES gets back
;; Out: DI = the place after it, ES = BP
;; Keeps: BX, CX, DX, BP
.proc ShowText
    mov ax, COLOR_MEMORY
    mov es, ax
    mov ah, 7
    NextCharacter:
    cs
    mov al, [si]
    or al, al
    je Return
    es
    mov [di], ax
    inc di
    inc di
    inc si
    jmps NextCharacter
    Return:
    mov ax, bp
    mov es, ax
    ret
.endproc

;; A step on the way to <StartMachine>.
.proc StartMachineFar
    jmp StartMachine
.endproc
