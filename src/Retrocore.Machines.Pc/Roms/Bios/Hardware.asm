; retrocore: style=strict

;; The ports of an IBM PC's board and adapters, and the values that the BIOS writes to them.

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = $F0000

;; The segment that the ROMs are in.
;; Also: CODE (PCTR83)
BIOS_SEGMENT = ROM_BASE>>4

; The DMA controller, an 8237. Each address and count takes two bytes, the low one first.

;; Channel 0's address: the refresh of the memory.
;; Also: DMA (PCTR83)
DmaAddress0 = $00

;; Channel 0's count, less 1.
DmaCount0 = $01

;; Channel 2's address: the diskette.
DmaAddress2 = $04

;; Channel 2's count, less 1.
DmaCount2 = $05

;; The command register, and the status when it is read.
;; Also: DMA08 (PCTR83)
DmaCommand = $08

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; Any write resets the controller.
DmaReset = $0D

;; Bits 16 to 19 of channel 2's addresses.
DmaPage2 = $81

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
;; Also: INTA00 (PCTR83)
InterruptControl = $20

;; A 1 for each of the eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 4, the first serial
;; adapter; 6, the diskette.
;; Also: INTA01 (PCTR83)
InterruptMask = $21

;; For <InterruptControl>: the interrupt is dealt with, and the next may come.
;; Also: EOI (PCTR83)
END_OF_INTERRUPT = $20

; The timer, an 8253 that counts 1,193,182 times a second.

;; The counter whose end is the timer's interrupt.
;; Also: TIMER0 (PCTR83)
Timer0 = $40

;; The counter that asks for each refresh of the memory.
Timer1 = $41

;; The counter for the speaker and the cassette.
Timer2 = $42

;; The counters' modes.
;; Also: TIM_CTL (PCTR83)
TimerControl = $43

;; For <TimerControl>: counter 1 divides, by a low byte alone.
TIMER1_REFRESH = %01010100

;; For <TimerControl>: hold counter 1's count to be read.
TIMER1_LATCH = %01000000

;; For <TimerControl>: counter 0 makes a square wave, with a count of two bytes.
TIMER0_SQUARE = %00110110

;; For <TimerControl>: counter 2 makes a square wave, with a count of two bytes.
TIMER2_SQUARE = %10110110

; The ports of the board's 8255.

;; The keyboard's scan code, or on a PC the first block of switches when bit 7 of <BoardControl> is 1.
;; Also: PORT_A (PCTR83)
KeyboardData = $60

.if VERSION >= 4
;; What the startup tests now, or the fault that stopped it: the same port, which the XT's board can also write to.
StartupCode = $60
.endif

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2, which switches <BoardStatus> shows; 3, the cassette's motor
;; is off; 4 and 5, no parity checks of the board's memory and of the expansion bus; 6, the keyboard's clock may run;
;; 7, clear the keyboard. On the XT, bit 3 is which switches <BoardStatus> shows, and bit 2 has no use.
;; Also: PORT_B (PCTR83)
BoardControl = $61

;; Bits 0 to 3, switches; 4, the cassette's input; 5, counter 2's output; 6, a parity error on the expansion bus; 7,
;; one on the board. On the XT bit 4 is the speaker's line.
;; Also: PORT_C (PCTR83)
BoardStatus = $62

;; The 8255's control register.
;; Also: CMD_PORT (PCTR83)
BoardModes = $63

;; In <BoardControl>: clear the keyboard's scan code, and hold the keyboard off.
CLEAR_KEYBOARD = $80

;; In <BoardStatus>: the cassette's input.
CASSETTE_INPUT = $10

;; In <BoardStatus>: counter 2's output.
TIMER2_OUTPUT = $20

;; Bit 7 lets the interrupt that can't be masked through.
NmiMask = $A0

; The adapters.

;; The game adapter: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

;; The expansion unit's data latch.
ExpansionData = $0210

;; Bit 0 turns the expansion unit on.
ExpansionEnable = $0213

;; What the expansion unit saw on the bus: the data, and at the next two ports the address's high and low bytes.
ExpansionBus = $0214

;; The monochrome adapter's 6845: the number of a register. Its value goes to the next port.
MONOCHROME_CRTC = $03B4

;; The monochrome adapter's mode register.
MonochromeMode = $03B8

;; The monochrome adapter's status.
MonochromeStatus = $03BA

;; The color adapter's 6845: the number of a register. Its value goes to the next port.
COLOR_CRTC = $03D4

;; The color adapter's mode register.
ColorMode = $03D8

;; The color adapter's status: bit 0, the memory may be used without snow; 1, the light pen's trigger; 2, the light
;; pen's switch; 3, the vertical retrace.
ColorStatus = $03DA

;; The diskette adapter's register: bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 to 7, the drives'
;; motors.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 6, the next byte comes from it; 7, it is ready to pass a byte.
DisketteState = $03F4

;; The diskette controller's data.
DisketteData = $03F5

;; The segment of the monochrome adapter's memory.
MONOCHROME_MEMORY = $B000

;; The segment of the color adapter's memory.
COLOR_MEMORY = $B800

; Characters.

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13

; The scan codes of the keys that the BIOS treats by themselves. A key that goes up sends its code with bit 7 set.

;; Ctrl.
;; Also: CTL_KEY (PCTR83)
CTRL_KEY = 29

;; The left Shift.
;; Also: LEFT_KEY (PCTR83)
LEFT_SHIFT_KEY = 42

;; The right Shift.
;; Also: RIGHT_KEY (PCTR83)
RIGHT_SHIFT_KEY = 54

;; F1, which the XT's startup waits for after a fault.
F1_KEY = 59

;; Alt.
ALT_KEY = 56

;; Caps Lock.
;; Also: CAPS_KEY (PCTR83)
CAPS_LOCK_KEY = 58

;; Num Lock, and Pause with Ctrl.
;; Also: NUM_KEY (PCTR83)
NUM_LOCK_KEY = 69

;; Scroll Lock, and Break with Ctrl.
;; Also: SCROLL_KEY (PCTR83)
SCROLL_LOCK_KEY = 70

;; Ins, and 0 on the keypad.
;; Also: INS_KEY (PCTR83)
INSERT_KEY = 82

;; Del, and the period on the keypad.
;; Also: DEL_KEY (PCTR83)
DELETE_KEY = 83
