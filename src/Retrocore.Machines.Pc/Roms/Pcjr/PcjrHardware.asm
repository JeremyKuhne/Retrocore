; retrocore: style=strict

;; The IBM PCjr's ports, and the values that the BIOS writes to them.

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = $F0000

;; The segment that the ROMs are in.
;; Also: CODE (JRTR83)
BIOS_SEGMENT = ROM_BASE>>4

;; The factory's equipment gets each test's number here, and the errors.
FactoryPort = $10

;; The low byte of an error goes to the factory's equipment here.
FactoryErrorLow = $11

;; The high byte of an error goes to the factory's equipment here.
FactoryErrorHigh = $12

;; The factory's equipment gets a sign of life here.
FactoryTickPort = $13

; The interrupt controller, an 8259.

;; The controller's commands.
;; Also: INTA00 (JRTR83)
InterruptControl = $20

;; A 1 for each of the eight interrupts that is held off: bit 0, the timer; 1, the expansion bus; 3, the serial port;
;; 4, the modem; 5, the vertical retrace; 6, the diskette's watchdog.
;; Also: INTA01 (JRTR83)
InterruptMask = $21

;; For <InterruptControl>: the interrupt is dealt with, and the next may come.
;; Also: EOI (JRTR83)
END_OF_INTERRUPT = $20

; The timer, an 8253 that counts 1,193,182 times a second. Port $40 counts for the time of day and $41 for the bits
; that the keyboard sends.

;; The counter whose end is the timer's interrupt.
;; Also: TIMER (JRTR83), TIMER0 (JRTR83)
Timer0 = $40

;; The counter that times the keyboard's bits, and the time of a diskette's operation.
Timer1 = $41

;; The counter for the speaker and the cassette.
Timer2 = $42

;; The counters' modes.
;; Also: TIM_CTL (JRTR83)
TimerControl = $43

;; For <TimerControl>: counter 1 makes a square wave, with a count of two bytes.
TIMER1_SQUARE = %01110110

;; For <TimerControl>: counter 1 counts down once, from a count of two bytes.
TIMER1_ONCE = %01110000

;; For <TimerControl>: hold counter 1's count to be read.
TIMER1_LATCH = %01000000

;; For <TimerControl>: counter 2 makes a square wave, with a count of two bytes.
TIMER2_SQUARE = %10110110

; The ports of the board's 8255.

;; The scan code that <KeyboardInterrupt> gets, where the PC has the keyboard's.
;; Also: PORT_A (JRTR83), KBPORT (JRTR83)
KeyboardData = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2, the display's text modes; 3, the cassette's motor is off; 4,
;; the beeper and the cassette's input are off; 5 and 6, what sounds: the beeper, the cassette, the expansion bus or
;; the sound chip.
;; Also: PORT_B (JRTR83)
BoardControl = $61

;; Bit 0, a key has come; 1, no modem; 2, no diskette adapter; 3, no memory expansion; 4, the cassette's input; 5,
;; counter 2's output; 6, the keyboard's data; 7, no keyboard cable.
;; Also: PORT_C (JRTR83)
BoardStatus = $62

;; The 8255's control register.
;; Also: CMD_PORT (JRTR83)
BoardModes = $63

;; For <BoardModes>: ports A and B out, and C in.
;; Also: MODE_8255 (JRTR83)
OUTPUT_AND_STATUS = $89

;; In <BoardStatus>: the cassette's input.
CASSETTE_INPUT = $10

;; In <BoardStatus>: counter 2's output.
TIMER2_OUTPUT = $20

;; Bit 7 lets the keyboard's interrupt through; 6, tests its receiver with an infrared signal; 5, counter 1 counts
;; counter 0's ends. Reading the port forgets a key that has come.
;; Also: NMI_PORT (JRTR83)
NmiMask = $A0

;; The sound chip, an SN76496N.
SoundChip = $C0

; The diskette adapter.

;; The adapter's register: bit 0, the drive's motor; 5, the watchdog may interrupt; 6, its strobe; 7, no reset.
;; Also: NEC_CTL (JRTR83)
DisketteControl = $F2

;; The diskette controller's status: bit 5, it moves bytes; 6, it has a byte to give; 7, it is ready for a byte.
;; Also: NEC_STAT (JRTR83)
DisketteState = $F4

;; The diskette controller's data.
;; Also: NEC_DATA (JRTR83)
DisketteData = $F5

;; In <DisketteControl>: the controller is not held in reset.
;; Also: FDC_RESET (JRTR83)
DISKETTE_NO_RESET = $80

;; In <DisketteControl>: the watchdog may interrupt.
;; Also: WD_ENABLE (JRTR83)
WATCHDOG_ON = $20

;; In <DisketteControl>: the watchdog starts when this goes low.
;; Also: WD_STROBE (JRTR83)
WATCHDOG_STROBE = $40

;; In <DisketteControl>: the first drive's motor.
DRIVE_ENABLE = $01

;; In <DisketteState>: the controller moves bytes.
;; Also: BUSY_BIT (JRTR83)
DISKETTE_TRANSFER = $20

;; In <DisketteState>: the controller has a byte to give.
;; Also: DIO (JRTR83)
DISKETTE_HAS_BYTE = $40

;; In <DisketteState>: the controller is ready for a byte.
;; Also: RQM (JRTR83)
DISKETTE_READY = $80

;; In the controller's first byte of status: a move of the head has ended.
;; Also: SEEK_END (JRTR83)
MOVE_ENDED = $20

; The display and the other ports.

;; The joysticks: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

;; The display's 6845: the number of a register. Its value goes to the next port.
COLOR_CRTC = $03D4

;; The display's gate array: the number of a register, and then its value. Reading it makes the next byte a number,
;; and gives the status: bit 0, the picture shows; 1, the light pen's trigger; 2, the light pen's switch; 3, the
;; vertical retrace; 4, the video data.
;; Also: VGA_CTL (JRTR83)
DisplayControl = $03DA

;; Which 16K of the memory the display shows, in bits 0 to 2, and which the processor sees at <COLOR_MEMORY>, in bits
;; 3 to 5; 6 and 7, how the display goes through it.
;; Also: PAGREG (JRTR83)
PageRegister = $03DF

;; In <PageRegister>: the part that shows.
;; Also: CRTREG (JRTR83)
SHOWN_PAGES = $07

;; In <PageRegister>: the part that the processor sees.
;; Also: CPUREG (JRTR83)
SEEN_PAGES = $38

;; The segment of the display's memory.
COLOR_MEMORY = $B800

;; The modem's 8250: its first port.
MODEM_PORT = $03F8

;; The serial port's 8250: its first port.
SERIAL_PORT = $02F8

; Characters.

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13
