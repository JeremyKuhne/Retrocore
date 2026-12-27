; retrocore: style=strict

;; Setting the machine up for BASIC: the screen, the interrupt vectors, the function keys' texts and the banner. The
;; module also has the Control-Break routine and the reading of keys.

;; The segment in the vector of interrupt $1B, for Control-Break. It is in segment 0, after <BreakVector>.
BreakVectorSegment = $006E

;; The offset in the vector of interrupt $1C, which the BIOS calls at every clock tick. It is in segment 0.
TimerVector = $0070

;; The segment in the vector of interrupt $1C, in segment 0.
TimerVectorSegment = $0072

;; The vector of interrupt $86, in segment 0. BASIC fills the vectors from here to interrupt $FF, for the hooks.
HookVectors = $0218

.if VERSION = 1
;; The byte that makes the sum of the ROM's third 8K, $FA000 to $FBFFF, zero.
ThirdChecksumByte:
    .byte $30

;; Unused bytes.
UnusedBeforeStart:
    .res 25, 0
.else
;; The byte that makes the sum of the ROM's third 8K, $FA000 to $FBFFF, zero.
ThirdChecksumByte:
.if VERSION = 2
    .byte $F6
.else
    .byte $46
.endif

;; Shows the function keys in line 25 again, if they are on. `KEY` uses it after it changes a key's text.
;;
;; C1.00 redraws the line in any case, so there `KEY` clears line 25 when the keys are off.
;;
;; Keeps: BX
.proc RedrawKeysIfShown
    cmp byte [KeyLineShown], 0
    je Done
    jmp DrawKeyLine
    Done:
    ret
.endproc

;; Sets the last print zone for the screen's width, and draws line 25 again.
;;
;; C1.00 does not set the print zone when `SCREEN` or `CLS` calls <FinishClear>.
;;
;; Keeps: BX
.proc RedrawKeysForWidth
    mov al, [ScreenWidth]
    mov dl, al
    call SetLastPrintZone
    jmp DrawKeyLine
.endproc

;; Unused bytes.
UnusedBeforeStart:
    .res 3, 0
.endif


.if VERSION = 3
;; Sets the screen, the interrupt vectors, the function keys and the printer up, and prints the banner.
;;
;; <Initialize> comes here with DS, ES and SS at BASIC's data and with interrupts off. It ends in <LayOutMemory>.
.proc SetUpMachine

    ; Ask the BIOS for the screen mode: 40 columns in modes 0 and 1, and 80 in the others.
    mov ah, $0F
    int $10
    mov [ScreenMode], al
    mov bl, 40
    cmp al, 2
    jb HaveWidth
    shl bx, 1                           ; BL = 80
    cmp al, 7
    jne HaveWidth

    ; The monochrome display has taller characters: its cursor is lines 11 and 12.
    mov ax, $0B0C
    mov [CursorLines], ax
    HaveWidth:
    mov [ScreenWidth], bl
    call CopyFunctionKeys               ; CX = 0 after it

    ; Leave BASIC's data segment where DEF SEG and the interrupt routines find it.
    mov ax, ds
    mov [DefinedSegment], ax
    push ds
    mov ds, cx                          ; DS = 0, the segment of the vectors
    mov [BasicSegment], ax

    ; Point interrupts $86 to $FF at an IRET, so that the hooks do nothing.
    mov di, HookVectors
    mov cl, 122
    mov ax, cs
    cld
    NextVector:
    mov word [di], IgnoreInterrupt-ROM_BASE
    inc di
    inc di
    mov [di], ax
    inc di
    inc di
    loop NextVector

    ; Take Control-Break and the clock tick from the BIOS.
    mov [BreakVectorSegment], ax
    mov [TimerVectorSegment], ax
    mov ax, OnBreak-ROM_BASE
    mov [BreakVector], ax
    mov ax, TimerTick-ROM_BASE
    mov [TimerVector], ax
    pop ds
    call ResetStack
    sti

    ; Initialize the printer, clear the screen and print the banner.
    mov ah, 1
    int $17
    call ClsStatement
    mov bx, Banner-ROM_BASE
    call PrintText
    jmp LayOutMemory
.endproc

;; What <CheckCartridge> prints on a PCjr that has no BASIC cartridge.
CartridgeRequired:
    .byte "Cartridge Required", 0

;; Unused bytes.
UnusedBeforeCartridge:
    .byte $63, $32

;; Checks for the BASIC cartridge, then copies the function keys' texts.
;;
;; It seems meant for <SetUpMachine>, but that calls <CopyFunctionKeys>, so nothing in the ROM uses it.
.proc CheckCartridgeAndCopyKeys
    call CheckCartridge
    ; Falls into <CopyFunctionKeys>.
.endproc

;; Copies the texts of the ten function keys from <FunctionKeyTexts> to <FunctionKeys>, each into its 16 bytes.
;;
;; In: DS, ES = BASIC's data
;; Out: CX = 0
;; Keeps: BX, DX
.proc CopyFunctionKeys
    mov si, FunctionKeyTexts-ROM_BASE
    mov di, FunctionKeys
    mov cx, 10
    NextKey:
    push di
    NextByte:
    cs
    lodsb
    stosb
    or al, al                           ; a zero byte ends each text
    jne NextByte
    pop di
    add di, 16                          ; never zero, so LOOPNE counts all ten keys
    loopne NextKey
    ret
.endproc
.else
;; Sets the screen, the interrupt vectors, the function keys and the printer up, and prints the banner.
;;
;; <Initialize> comes here with DS, ES and SS at BASIC's data. It ends in <LayOutMemory>.
.proc SetUpMachine

    ; Ask the BIOS for the screen mode: 40 columns in modes 0 and 1, and 80 in the others.
    mov ah, $0F
    int $10
    mov [ScreenMode], al
    mov ah, 40
    cmp al, 2
    jb HaveWidth
    mov ah, 80
    cmp al, 7
    jne HaveWidth

    ; The monochrome display has taller characters: its cursor is lines 11 and 12.
    mov cx, $0B0C
    mov [CursorLines], cx
    HaveWidth:
    mov [ScreenWidth], ah
    cli

    ; Leave BASIC's data segment where DEF SEG and the interrupt routines find it.
    mov bx, ds
    mov [DefinedSegment], bx
    push ds
    mov dx, 0                           ; the segment of the vectors
    mov ds, dx
    mov [BasicSegment], bx

    ; Take Control-Break and the clock tick from the BIOS.
    mov bx, OnBreak-ROM_BASE
    mov [BreakVector], bx
    mov bx, TimerTick-ROM_BASE
    mov [TimerVector], bx
    mov [BreakVectorSegment], cs
    mov [TimerVectorSegment], cs
    pop ds
    call CopyFunctionKeys

    ; Point interrupts $86 to $FF at an IRET, so that the hooks do nothing.
    mov bx, HookVectors
    mov cx, 0
    mov es, cx
    mov cx, 122
    NextVector:
    es
    mov [bx+$0002], cs
    es
    mov word [bx], IgnoreInterrupt-ROM_BASE
    add bx, 4                           ; never zero, so LOOPNE counts all the vectors
    loopne NextVector
    mov bx, ds
    mov es, bx
    call ResetStack
    sti

    ; Initialize the printer, clear the screen and print the banner.
    mov ah, 1
    int $17
    call ClsStatement
    mov bx, Banner-ROM_BASE
    call PrintText
    jmp LayOutMemory
.endproc

;; Copies the texts of the ten function keys from <FunctionKeyTexts> to <FunctionKeys>, each into its 16 bytes.
;;
;; In: DS = BASIC's data
;; Out: CX = 0
;; Keeps: DX
.proc CopyFunctionKeys
    mov si, FunctionKeyTexts-ROM_BASE
    mov bx, FunctionKeys
    mov cx, 10
    NextKey:
    push bx
    NextByte:
    cld
    cs
    lodsb
    mov [bx], al
    inc bx
    or al, al                           ; a zero byte ends each text
    jne NextByte
    pop bx
    add bx, 16                          ; never zero, so LOOPNE counts all ten keys
    loopne NextKey
    ret
.endproc
.endif

;; Returns from an interrupt. <SetUpMachine> points interrupts $86 to $FF here, so that each hook does nothing until
;; Disk or Advanced BASIC takes it.
.proc IgnoreInterrupt
    iret
.endproc

;; Jumps to the far address at $0700 in BASIC's data, with a far return after the jump. Nothing in this ROM uses it.
.proc JumpThroughData
    ds
    jmpf [$0700]
    retf
.endproc

;; The banner. A $FF before a Return looks blank on the screen, and marks the line as BASIC's own: the screen editor
;; clears a line that has one before it takes input there.
Banner:
    .byte "The IBM Personal Computer Basic", $FF, $0D
.if VERSION = 1
    .byte "Version C1.00 Copyright IBM Corp 1981", $FF, $0D, 0
.elseif VERSION = 2
    .byte "Version C1.10 Copyright IBM Corp 1981", $FF, $0D, 0
.else
    .byte "Version C1.20 Copyright IBM Corp 1981", $FF, $0D, 0
.endif

.if VERSION = 3
;; A mark, whose digits look like a date. <CheckCartridge> compares it with nine bytes of the cartridge.
CartridgeMark:
    .byte "mec032183"
.else
;; The date of the ROM. Nothing uses it.
RomDate:
    .byte "25-Apr-81"
.endif

;; The texts of the function keys F1 to F10 when BASIC starts, each with a zero byte after it.
FunctionKeyTexts:
    .byte "LIST ", 0
    .byte "RUN", $0D, 0
    .byte "LOAD", $22, 0
    .byte "SAVE", $22, 0
    .byte "CONT", $0D, 0
    .byte ",", $22, "LPT1:", $22, $0D, 0
    .byte "TRON", $0D, 0
    .byte "TROFF", $0D, 0
    .byte "KEY ", 0
    .byte "SCREEN 0,0,0", $0D, 0

;; Notes that Control-Break was pressed, for interrupt $1B.
;;
;; It stops the sound and the rest of a key's text. <ReadKey> gives a Control-C for it later.
;;
;; Keeps: AX, DX
.proc OnBreak
    pushf
    push ax
    push ds
    push dx
    mov dx, 0
    mov ds, dx
    mov ds, [BasicSegment]
    call EndSound                       ; it keeps DX
    mov [KeyTextState], dl              ; 0: no text to give out
    dec dl
    mov [BreakPressed], dl              ; $FF
    pop dx
    pop ds
    pop ax
    popf
    iret
.endproc

;; Tests whether <ReadKey> has a character ready.
;;
;; Out: zero = set when there is none, AL = 0 then, and any other value when there is one
;; Keeps: BX, CX, DX, SI
.proc TestForKey
    push si
    mov al, [BreakPressed]
    or al, al
    jne Done
    mov al, [KeyTextState]
    or al, al
    jne Done
    mov ah, 1                           ; the BIOS sets the zero flag when no key waits
    int $16
    mov al, 0
    je Done
    dec al
    Done:
    pop si
    ret
.endproc

;; Waits for a key and returns its character.
;;
;; A function key gives its text from <FunctionKeys>, a character at each call. In direct mode Alt with a letter gives
;; the first reserved word for that letter in <ReservedWordIndex>: the letter, the rest of the word and a space.
;;
;; Out: AL = the character, 3 with the zero flag set after Control-Break; or AL = 0 and AH = the scan code, for a key
;;     without a character
;; Keeps: BX, DX, SI, DI
.proc ReadKey
    mov al, [BreakPressed]
    or al, al
    je NoBreak
    xor al, al
    mov [BreakPressed], al
    mov al, 3                           ; Control-C
    ret
    NoBreak:
    push si
    push di
    mov al, [KeyTextState]
    or al, al
    jne ContinueText
    mov ah, 0                           ; the BIOS waits: AL = the character, AH = the scan code
    int $16
    or al, al
    je NoCharacter
    Done:
    pop di
    pop si
    ret

    ; A key without a character: F1 to F10 have the scan codes $3B to $44.
    NoCharacter:
    push bx
    cmp ah, $3B
    jb TryAltLetter
    cmp ah, $45
    jb FunctionKey

    ; In direct mode, look for the scan code among those of Alt and a letter.
    TryAltLetter:
    mov bx, [CurrentLine]
    inc bx
    or bx, bx                           ; zero for line $FFFF, direct mode
    jne Return
    mov bx, AltLetterCodes-ROM_BASE
    mov cl, 26
    NextLetter:                         ; AL = the letter, 0 for A
    cs
    cmp ah, [bx]
    je AltLetter
    inc bx
    inc al
    dec cl
    jne NextLetter
    xor al, al                          ; AL = 0: another key
    Return:
    pop bx
    jmps Done

    ; Return the letter now, and leave the rest of its first reserved word for the next calls.
    AltLetter:
    xor ah, ah
    shl al, 1
    mov bx, ax
    cs
    mov bx, [bx+ReservedWordIndex-ROM_BASE]
    mov [KeyTextPointer], bx
    dec byte [KeyTextState]             ; $FF: characters remain
    shr al, 1
    add al, $41                         ; the letter itself
    mov [KeyTextSegment], cs
    jmps Return

    ; Start the function key's text, unless it is empty.
    FunctionKey:
    push ax
    xchg al, ah
    sub al, $3B
    mov bl, 16
    mul bl
    mov bx, FunctionKeys
    add bx, ax
    test byte [bx], $FF
    pop ax                              ; AL = 0, AH = the scan code
    je Return
    mov [KeyTextPointer], bx
    mov [KeyTextSegment], ds
    dec byte [KeyTextState]             ; $FF: characters remain
    jmps NextCharacter

    ; Go on with a text: 1 means that only the space after a reserved word is left.
    ContinueText:
    push bx
    dec al
    jne NextCharacter
    mov [KeyTextState], al              ; 0: that was all
    mov al, ' '
    jmps Return
    NextCharacter:
    push ds
    lds bx, [KeyTextPointer]
    mov al, [bx]
    pop ds
    inc word [KeyTextPointer]
    or al, al
    je EndOfText
    jns Return
.if VERSION >= 2

    ; The text ends at a zero byte, or with a character that has bit 7 set. After a reserved word, which is in the ROM,
    ; comes a space, and bit 7 goes. A function key's character keeps bit 7, which C1.00 cleared.
    EndOfText:
    xor ah, ah
    mov bx, cs
    mov bl, [KeyTextSegmentHigh]
    cmp bl, bh
    jb StoreState
    inc ah
    and al, $7F
    StoreState:
    mov [KeyTextState], ah
    or al, al
    jne Return
    pop bx
    jmp ReadNextKey                     ; a zero byte: read another key
.else

    ; The text ends at a zero byte, or with a character that has bit 7 set. After a reserved word, which is in the ROM,
    ; comes a space.
    EndOfText:
    mov ah, 1
    mov bx, cs
    mov bl, [KeyTextSegmentHigh]
    cmp bl, bh
    jae StoreState
    dec ah
    StoreState:
    mov [KeyTextState], ah
    and al, $7F
    jne Return
    pop bx                              ; a zero byte: read another key
    pop di
    pop si
    jmp ReadKey
.endif
.endproc
