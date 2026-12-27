; retrocore: style=strict

;; Interrupt $10 and what its services share, with the tables of addresses that a program can change, and a printing of
;; the screen.

;; What <SaveTable> points to until a program changes it. Each entry is an address, the offset first, or 0 when there is
;; no such table:
;;
;; - The modes' values, as <ModeTables>.
;; - 17 bytes in RAM where the BIOS writes the palette whenever it changes, with the border's color at the end.
;; - A font for text: its height, the block, the characters, the first one, the address, the rows, and then the modes
;;   that it is for, with $FF at the end.
;; - A font for graphics: the rows, its height, the address, and then the modes that it is for, with $FF at the end.
;; - <SecondSaveTable>, which only the VGA has.
;; - Two that aren't used.
DefaultSaveTable:
    .word ModeTables-VGA_BASE, VGA_SEGMENT
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word SecondSaveTable-VGA_BASE, VGA_SEGMENT
    .word 0, 0
    .word 0, 0

;; The VGA's own table of addresses. It starts with its length in bytes. Each entry is an address or 0:
;;
;; - The combinations of displays, <DisplayCombinations>.
;; - A second font for text, for the characters whose attribute has bit 3 set: its height, the block, a byte that isn't
;;   used, the address, and then the modes that it is for, with $FF at the end.
;; - A palette and colors: the underline's line, a byte that isn't used, a word that isn't used, how many registers, the
;;   first one, the address of their values, how many colors, the first one, the address of theirs, and then the modes
;;   that they are for, with $FF at the end.
;; - Three that aren't used.
SecondSaveTable:
    .word 26
    .word DisplayCombinations-VGA_BASE, VGA_SEGMENT
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word 0, 0

;; Interrupt 5, once a program has asked for it with <SetOptions>: prints the screen's characters on the first printer.
;; Unlike the PC's own, it prints all the rows when there are more than 25.
;; Out: PrintScreenState = 0 when it is done, $FF when the printer failed; when another one is still printing, nothing
;;     happens
;; Keeps: AX, BX, CX, DX, DS
.proc PrintScreen
    sti
    push ds
    push ax
    push bx
    push cx
    push dx
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    cmp byte [PrintScreenState], 1
    je Done
    mov byte [PrintScreenState], 1

    ; CL = the columns, CH = the rows.
    mov ah, $0F
    int $10
    mov cl, ah
    mov ch, [LastRow]
    inc ch
    call EndPrinterLine

    ; The cursor is kept.
    push cx
    mov ah, 3
    int $10
    pop cx
    push dx
    xor dx, dx
    NextCharacter:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    or al, al
    jne HaveCharacter
    mov al, $20                         ; a space for a character 0
    HaveCharacter:
    push dx
    xor dx, dx
    xor ah, ah
    int $17
    pop dx
    test ah, $29                        ; no paper, a fault, or no answer in time
    jne Failed
    inc dl
    cmp cl, dl
    jne NextCharacter
    xor dl, dl
    mov ah, dl
    push dx
    call EndPrinterLine
    pop dx
    inc dh
    cmp ch, dh
    jne NextCharacter

    ; The cursor as it was.
    pop dx
    mov ah, 2
    int $10
    mov byte [PrintScreenState], 0
    jmps Done
    Failed:
    pop dx
    mov ah, 2
    int $10
    mov byte [PrintScreenState], $FF
    Done:
    pop dx
    pop cx
    pop bx
    pop ax
    pop ds
    iret
.endproc

;; Ends a line on the first printer.
;; Out: AH = the printer's status, DX = 0
.proc EndPrinterLine
    xor dx, dx
    xor ah, ah
    mov al, $0D
    int $17
    xor ah, ah
    mov al, $0A
    int $17
    ret
.endproc

;; Sounds the speaker.
;; In: BL = how long, in units of 65536 loops, CX = what the timer divides 1,193,182 Hz by
;; Out: AL = AH = what <BoardControl> was, BL = 0, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
.proc Beep
    mov al, TIMER2_SQUARE
    out TimerControl, al
    mov al, cl
    out Timer2, al
    mov al, ch
    out Timer2, al
    in al, BoardControl
    mov ah, al
    or al, 3
    out BoardControl, al
    NextUnit:
    xor cx, cx
    Wait:
    loop Wait
    dec bl
    jne NextUnit
    mov al, ah
    out BoardControl, al
    ret
.endproc

;; What <HandleServices> jumps to, by AH.
DisplayFunctions:
    .word SetMode-VGA_BASE
    .word SetCursorShape-VGA_BASE
    .word MoveCursor-VGA_BASE
    .word ReadCursor-VGA_BASE
    .word ReadPen-VGA_BASE
    .word ShowPage-VGA_BASE
    .word ScrollUp-VGA_BASE
    .word ScrollDown-VGA_BASE
    .word ReadCharacter-VGA_BASE
    .word WriteWithAttribute-VGA_BASE
    .word WriteCharacter-VGA_BASE
    .word SetColors-VGA_BASE
    .word WriteDot-VGA_BASE
    .word ReadDot-VGA_BASE
    .word WriteTerminal-VGA_BASE
    .word ReadMode-VGA_BASE
    .word SetPalette-VGA_BASE
    .word SetCharacters-VGA_BASE
    .word SetOptions-VGA_BASE
    .word WriteString-VGA_BASE

; $14 to $19 do nothing.
.repeat 6
    .word ReturnFromDisplay-VGA_BASE
.endrepeat

    .word ReadCombination-VGA_BASE
    .word ReadState-VGA_BASE
    .word SaveState-VGA_BASE

;; Interrupt $10. The services are at <VGA_INTERRUPT>, <VgaDisplayVector>, so that the VGA can be reached when another
;; program has taken interrupt $10.
.proc DisplayServices
    int VGA_INTERRUPT
    iret
.endproc

;; The display's services, for the VGA and for the other display adapter, as <Equipment> says which is in use. Each gets
;; the caller's AX, BX, CX, DX and BP, ES too, and 0 in DS. They end at <ReturnFromDisplay>, or by themselves when they
;; have something to give back in a register other than AX, as each says. An AH above $1C goes to the PC's own services.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, $10 for the palette and the colors, $11 for the characters' shapes, $12 for the
;;     VGA's options, $13 to write a string, $1A for the combination of displays, $1B to read the state, $1C to save it
;;     or put it back
;; Keeps: SI, DI, DS
.proc HandleServices
    sti
    cld
    push bp
    push es
    push ds
    push dx
    push cx
    push bx
    push si
    push di
    push ax

    ; SI = twice the function.
    mov al, ah
    cbw
    shl ax, 1
    mov si, ax
    pop ax
    cmp si, 58                          ; 29*2
    jae NotOurs
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    cs
    jmp word [si+DisplayFunctions-VGA_BASE]
    NotOurs:
    pop di
    pop si
    pop bx
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    int $42
    iret
.endproc

;; Nothing uses these two bytes, a jump to the next address.
UnusedJump:
    .byte $EB, 0

;; Ends a service: gives the caller's registers back, except AX.
.proc ReturnFromDisplay
    pop di
    pop si
    pop bx
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    iret
.endproc

;; The segment that the vectors and the variables are in, for DS.
ZeroSegment:
    .word 0

;; <PLANES_SEGMENT>, for DS or ES.
PlanesSegmentWord:
    .word PLANES_SEGMENT

;; The segment of the CGA's memory, for DS or ES.
ColorSegmentWord:
    .word $B800

;; Finds the status port that goes with <CrtcPort>.
;; Out: DX = <ColorStatus> or <MonochromeStatus>
;; Keeps: AX, BX, CX, SI, DI, BP, DS, ES
.proc LoadStatusPort
    push ds
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    mov dx, [CrtcPort]                  ; the CRT controller's first port, plus 6
    add dl, 6
    pop ds
    ret
.endproc

;; Finds the modes' values, the first table that <SaveTable> has.
;; Out: ES:BX = the values, DS = 0
;; Keeps: AX, CX, DX, SI, DI, BP
.proc LoadModeTables
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    les bx, [SaveTable]
    es
    les bx, [bx]
    ret
.endproc

;; Finds how many lines a mode with text has: what <VgaState> chose for modes 0 to 3 and 7, and in the others what the
;; mode itself has.
;; In: AH = the mode
;; Out: AL = 0 for 200 lines, 1 for 350, 2 for 400, 3 for 480
;; Keeps: AH, BX, CX, DX, DI, BP, DS, ES
.proc FindTextLines
    push si

    ; AH's bits, twice: SI = the mode * 2. A mode above $13 is taken as a text mode.
    mov si, ax
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shl si, 1
    cmp si, 20*2
    jae FindChosenLines
    cs
    jmp word [si+TextLines-VGA_BASE]
.endproc

;; Where <FindTextLines> goes, by the mode.
TextLines:
    .word FindChosenLines-VGA_BASE, FindChosenLines-VGA_BASE, FindChosenLines-VGA_BASE
    .word FindChosenLines-VGA_BASE
    .word FindChosenLines::Lines200-VGA_BASE, FindChosenLines::Lines200-VGA_BASE, FindChosenLines::Lines200-VGA_BASE
    .word FindChosenLines-VGA_BASE
    .word FindChosenLines::Lines400-VGA_BASE
    .word FindChosenLines::Lines200-VGA_BASE, FindChosenLines::Lines200-VGA_BASE, FindChosenLines::Lines200-VGA_BASE
    .word FindChosenLines::Lines200-VGA_BASE, FindChosenLines::Lines200-VGA_BASE, FindChosenLines::Lines200-VGA_BASE
    .word FindChosenLines::Lines350-VGA_BASE, FindChosenLines::Lines350-VGA_BASE
    .word FindChosenLines::Lines480-VGA_BASE, FindChosenLines::Lines480-VGA_BASE
    .word FindChosenLines::Lines200-VGA_BASE

;; The rest of <FindTextLines>, after its table.
;; In: AH = the mode, the caller's SI on the stack
;; Out: AL = 0 to 3, SI = the caller's
.proc FindChosenLines
    test byte [VgaState], LINES_400
    jne Lines400

    ; An EGA's switches for 350 lines of text.
    mov al, [EgaSwitches]
    and al, SWITCH_BITS
    cmp al, 3
    je Lines350
    cmp al, 9
    je Lines350

    ; A monochrome mode has 350 lines at least.
    cmp ah, 7
    je Lines350
    jmps Lines200
    nop
    Lines480:
    mov al, 3
    jmps Done
    Lines400:
    mov al, 2
    jmps Done
    Lines350:
    mov al, 1
    jmps Done
    Lines200:
    mov al, 0
    Done:
    pop si
    ret
.endproc

;; Clears the display's memory after a mode is set, unless the program asked to keep it: with spaces in the text modes,
;; or zeros. In the modes at <PLANES_SEGMENT> each byte is cleared in all four planes together, but in mode 19
;; in one of them.
;; In: DS = 0
.proc ClearMemory
    test byte [EgaState], MEMORY_KEPT
    jne Done

    ; DX = the segment.
    mov dx, $B800
    mov al, [DisplayMode]
    cmp al, 6
    jbe HaveSegment
    mov dx, $B000
    cmp al, 7
    je HaveSegment
    mov dx, PLANES_SEGMENT
    HaveSegment:
    mov es, dx
    mov bx, $0720                       ; a space, white on black
    cmp al, 4
    jb HaveBlank
    cmp al, 7
    je HaveBlank
    sub bx, bx
    HaveBlank:
    mov cx, [PageLength]
    jcxz Done                           ; a program's own values may give a page no length
    mov cx, $8000                       ; words: all 64K of addresses
    cmp dh, $A0
    je HaveLength
    mov ch, $40                         ; or 32K
    HaveLength:
    mov ax, bx
    sub di, di
    rep
    stosw
    Done:
    ret
.endproc

;; Copies a mode's palette and the border's color to the program's own copy, the second table that <SaveTable> has, if
;; there is one.
;; In: ES:BX = the mode's values
;; Out: SI = 53 more than BX, or 35 more when there is no copy
;; Keeps: BX, DX, BP, DS, ES
.proc CopyPalette
    mov si, bx
    add si, 35                          ; <VALUES_ATTRIBUTES>

    ; A program's copy of the palette, if it wants one: 16 colors and the border's.
    push ds
    push es
    les di, [SaveTable]
    es
    les di, [di+4]
    mov ax, es
    or ax, di
    je NoCopy
    pop ds
    push ds
    mov cx, $0010
    rep
    movsb
    inc si                              ; past <ATTRIBUTE_MODE>
    movsb
    NoCopy:
    pop es
    pop ds
    ret
.endproc
