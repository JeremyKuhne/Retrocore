; retrocore: style=strict

;; The ports of a Tandy 1000 and a 1000 SX, and the values that the BIOS writes to them.

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = $F0000

;; The segment that the ROMs are in.
BIOS_SEGMENT = ROM_BASE>>4

; The DMA controller, an 8237. Each address and count takes two bytes, the low one first. A 1000 only has it with an
; expansion board.

;; Channel 0's count, less 1, of the refresh of the memory.
DmaCount0 = $01

;; Channel 2's address, of the diskette.
DmaAddress2 = $04

;; Channel 2's count, less 1.
DmaCount2 = $05

;; The command register, and the status when it is read.
DmaCommand = $08

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; Any write resets the controller.
DmaReset = $0D

;; Any write turns all channels on.
DmaClearMask = $0E

;; Which channels are off, a bit each.
DmaAllMasks = $0F

;; Bits 16 to 19 of channel 2's addresses.
DmaPage2 = $81

;; Bits 16 to 19 of channel 3's addresses.
DmaPage3 = $82

;; Bits 16 to 19 of channel 1's addresses.
DmaPage1 = $83

;; For <DmaMode>: channel 2 writes the diskette's bytes to memory.
DMA_DISKETTE_READ = $46

;; For <DmaMode>: channel 2 reads memory for the diskette.
DMA_DISKETTE_WRITE = $4A

;; For <DmaMode>: channel 2 counts the diskette's bytes and moves none.
DMA_DISKETTE_VERIFY = $42

; The interrupt controller, an 8259.

;; The controller's commands.
InterruptControl = $20

;; A 1 for each of the eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 2, the hard disk; 3 and
;; 4, the serial ports; 5, the vertical retrace; 6, the diskette; 7, the printer.
InterruptMask = $21

;; For <InterruptControl>: the interrupt is dealt with, and the next may come.
END_OF_INTERRUPT = $20

; The timer, an 8253 that counts 1,193,182 times a second.

;; The counter whose end is the timer's interrupt.
Timer0 = $40

;; The counter that asks for each refresh of the memory.
Timer1 = $41

;; The counter for the speaker.
Timer2 = $42

;; The counters' modes.
TimerControl = $43

;; For <TimerControl>: counter 2 makes a square wave, with a count of two bytes.
TIMER2_SQUARE = %10110110

; The board's ports.

;; The keyboard's scan code.
KeyboardData = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 4, the speaker inside is off, on the SX; 5 and 6, what sounds: 0,
;; the timer; 2, the expansion bus; 3, the sound chip; 7, clear the keyboard.
BoardControl = $61

;; Written: bits 1 and 2, the keyboard's data and clock; 3, the processor runs at 7.16 MHz, on the SX. Read: bit 4,
;; the display has memory of its own, 256K, and 6, the monitor is a monochrome one, both on the SX; 5, counter 2's
;; output.
BoardStatus = $62

.if VERSION = 1
;; The control register of the 8255 that the three ports above are in. The SX has a chip of Tandy's own.
BoardModes = $63

;; For <BoardModes>: port A in, port B out, and port C's high half in and low half out.
KEYBOARD_AND_CONTROL = $98
.endif

.if VERSION >= 2
;; In <BoardStatus>: the processor runs at 7.16 MHz.
FAST_PROCESSOR = $08

;; In <BoardStatus>: the display has memory of its own, 256K.
OWN_DISPLAY_MEMORY = $10

;; In <BoardStatus>: the monitor is a monochrome one.
MONOCHROME_MONITOR = $40
.endif

;; Bits 1 to 3, where the board's memory with the display's is, as the number of a 128K; 7, the interrupt that can't be
;; masked may come. On the SX also bit 0, the board's display is off, and 4, the display has 256K.
MemoryControl = $A0

;; The sound chip, an SN76496.
SoundChip = $C0

; The expansion bus and the display.

;; Bit 0 turns an expansion unit on.
ExpansionEnable = $0213

;; The first printer's data, on the board.
PRINTER_PORT = $0378

;; The monochrome adapter's 6845: the number of a register. Its value goes to the next port.
MONOCHROME_CRTC = $03B4

;; The monochrome adapter's mode register.
MonochromeMode = $03B8

;; The display's 6845: the number of a register. Its value goes to the next port.
COLOR_CRTC = $03D4

;; The display's mode register: bit 0, 80 columns, or the graphics modes that take 32K; 1, graphics; 2, no color; 3,
;; the picture shows; 4, 640 dots; 5, characters blink.
ColorMode = $03D8

;; The display's color register: bits 0 to 3, the background; 4, the bright palette, and 5, the other one, of 4 colors.
ColorPort = $03D9

;; Written: the number of a register of the video array, whose value then goes to <VideoArrayData>. While it is $10 or
;; more, the picture is wrong. Read: the display's status: bit 0, the memory may be used without snow; 1, the light
;; pen's trigger; 2, the light pen's switch; 3, the vertical retrace.
VideoArray = $03DA

;; Any write forgets the light pen's trigger.
LightPenReset = $03DB

;; Bit 0, modes of 64K; 3 and 4, address bits 17 and 18 of the shown memory; 5 and 6, those of the memory that the
;; processor sees; 7, the display has 256K.
HighPageRegister = $03DD

;; The value of the video array's register that <VideoArray> named last.
VideoArrayData = $03DE

;; Bits 0 to 2, which 16K of the memory the display shows; 3 to 5, which the processor sees at <COLOR_MEMORY>; 6 and
;; 7, how the 6845's lines go through the memory.
PageRegister = $03DF

;; In <VideoArray>: which bits of a color count.
PALETTE_MASK = 1

;; In <VideoArray>: the color of the border.
BORDER_COLOR = 2

;; In <VideoArray>: bit 0, the ports of a monochrome adapter answer; 2, <BORDER_COLOR> counts; 3, 4 colors with 640
;; dots; 4, 16 colors.
ARRAY_MODE = 3

;; In <VideoArray>: the first of the 16 colors of the palette.
PALETTE = $10

;; The segment of the monochrome adapter's memory.
MONOCHROME_MEMORY = $B000

;; The segment of the display's memory, as the processor sees it.
COLOR_MEMORY = $B800

; The diskette adapter.

.if VERSION >= 2
;; Bit 1 makes the two drives change places, on the SX.
DriveSwap = $03F1
.endif

;; Bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 and 5, the two drives' motors; 6, the terminal count,
;; which ends a transfer without DMA.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 5, it moves bytes; 6, it has a byte to give; 7, it is ready for a
;; byte.
DisketteState = $03F4

;; The diskette controller's data.
DisketteData = $03F5

; The scan codes of the keys that the BIOS treats by themselves. A key that goes up sends its code with bit 7 set.

;; Ctrl.
CTRL_KEY = $1D

;; The left Shift.
LEFT_SHIFT_KEY = $2A

;; The right Shift.
RIGHT_SHIFT_KEY = $36

;; Print.
PRINT_KEY = $37

;; Alt.
ALT_KEY = $38

;; Caps Lock.
CAPS_LOCK_KEY = $3A

;; Num Lock.
NUM_LOCK_KEY = $45

;; Hold.
HOLD_KEY = $46

;; The 7 of the keypad, the first of the keys that <PadKey> deals with.
FIRST_PAD_KEY = $47

;; Delete.
DELETE_KEY = $53

;; Break.
BREAK_KEY = $54

;; Insert.
INSERT_KEY = $55

; Characters.

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13
