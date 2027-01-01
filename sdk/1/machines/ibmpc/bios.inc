; retrocore: style=strict
;; The IBM PC's BIOS services, its data, and the color/graphics adapter, which its compatibles have too
;;
;; The machine headers of the IBM PC, the PC XT, the PC AT, the PCjr and the Tandy 1000 include it. A service is called
;; by its interrupt, as `INT INT_VIDEO`, with its function in AH. It keeps every register but those it returns something
;; in and those its own comment names. Names of locations in the BIOS's data are addresses from 0: a program reaches
;; them with 0 in a segment register, as `MOV AL,[VideoMode]` after an `ES` prefix with ES 0.

; The interrupts of the keyboard and the timer, whose vectors a program can point at routines of its own.

;; The interrupt the BIOS makes itself when Shift and Print Screen, or the PCjr's Fn and P, are pressed, which prints
;; the screen.
INT_PRINT_SCREEN = $05

;; The timer's interrupt, 18.2 times a second. The BIOS counts it in <TimerTicks> and calls <INT_TIMER_TICK>.
INT_TIMER = $08

;; The keyboard's interrupt, for each key pressed and each released. On the PCjr the BIOS calls it itself, once it has
;; put the PC's code for the key at <KEYBOARD_DATA>, so a routine there sends no <END_OF_INTERRUPT>.
INT_KEYBOARD_DATA = $09

; The BIOS's services.

;; The screen's services. Those here change AX, and may change BP, and keep the rest.
INT_VIDEO = $10

;; Returns in AX the equipment word, <EquipmentFlags>.
INT_EQUIPMENT = $11

;; Returns in AX the memory's size in kilobytes, <MemoryKilobytes>.
INT_MEMORY_SIZE = $12

;; The diskette's services, with the function in AH and the drive in DL.
INT_DISKETTE = $13

;; The serial ports' services, with the port in DX.
INT_SERIAL = $14

;; The keyboard's services, which change only AX and the flags.
INT_KEYBOARD = $16

;; The printers' services, with the printer in DX.
INT_PRINTER = $17

;; Starts the ROM's BASIC, on a machine that has it.
INT_ROM_BASIC = $18

;; Starts the machine from its diskette again, and never returns: how a bare program ends.
INT_BOOTSTRAP = $19

;; The clock's services.
INT_CLOCK = $1A

;; What the BIOS calls when Ctrl and Break, or the PCjr's Fn and B, are pressed: a routine of the program's, or nothing.
INT_BREAK = $1B

;; What the BIOS calls at each tick of the timer: a routine of the program's, or nothing.
INT_TIMER_TICK = $1C

;; The vector here is no routine's: it points at the shapes of characters $80 to $FF in the graphics modes, eight bytes
;; each.
INT_GRAPHICS_CHARACTERS = $1F

; The functions of <INT_VIDEO>.

;; Sets the video mode in AL, one of those such as <MODE_COLOR_80>, and clears the screen.
VIDEO_SET_MODE = $00

;; Sets the cursor's first line, in CH, and last, in CL. $20 in CH turns it off.
VIDEO_SET_CURSOR_SHAPE = $01

;; Moves the cursor to the row in DH and the column in DL, from 0, on the page in BH.
VIDEO_SET_CURSOR = $02

;; Returns the row of the cursor in DH and its column in DL, and its shape in CX, for the page in BH.
VIDEO_GET_CURSOR = $03

;; Shows the text page in AL.
VIDEO_SET_PAGE = $05

;; Scrolls up, by the lines in AL or 0 to clear, the window from row CH and column CL to row DH and column DL. BH is the
;; attribute of the lines it clears.
VIDEO_SCROLL_UP = $06

;; Scrolls down, by the lines in AL or 0 to clear, the window from row CH and column CL to row DH and column DL. BH is
;; the attribute of the lines it clears.
VIDEO_SCROLL_DOWN = $07

;; Returns the character at the cursor in AL and its attribute in AH, for the page in BH.
VIDEO_READ_CHARACTER = $08

;; Writes the character in AL with the attribute in BL, CX times from the cursor of the page in BH, which stays there.
VIDEO_WRITE_CHARACTER = $09

;; Writes the character in AL as it is, with the attributes there, CX times from the cursor of the page in BH.
VIDEO_WRITE_CHARACTER_ONLY = $0A

;; Sets the color in BL: with BH 0 the background's, or the border's in a text mode, and with BH 1 the palette's.
VIDEO_SET_COLOR = $0B

;; Draws the dot at column CX and row DX in the color in AL.
VIDEO_WRITE_DOT = $0C

;; Returns in AL the color of the dot at column CX and row DX.
VIDEO_READ_DOT = $0D

;; Writes the character in AL at the cursor and moves it on, scrolling at the bottom, in the color in BL in a graphics
;; mode. It takes the bell, a backspace, a line feed and a carriage return as what they do. It writes on the page
;; shown. The PC's first BIOS takes the cursor's place from the page in BH, so BH must be the page shown there.
VIDEO_TELETYPE = $0E

;; Returns the video mode in AL, the columns in AH and the page shown in BH.
VIDEO_GET_MODE = $0F

; The video modes that <VIDEO_SET_MODE> sets.

;; Text, 40 by 25, with no color on a composite monitor.
MODE_MONO_40 = 0

;; Text, 40 by 25, in 16 colors.
MODE_COLOR_40 = 1

;; Text, 80 by 25, with no color on a composite monitor.
MODE_MONO_80 = 2

;; Text, 80 by 25, in 16 colors.
MODE_COLOR_80 = 3

;; Graphics, 320 by 200 dots in 4 colors.
MODE_GRAPHICS_320 = 4

;; Graphics, 320 by 200 dots, with no color on a composite monitor.
MODE_GRAPHICS_320_MONO = 5

;; Graphics, 640 by 200 dots in 2 colors.
MODE_GRAPHICS_640 = 6

; The functions of <INT_KEYBOARD>.

;; Waits for a key, and returns its character in AL, or 0 for one with none, and its scan code in AH.
KEYBOARD_READ = $00

;; Clears the zero flag when a key waits, and returns it as <KEYBOARD_READ> does but leaves it; else sets the flag.
KEYBOARD_CHECK = $01

;; Returns the shift keys' state, <KeyboardFlags>, in AL.
KEYBOARD_SHIFT = $02

; The functions of <INT_CLOCK>.

;; Returns the ticks since midnight in CX and DX, the high word in CX, and in AL whether midnight has passed.
CLOCK_READ = $00

;; Sets the ticks since midnight to those in CX and DX, the high word in CX. Changes AH.
CLOCK_SET = $01

; The BIOS's data.

;; A word of what the machine has: bit 0 for diskette drives, one more than bits 6 and 7 of them, and the video mode it
;; started in at bits 4 and 5.
;; Also: EQUIP_FLAG (PCTR83)
EquipmentFlags = $0410

;; A word, the RAM in kilobytes that programs can have.
;; Also: MEMORY_SIZE (PCTR83)
MemoryKilobytes = $0413

;; The shift keys: $01 the right one and $02 the left, $04 Ctrl, $08 Alt, $10 Scroll Lock on, $20 Num Lock on, $40 Caps
;; Lock on and $80 Insert on.
;; Also: KB_FLAG (PCTR83)
KeyboardFlags = $0417

;; A word, the offset from $0400 of the next key to take from <KeyboardBuffer>.
;; Also: BUFFER_HEAD (PCTR83)
KeyboardHead = $041A

;; A word, the offset from $0400 of where the next key pressed goes. The buffer is empty when it is <KeyboardHead>'s.
;; Also: BUFFER_TAIL (PCTR83)
KeyboardTail = $041C

;; The keys that wait, 16 words with a character and then its scan code, of which one is always left empty.
;; Also: KB_BUFFER (PCTR83)
KeyboardBuffer = $041E

;; The video mode, as <VIDEO_SET_MODE> set it.
;; Also: CRT_MODE (PCTR83)
VideoMode = $0449

;; A word, the screen's columns.
;; Also: CRT_COLS (PCTR83)
VideoColumns = $044A

;; Eight words, the cursor's place on each page, the column and then the row.
;; Also: CURSOR_POSN (PCTR83)
CursorPositions = $0450

;; The page shown.
;; Also: ACTIVE_PAGE (PCTR83)
VideoPage = $0462

;; A double word, the timer's ticks since midnight.
;; Also: TIMER_LOW (PCTR83)
TimerTicks = $046C

; The color/graphics adapter.

;; The segment of the adapter's 16K. In text each character is a word there, its code and then its attribute, row by
;; row. In graphics the even lines are from offset 0, and the odd ones from <CGA_ODD_LINES>, 80 bytes to a line.
CGA_SEGMENT = $B800

;; How far the odd lines of a graphics mode are after the even ones.
CGA_ODD_LINES = $2000

;; The port of the index of the 6845's register that <CGA_CRTC_DATA> reaches.
CGA_CRTC_INDEX = $03D4

;; The port of the 6845's register that <CGA_CRTC_INDEX> chose.
CGA_CRTC_DATA = $03D5

; The PCjr has neither of these ports: its video gate array does their work.
.ifndef RC_MACHINE_PCJR
;; The port of the mode register: $01 80 columns, $02 graphics, $04 no color, $08 the picture on, $10 640 dots, and $20
;; for attributes that blink.
CGA_MODE = $03D8

;; The port of the color register: the border's or background's color in the low four bits, and with 4 colors $10 for
;; bright ones and $20 for cyan, magenta and white.
CGA_COLOR = $03D9
.endif

;; The port of the status, read: $01 while no dots are drawn, when a program can write the memory in 80 columns without
;; snow, and $08 in the vertical retrace. On the PCjr, which has no snow, $01 is the reverse: set while dots are drawn.
CGA_STATUS = $03DA

; The board's ports.

;; The port of the 8259's commands. A program's own hardware interrupt routine ends with <END_OF_INTERRUPT> here.
INTERRUPT_COMMAND = $20

;; What ends a hardware interrupt, written to <INTERRUPT_COMMAND>.
END_OF_INTERRUPT = $20

;; The port of the 8259's mask, a bit for each interrupt it holds back: $01 the timer's and $02 the keyboard's,
;; which on the PCjr isn't one of them.
INTERRUPT_MASK = $21

;; The port of the timer's counter 2, which the speaker plays: 1193182 divided by the pitch, the low byte first, after
;; <TIMER_SPEAKER_TONE> goes to <TIMER_CONTROL>.
TIMER_SPEAKER = $42

;; The port that sets how the timer's counters count.
TIMER_CONTROL = $43

;; What makes counter 2 a square wave, written to <TIMER_CONTROL>.
TIMER_SPEAKER_TONE = $B6

;; The port of the code of the key that the keyboard sent last.
KEYBOARD_DATA = $60

;; The port of the speaker's two low bits, $01 to run counter 2 and $02 to let it be heard. A program keeps the others.
SPEAKER_CONTROL = $61

; The text screen, as the BIOS starts it.

;; The screen's width in characters.
.if .defined(RC_MACHINE_PCJR)
SCREEN_COLUMNS = 40
.else
SCREEN_COLUMNS = 80
.endif

;; The screen's height in characters.
SCREEN_ROWS = 25
