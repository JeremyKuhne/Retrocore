; retrocore: style=strict

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = $F0000

;; The segment that the ROMs are in.
;; Also: CODE (PCAT86)
BIOS_SEGMENT = ROM_BASE>>4

;; A byte times this is in both halves of a word.
;; Also: X (PCAT86)
BOTH = $0101

;; A byte times this is in the high half of a word.
;; Also: H (PCAT86)
HIGH = $0100

;; Channel 0's address.
;; Also: DMA (PCAT86)
DmaAddress0 = $00

;; Channel 2's address: the diskette.
DmaAddress2 = $04

;; Channel 2's count, less 1.
DmaCount2 = $05

;; The command register, and the status when it is read.
;; Also: DMA08 (PCAT86)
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
;; Also: DMA_PAGE (PCAT86)
DmaPage2 = $81

;; Bits 16 to 19 of channel 1's addresses.
DmaPage1 = $83

;; The controller's commands.
;; Also: INTA00 (PCTR83)
InterruptControl = $20

;; A 1 for each of the first controller's eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 4, the
;; first serial adapter; 6, the diskette.
;; Also: INTA01 (PCAT86)
InterruptMask = $21

;; For <InterruptControl>: the interrupt is dealt with, and the next may come.
;; Also: EOI (PCAT86)
END_OF_INTERRUPT = $20

;; The counter whose end is the timer's interrupt.
;; Also: TIMER (PCAT86), TIMER0 (PCAT84)
Timer0 = $40

;; The counter that asks for each refresh of the memory.
Timer1 = $41

;; The counter for the speaker.
Timer2 = $42

;; The counters' modes.
;; Also: TIM_CTL (PCAT84)
TimerControl = $43

;; A key's code from the keyboard.
;; Also: PORT_A (PCAT86), KBD_IN (PCAT84), KB_DATA (PCAT84)
KeyboardData = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2, no use; 3, which switches <BoardStatus> shows; 4 and 5, no
;; parity checks of the board's memory and of the expansion bus; 6, the keyboard's clock may run; 7, clear the keyboard.
;; Also: PORT_B (PCTR83)
BoardControl = $61

;; In <BoardStatus>: either parity error.
;; Also: PARITY_ERR (PCAT86)
PARITY_ERRORS = %11000000

;; In <BoardStatus>: a parity error on an adapter.
;; Also: IO_CHECK (PCAT86), IO_CHK (PCAT84)
ADAPTER_PARITY_ERROR = $40

;; In <BoardStatus>: a parity error on the board.
;; Also: PARITY_CHECK (PCAT86), PRTY_CHK (PCAT84)
BOARD_PARITY_ERROR = $80

;; In <BoardControl>: counter 2 counts.
;; Also: GATE2 (PCAT86)
TIMER2_GATE = $01

;; In <BoardControl>: counter 2 drives the speaker.
;; Also: SPK2 (PCAT86)
SPEAKER_ON = $02

;; The keyboard had more keys than it can hold.
;; Also: KB_OVER_RUN (PCAT86)
KEYBOARD_OVERRUN = $FF

;; Comes before the code of a key that the first PC's keyboard doesn't have.
;; Also: MC_E0 (PCAT86)
MARK_E0 = $E0

;; Comes before the codes of the Pause key.
;; Also: MC_E1 (PCAT86)
MARK_E1 = $E1

;; The game adapter: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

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

;; In <ColorStatus>: the vertical retrace.
;; Also: RVRT (PCAT86)
RETRACE = $08

;; In <ColorStatus>: the display's memory may be used without snow.
;; Also: RHRZ (PCAT86)
NO_SNOW = $01

;; The diskette adapter's register: bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 and 5, the drives'
;; motors.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 6, the next byte comes from it; 7, it is ready to pass
;; a byte.
DisketteState = $03F4

;; When written, the data rate: 0, 500,000 bits a second; 1, 300,000; 2, 250,000. When read, bit 7 is 1 after the
;; diskette was changed.
DisketteRate = $03F7

;; In <DisketteRate>: the drive's door has been open.
;; Also: DSK_CHG (PCAT86)
DISKETTE_CHANGED = $80

;; In the first of <ControllerStatus> after the command 4: the head is at track 0.
;; Also: HOME (PCAT86)
DRIVE_AT_HOME = $10

;; A track that a drive with 40 doesn't have, so its head comes to the stop before.
;; Also: TRK_SLAP (PCAT86)
STOP_TRACK = 48

;; Where the search for track 0 begins, a track at a time.
;; Also: QUIET_SEEK (PCAT86)
SLOW_TRACK = 10

;; The second one: the head's load time.
;; Also: MD_SPEC2 (PCAT86)
MediaSpecify2 = 1

;; The sectors of a track.
;; Also: MD_SEC_TRK (PCAT86)
MediaSectors = 4

;; The gap between two sectors, for reading and writing.
;; Also: MD_GAP (PCAT86)
MediaGap = 5

;; The number of the last track.
;; Also: MD_MAX_TRK (PCAT86)
MediaLastTrack = 11

;; The data rate, as in <RATE_BITS>.
;; Also: MD_RATE (PCAT86)
MediaRate = 12

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; Goes to the next line.
;; Also: LF (PCAT86)
LINE_FEED = 10

;; Goes to the line's start.
;; Also: CR (PCAT86)
CARRIAGE_RETURN = 13

;; Ctrl.
;; Also: CTL_KEY (PCAT86)
CTRL_KEY = 29

;; The left Shift.
;; Also: LEFT_KEY (PCAT86)
LEFT_SHIFT_KEY = 42

;; The right Shift.
;; Also: RIGHT_KEY (PCAT86)
RIGHT_SHIFT_KEY = 54

;; Alt.
ALT_KEY = 56

;; Caps Lock.
;; Also: CAPS_KEY (PCAT86)
CAPS_LOCK_KEY = 58

;; Num Lock, and Pause with Ctrl.
;; Also: NUM_KEY (PCAT86)
NUM_LOCK_KEY = 69

;; Scroll Lock, and Break with Ctrl.
;; Also: SCROLL_KEY (PCAT86)
SCROLL_LOCK_KEY = 70

;; Ins, and 0 on the keypad.
;; Also: INS_KEY (PCAT86)
INSERT_KEY = 82

;; Del, and the period on the keypad.
;; Also: DEL_KEY (PCAT86)
DELETE_KEY = 83

;; System Request, which PrtSc is with Alt on an enhanced keyboard.
;; Also: SYS_KEY (PCAT86)
SYSTEM_KEY = 84

;; F11.
;; Also: F11_M (PCAT86)
F11_KEY = 87

;; F12.
;; Also: F12_M (PCAT86)
F12_KEY = 88

;; Channel 0's count, less 1.
DmaCount0 = $01

;; For <TimerControl>: counter 1 divides, by a low byte alone.
TIMER1_REFRESH = %01010100

;; For <TimerControl>: hold counter 1's count to be read.
TIMER1_LATCH = %01000000

;; For <TimerControl>: counter 0 makes a square wave, with a count of two bytes.
TIMER0_SQUARE = %00110110

;; What the startup tests now, or the fault that stopped it: the same port, which the board can also write to.
StartupCode = $60

;; Bits 0 to 3, switches; 4, the speaker's line; 5, counter 2's output; 6, a parity error on the expansion bus; 7, one
;; on the board.
;; Also: PORT_C (PCTR83)
BoardStatus = $62

;; The 8255's control register.
;; Also: CMD_PORT (PCTR83)
BoardModes = $63

;; Bit 7 lets the interrupt that can't be masked through.
NmiMask = $A0

;; The expansion unit's data latch.
ExpansionData = $0210

;; What the expansion unit saw on the bus: the data, and at the next two ports the address's high and low bytes.
ExpansionBus = $0214

;; The segment of the monochrome adapter's memory.
MONOCHROME_MEMORY = $B000

;; F1, which the XT's startup waits for after a fault.
F1_KEY = 59

;; What kind of diskette adapter there is: $50 in the high five bits is one that has several data rates.
AdapterId = $03F1

;; The model of an XT with this BIOS, in <MachineModel>.
XT_MODEL = $FB

;; A kind of the model, in <SystemDescription>.
XT_SUBMODEL = 0

;; The BIOS's revision.
.if VERSION >= 2
XT_REVISION = 2
.else
XT_REVISION = 1
.endif

;; What the machine has: bit 7, a fixed disk that uses channel 3 of the DMA controller; 6, a second interrupt
;; controller; 5, a clock with a battery; 4, a call of interrupt $15 for each key. Version 1 has bit 6 in the
;; place of bit 7.
.if VERSION >= 2
XT_FEATURES = %10010000
.else
XT_FEATURES = %01010000
.endif
