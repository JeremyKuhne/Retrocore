; retrocore: style=strict

;; Interrupt $10 with the EGA, and what its services share.

;; Interrupt $10: the display's services, for the EGA and for the other display adapter, as <Equipment> says which is in
;; use. Each gets the caller's AX, BX, CX, DX and BP, ES too, and 0 in DS. They end at <ReturnFromDisplay>, or by
;; themselves when they have something to give back in a register other than AX, as each says. An AH above $13 goes to
;; the PC's own services.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, $10 to set the palette, $11 for the characters' shapes, $12 for the EGA's state or
;;     another printing of the screen, $13 to write a string
;; Keeps: SI, DI, DS
;; Also: COMBO_VIDEO (EGATR84)
.proc DisplayServices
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
    xor ah, ah
    shl ax, 1
    mov si, ax
    cmp ax, 2*20
    jb InRange
    pop ax
    int $42
    jmp ReturnFromDisplay
    InRange:
    call SetDataSegment
    pop ax
    cs
    jmp word [si+DisplayFunctions-EGA_BASE]
.endproc

;; Sets DS to 0, where the variables are.
;; Out: DS = 0
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES
;; Also: DDS (EGATR84)
.proc SetDataSegment
    push ax
    sub ax, ax
    mov ds, ax
    pop ax
    ret
.endproc

;; Finds the status port that goes with <CrtcPort>.
;; Out: DX = <ColorStatus> or <MonochromeStatus>
;; Keeps: AX, BX, CX, SI, DI, BP, DS, ES
;; Also: WHAT_BASE (EGATR84)
.proc LoadStatusPort
    push ds
    call SetDataSegment
    mov dx, [CrtcPort]
    and dl, $F0
    or dl, $0A
    pop ds
    ret
.endproc

;; Writes a register of the sequencer, a graphics controller or a CRT controller: its number to a port, and its value to
;; the next.
;; In: AH = the register, AL = the value, DX = the first port
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: OUT_DX (EGATR84)
.proc OutIndexed
    xchg al, ah
    out dx, al
    inc dx
    xchg al, ah
    out dx, al
    dec dx
    ret
.endproc

;; Writes a port, for <Beep>. The call and the return give the timer time.
;; In: AL = the value, DX = the port
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: BP_1 (EGATR84)
.proc OutForBeep
    out dx, al
    ret
.endproc

;; Sounds the speaker, at 1193182 / $533 = 896 Hz.
;; In: BL = how long, in units of 65536 loops
;; Out: BL = 0, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
;; Also: BEEP (EGATR84)
.proc Beep
    push dx
    mov dx, TimerControl
    mov al, TIMER2_SQUARE
    call OutForBeep
    mov ax, $0533
    dec dx                              ; <Timer2>
    call OutForBeep
    mov al, ah
    call OutForBeep

    ; The speaker goes on, and off again at the end.
    mov dx, BoardControl
    in al, dx
    mov ah, al
    or al, 3
    call OutForBeep
    sub cx, cx
    Sound:
    loop Sound
    dec bl
    jne Sound
    mov al, ah
    call OutForBeep
    pop dx
    ret
.endproc

;; Finds the modes' values, the first table that <SaveTable> has.
;; Out: ES:BX = the values, DS = 0
;; Keeps: AX, CX, DX, SI, DI, BP
;; Also: SET_BASE (EGATR84)
.proc LoadModeTables
    call SetDataSegment
    les bx, [SaveTable]
    es
    les bx, [bx]
    ret
.endproc

;; Finds the values of the mode in <DisplayMode>. Modes 15 and 16 have others with more than 64K, and modes 0 to 3 with
;; an Enhanced Color Display.
;; Out: ES:BX = the mode's <VALUES_SIZE> bytes, DS = 0
;; Keeps: CX, DX, SI, DI, BP
;; Also: MAKE_BASE (EGATR84)
.proc FindModeValues
    push cx
    push dx
    call LoadModeTables
    mov ah, [DisplayMode]
    test byte [EgaState], MEMORY_BITS
    je NoLargeMode
    cmp ah, $0F
    jne NotMode15
    add bx, LargeMemoryModes-ModeTables
    jmps Done
    nop
    NotMode15:
    cmp ah, $10
    jne NoLargeMode
    add bx, LargeMemoryModes+VALUES_SIZE-ModeTables
    jmps Done
    nop
    NoLargeMode:
    cmp ah, 3
    ja HaveTable
    mov al, [EgaSwitches]

    ; The switches for an Enhanced Color Display.
    and al, $0F
    cmp al, 3
    je Enhanced
    cmp al, 9
    je Enhanced
    jmps HaveTable
    nop
    Enhanced:
    add bx, EnhancedModes-ModeTables

    ; The mode is the number of values to pass over.
    HaveTable:
    mov cl, [DisplayMode]
    sub ch, ch
    jcxz Done
    NextMode:
    add bx, 64                          ; <VALUES_SIZE>; the name would take a longer instruction
    loop NextMode
    Done:
    pop dx
    pop cx
    ret
.endproc

;; Writes a mode's values to the EGA's registers. The picture stays off until <ShowPicture>.
;; In: DisplayMode = the mode
;; Out: DS = 0, CursorShape = the cursor's lines that the mode's values have
;; Also: SET_REGS (EGATR84)
.proc SetRegisters
    call FindModeValues

    ; The sequencer, held still while the clock changes. The loop goes one too far: register 5, which there isn't, gets
    ; the byte for <MiscellaneousOutput>.
    add bx, 5                           ; <VALUES_SEQUENCER>
    mov dh, EGA_PORTS
    mov dl, <Sequencer
    mov ax, SEQUENCER_RESET*256+1
    cli
    call OutIndexed
    es
    mov al, [bx]
    inc ah
    call OutIndexed
    NextSequencer:
    inc ah
    inc bx
    es
    mov al, [bx]
    call OutIndexed
    cmp ah, 5
    jb NextSequencer
    es
    mov al, [bx]
    inc bx
    mov dl, <MiscellaneousOutput
    out dx, al
    mov dl, <Sequencer
    mov ax, SEQUENCER_RESET*256+3
    call OutIndexed
    sti

    ; The CRT controller.
    mov dx, [CrtcPort]
    sub ah, ah
    NextCrtc:
    es
    mov al, [bx]
    call OutIndexed
    inc bx
    inc ah
    cmp ah, VALUES_ATTRIBUTES-VALUES_CRTC
    jb NextCrtc

    ; The cursor's first and last lines, as a program would give them.
    es
    mov ax, [bx+VALUES_CRTC+CRTC_CURSOR_START-VALUES_ATTRIBUTES]
    xchg ah, al
    mov [CursorShape], ax
    mov si, bx                          ; SI = the attribute controller's values

    ; The attribute controller, whose two kinds of byte go to one port.
    call LoadStatusPort
    in al, dx
    mov dl, <AttributeController
    sub ah, ah
    NextAttribute:
    es
    mov al, [bx]
    xchg ah, al
    out dx, al
    xchg ah, al
    out dx, al
    inc bx
    inc ah
    cmp ah, VALUES_GRAPHICS-VALUES_ATTRIBUTES
    jb NextAttribute
    mov al, 0                           ; no picture
    out dx, al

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

    ; The graphics controllers.
    NoCopy:
    pop es
    pop ds
    mov dl, <GraphicsPosition1
    mov al, 0
    out dx, al
    mov dl, <GraphicsPosition2
    mov al, 1
    out dx, al
    mov dl, <GraphicsController
    sub ah, ah
    NextGraphics:
    es
    mov al, [bx]
    call OutIndexed
    inc bx
    inc ah
    cmp ah, VALUES_SIZE-VALUES_GRAPHICS
    jb NextGraphics
    ret
.endproc

;; Clears the display's memory after a mode is set, unless the program asked to keep it: with spaces in the text modes,
;; or zeros. In the EGA's own graphics modes the four planes are cleared together.
;; In: DS = 0
;; Also: BLANK (EGATR84)
.proc ClearMemory
    mov al, [EgaState]
    test al, MEMORY_KEPT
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
    mov bx, $0720                       ; a space, white on black
    cmp al, 4
    jb HaveFill
    cmp al, 7
    je HaveFill
    sub bx, bx
    HaveFill:
    mov es, dx
    mov cx, [PageLength]
    jcxz Done                           ; a program's own values may give a page no length
    mov cx, $8000                       ; words: all 64K of the planes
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

;; Calls <ShowPicture>.
;; Also: PH_5 (EGATR84)
.proc ShowPictureAgain
    call ShowPicture
    ret
.endproc

;; Tells whether the switches say that the EGA has an Enhanced Color Display and is to use its 350 lines for text.
;; Out: carry = set when it does
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: BRST_DET (EGATR84)
.proc IsEnhanced
    push ax
    push ds
    call SetDataSegment
    mov al, [EgaSwitches]
    pop ds
    and al, $0F
    cmp al, 3
    je Yes
    cmp al, 9
    je Yes
    pop ax
    clc
    ret
    Yes:
    pop ax
    stc
    ret
.endproc
