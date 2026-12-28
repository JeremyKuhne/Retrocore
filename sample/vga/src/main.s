; retrocore: style=strict
;; Rings: circles whose colors move, on a VGA
;;
;; It draws circles in the mode with 256 colors, a byte for each dot, and moves them by changing the colors alone, in
;; the time that the VGA draws nothing. A key ends them, and then it writes in 50 rows of text.

.include <rc.inc>
.include <machine.inc>
.include <machines/ibmpc/vga.inc>

;; The picture's dots across.
WIDTH = 320

;; The picture's lines.
HEIGHT = 200

;; The colors of the circles.
COLOR_COUNT = 64

;; The number of the first of them. Color 0 is the border's, and stays black.
FIRST_COLOR = 1

;; The colors that the PC has the time to change from a vertical retrace's start to the next picture's, half of them.
COLORS_AT_ONCE = COLOR_COUNT / 2

;; The bytes of a color: its red, its green and its blue.
COLOR_BYTES = 3

.section CODE

;; Shows the rings until a key is pressed, or says that there is no VGA.
.proc Main
    rc_cls
    call FindVga
    jnc  Found
    mov  si,NoVga
    call Say
    rc_exit

    Found:
    mov  si,Title
    call Say
    rc_getkey
    call MakeColors
    mov  ax,VIDEO_SET_MODE << 8 | MODE_VGA_320_200
    int  INT_VIDEO
    call DrawRings
    call MoveColors

    ; Text again, with characters of 8 lines.
    mov  ax,VIDEO_SET_MODE << 8 | MODE_COLOR_80
    int  INT_VIDEO
    mov  ax,VGA_USE_FONT_8
    mov  bl,0
    int  INT_VIDEO
    rc_cls
    call SayRows
    rc_exit
.endproc

;; Looks for a VGA that has its color modes and whose display is in use. With a monochrome monitor it hasn't. On a Tandy
;; 1000 SX the VGA is there but doesn't know its display, and the mode tells it.
;; Out: carry = set if there is none
;; Changes: AX, BX
.proc FindVga
    mov  ax,VIDEO_READ_DISPLAYS
    int  INT_VIDEO
    cmp  al,VIDEO_READ_DISPLAYS >> 8
    jne  None
    cmp  bl,DISPLAY_VGA_COLOR
    je   Done
    cmp  bl,DISPLAY_NOT_KNOWN
    jne  None
    mov  ah,VIDEO_GET_MODE
    int  INT_VIDEO
    cmp  al,MODE_COLOR_80
    je   Done

    None:
    stc

    Done:
    ret
.endproc

;; Fills <Colors>: the red, the green and the blue each go up and down once in the 64 colors, a third of them apart. The
;; same 64 follow, so that they can start at any one.
;; Changes: AX, CX, DI, ES
.proc MakeColors
    push ds
    pop  es
    cld
    mov  di,Colors
    xor  cx,cx

    NextColor:
    mov  al,cl
    call MakeWave
    mov  al,cl
    add  al,COLOR_COUNT / 3
    call MakeWave
    mov  al,cl
    add  al,COLOR_COUNT * 2 / 3
    call MakeWave
    inc  cx
    cmp  cx,COLOR_COUNT * 2
    jb   NextColor
    ret
.endproc

;; Stores how bright a wave is at a place in it: 0 at the start, 62 in the middle, and 0 at the end.
;; In: AL = the place, of which its lowest 6 bits count, ES:DI = where the byte goes
;; Out: DI = after the byte
;; Changes: AX
.proc MakeWave
    and  al,COLOR_COUNT - 1
    cmp  al,COLOR_COUNT / 2
    jb   Rising
    xor  al,COLOR_COUNT - 1

    Rising:
    shl  al,1
    stosb
    ret
.endproc

;; Draws the circles. A dot's color is the square of its distance from the middle, divided by 64, of which the lowest 6
;; bits count. The square goes from one dot to the next by adding twice the distance across, and 1.
;; Changes: AX, BX, CX, DX, SI, DI, ES
.proc DrawRings
    mov  ax,VGA_SEGMENT
    mov  es,ax
    xor  di,di
    mov  bx,-HEIGHT / 2

    NextLine:
    ; SI is the square at the left edge.
    mov  ax,bx
    imul bx
    add  ax,WIDTH / 2 * (WIDTH / 2)
    mov  si,ax
    mov  dx,1 - WIDTH
    mov  cx,WIDTH

    NextDot:
    mov  ax,si
    shl  ax,1
    shl  ax,1
    mov  al,ah
    and  al,COLOR_COUNT - 1
    add  al,FIRST_COLOR
    stosb
    add  si,dx
    add  dx,2
    loop NextDot
    inc  bx
    cmp  bx,HEIGHT / 2
    jne  NextLine
    ret
.endproc

;; Moves the colors, half of them from the start of each vertical retrace, until a key is pressed.
;; Changes: AX, BX, CX, DX, SI
.proc MoveColors
    ; BX is the place in <Colors> of the first color.
    mov  bx,Colors

    NextMove:
    mov  si,bx
    mov  al,FIRST_COLOR
    call SetHalf
    mov  al,FIRST_COLOR + COLORS_AT_ONCE
    call SetHalf
    add  bx,COLOR_BYTES
    cmp  bx,Colors + COLOR_COUNT * COLOR_BYTES
    jb   Look
    mov  bx,Colors

    Look:
    mov  ah,KEYBOARD_CHECK
    int  INT_KEYBOARD
    jz   NextMove
    mov  ah,KEYBOARD_READ
    int  INT_KEYBOARD
    ret
.endproc

;; Waits for the start of the next vertical retrace, and sets half of the colors, before the picture starts again.
;; In: AL = the number of the first one, SI = its bytes
;; Out: SI = after the last one's bytes
;; Changes: AX, CX, DX
.proc SetHalf
    mov  ah,al
    mov  dx,VGA_STATUS

    ; Not the retrace that may be on now, of which too little can be left.
    LastRetrace:
    in   al,dx
    test al,VGA_STATUS_RETRACE
    jnz  LastRetrace

    Drawing:
    in   al,dx
    test al,VGA_STATUS_RETRACE
    jz   Drawing
    mov  al,ah
    mov  dx,VGA_COLOR_WRITE
    out  dx,al
    mov  dx,VGA_COLOR_DATA
    mov  cx,COLORS_AT_ONCE

    NextColor:
    .repeat COLOR_BYTES
    lodsb
    out  dx,al
    .endrepeat
    loop NextColor
    ret
.endproc

;; Writes how many rows of text there are.
;; Changes: AX, BX, CX, DX, SI, BP, ES
.proc SayRows
    mov  si,Rows
    call Say
    mov  ax,VGA_READ_FONT
    mov  bh,VGA_FONT_8
    int  INT_VIDEO
    mov  al,dl
    inc  ax

    ; The tens in AH, and the ones in AL.
    aam
    mov  bx,ax
    mov  al,bh
    add  al,'0'
    rc_putchar
    mov  al,bl
    add  al,'0'
    rc_putchar
    mov  si,RowsEnd
    call Say
    ret
.endproc

;; Writes a text.
;; In: SI = the text, ending in a 0
;; Changes: AX, SI
.proc Say
    lodsb
    or   al,al
    jz   Written
    rc_putchar
    jmps Say

    Written:
    ret
.endproc

.section RODATA

;; Asks for the first key.
Title:
    .byte "Press a key for the rings, and another to end them.", RC_NEWLINE, 0

;; Says that the machine has no VGA, or one with a monochrome monitor, or that its other display is in use.
NoVga:
    .byte "This program needs a VGA with its color modes.", RC_NEWLINE, 0

;; Starts the last line.
Rows:
    .byte "This text has ", 0

;; Ends the last line.
RowsEnd:
    .byte " rows.", RC_NEWLINE, 0

.section BSS

;; The colors, twice.
Colors:
    .res COLOR_COUNT * 2 * COLOR_BYTES
