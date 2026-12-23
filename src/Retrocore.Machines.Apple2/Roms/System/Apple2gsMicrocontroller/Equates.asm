; retrocore: style=strict
;; The microcontroller's ports, its variables and the numbers of their bits

; The names that end in a bit's use are bit numbers, for BBC, BBS, CLB and SEB. Those of the bits that <TestFlags> and
; the commands to the keyboard have are masks.

;; The number of layouts.
LAYOUT_COUNT = 10

;; The number of display languages.
LANGUAGE_COUNT = 8

;; The version that the 65C816 reads, in the low half.
.if ROM_VERSION = 3
VERSION = 6
.else
VERSION = 5
.endif

;; The top of the stack.
STACK_TOP = $5F

; The ports.

;; Port 0: the GLU's data.
GluData = $E0

;; Which of port 0's pins are outputs.
GluDirection = $E1

;; Port 1: with ROM 00 or 01, the built-in keyboard's row, a 0 for each key that is down.
Port1 = $E2

;; Which of port 1's pins are outputs.
Port1Direction = $E3

;; Port 2: bits 0-3 choose one of the GLU's registers, or a column of the built-in keyboard; bit 4 is the strobe,
;; which works while it is 0; <RESET_LINE> is the 65C816's reset, <BUILT_IN_RESET> the built-in keyboard's Reset key
;; and <BUS_LINE> the bus.
Port2 = $E4

;; Which of port 2's pins are outputs.
Port2Direction = $E5

;; Port 3: <BUS_PULL> pulls the bus down, bits 4 and 5 are the Option and Command keys as the game port's buttons, and
;; with ROM 00 or 01 the others are the built-in keyboard's modifier keys.
Port3 = $E8

;; Which of port 3's pins are outputs.
Port3Direction = $E9

;; Port R, inputs whose pins the logic board leaves alone.
PortR = $D0

;; The prescaler of timers 1 and 2.
Prescaler12 = $F9

;; Timer 1.
Timer1 = $FA

;; Timer 2.
Timer2 = $FB

;; Timer X's prescaler.
PrescalerX = $FC

;; Timer X, the watchdog: when it has run out, <Interrupted> starts the program again.
TimerX = $FD

;; The interrupts' control.
InterruptControl = $FE

;; The timers' control.
TimerControl = $FF

;; The control that lets timer X interrupt.
TIMER_X_INTERRUPT = %01000000

;; Port 2's bit for the strobe.
STROBE_BIT = 4

;; Port 2's bit that resets the 65C816 while it is an output of 0.
RESET_LINE = 5

;; Port 2's bit for the built-in keyboard's Reset key, 0 while it is down.
BUILT_IN_RESET = 6

;; Port 2's bit for the bus, 1 while nothing pulls it down.
BUS_LINE = 7

;; Port 3's bit that pulls the bus down.
BUS_PULL = 3

;; Port 3's bit for the built-in keyboard's Control key, 0 while it is down.
BUILT_IN_CONTROL = 1

;; The strobe at rest, for the values of <Port2>.
STROBE = %00010000

;; The directions of port 2 that leave the reset line alone.
PORT_2_OUTPUTS = %00011111

;; The directions of port 2 that drive the reset line.
PORT_2_RESET_OUTPUTS = %00111111

;; Port 2 with the reset line pulled down.
PORT_2_RESET = %11011111

; The GLU's registers, by the numbers that port 2 gives.

;; The key's character. Writing it sets the keyboard's strobe.
GLU_KEY = 0

;; The command or the byte that the 65C816 sent.
GLU_COMMAND = 1

;; The mouse's horizontal move. Writing it tells the 65C816 that the two are there.
GLU_MOUSE_X = 2

;; The mouse's vertical move.
GLU_MOUSE_Y = 3

;; What is still full: the bits of <GLU_MOUSE_FULL> and the others.
GLU_FLAGS = 4

;; Whether a key is down, in bit 7.
GLU_KEY_DOWN = 5

;; The modifier keys.
GLU_MODIFIERS = 6

;; A byte for the 65C816.
GLU_DATA = 7

;; In <GLU_FLAGS>, the 65C816 has not taken the mouse's move.
GLU_MOUSE_FULL = %10000000

;; In <GLU_FLAGS>, the 65C816 has sent a byte.
GLU_COMMAND_FULL = %01000000

;; In <GLU_FLAGS>, the 65C816 has not taken the last byte.
GLU_DATA_FULL = %00100000

;; In <GLU_FLAGS>, no program has taken the last key.
GLU_KEY_FULL = %00010000

; The variables.

;; The languages: the display's in the high half, whose top bit exchanges the keypad's period and comma, and the
;; keyboard's layout in the low half.
Languages = $00

;; The repeat's settings: the delay in the high half and the speed in the low one. <REPEATS> is used as a flag.
RepeatSettings = $01

;; The ticks until the key repeats, less one after the first time.
RepeatCount = $02

;; The modes, whose bits begin with <MODE_KEYBOARD_OFF>.
Modes = $03

.if ROM_VERSION = 3
;; How far a keypad's key moves the mouse, 1 to 10. <SETS_STEP> says that the next digit sets it.
MouseStep = $04

;; The mouse's settings: the delay before a keypad's key repeats in the high half, and the tracking in the low one.
MouseSettings = $05

;; What the tracking adds to a move of the mouse of 3 or more.
MouseBoost = $06

;; The highest speed of the keypad's mouse, 0 to 9.
MouseSpeed = $07

;; The acceleration of the keypad's mouse, which chooses one of <MouseIntervals>.
MouseAcceleration = $08

;; What the last key has done: <FAST_REPEAT> and <KEY_SENT>.
KeyFlags = $09

;; The status byte for the 65C816, whose bits begin with <STATUS_REQUEST>.
StatusByte = $0A

;; Which keys and buttons are held: the bits begin with <FIRST_BUTTON>.
Held = $0B

;; The bus's modifier keys, in the bits of <GLU_MODIFIERS>.
BusModifiers = $0C

;; The bus's modifier keys but Caps Lock, for the sticky keys.
ModifiersNow = $0D

;; <ModifiersNow> as it was at the last look, or 0 after a change of another key than Shift with the sticky keys off.
ModifiersBefore = $0E

;; How often Shift (the low half) and Control (the high half) have gone down or up.
ShiftControlCounts = $0F

;; How often Option (the low half) and Command (the high half) have gone down or up.
OptionCommandCounts = $10

;; The sticky keys that are down: until the next key in the low half, and locked in the high one. Each half has Shift,
;; Control, Option and Command from the lowest bit.
StickyModifiers = $11

;; What the program is doing: the bits begin with <FIRST_LOCK>.
ProgramState = $12

;; More of the sticky keys and the keypad's mouse: the bits begin with <SHIFT_USED>.
ProgramState2 = $13

;; The last character.
LastCharacter = $14

;; The modifier keys with it, and <NO_REPEAT>.
LastModifiers = $15

;; Where the next key goes in the queue, with <QUEUE_FULL>. The queue is filled downward.
QueueTail = $16

;; The key of the queue that goes to the 65C816 next.
QueueHead = $17

;; The queue's modifier keys.
QueueModifiers = $18

;; The queue's characters.
QueueCharacters = $28

;; The code of the last key that went down on the bus. <KEY_UP> says that it is up.
LastCode = $38

;; <SENDS_DATA>, a flag for <SendBusCommand>.
BusFlags = $39

;; The bytes for or from the bus, the last one first.
BusData = $3A

;; The second byte that came.
SecondByte = $40

;; The first byte that came.
FirstByte = $41

;; Copies of <SecondByte>, which nothing uses, and of <FirstByte>, for the 65C816.
ByteCopies = $42

;; The bus's addresses: the mouse's in the high half and the keyboard's in the low one.
Addresses = $44

;; The keyboard's layout while a character is looked up.
Layout = $45

;; The key's place among <KeyClasses>.
KeyPlace = $46

;; An address: of <LayoutCharacters> with a key's number, or of the memory that the 65C816 reads.
Pointer = $46

;; The character that was found.
Character = $47

;; The modifier keys that go with it, in the bits of <GLU_MODIFIERS>.
Modifiers = $48

;; The ticks between two moves of the keypad's mouse, less one.
MouseInterval = $49

;; The keys that pulse port 1's <PULSE_2> and <PULSE_1> with Shift and Command, by their number in <PulseKeys>.
PulseSettings = $4B

;; What the 65C816 has turned off, and <FLUSH_KEY>: the bits begin with that one.
Disabled = $4D

;; The byte of <BusData> that is being sent.
ByteNumber = $4E

.else
;; The built-in keyboard's keys that had changed at the last look, by place.
PendingKeys = $04

;; The numbers of <NewKeys> in bits 0-1 and of <PendingKeys> in bits 2-3, with <FAST_REPEAT> and <KEY_SENT>.
KeyFlags = $07

;; The status byte for the 65C816, whose bits begin with <STATUS_REQUEST>.
StatusByte = $08

;; What the program is doing: the bits begin with <HAS_RESPONSE>.
ProgramState = $09

;; Which keys are held: the bits begin with <RESET_IN_REGISTER>.
Held = $0A

;; How many of the bus's modifier keys are down, by <ModifierSteps>: Control in bit 0, Caps Lock in bit 1, and up to
;; three each of Shift, Option and Command in two bits.
BusModifiers = $0B

;; The bus's addresses: the mouse's in the high half and the keyboard's in the low one.
Addresses = $0C

;; The last character.
LastCharacter = $0D

;; The modifier keys with it, and <NO_REPEAT>.
LastModifiers = $0E

;; Where the next key goes in the queue, with <QUEUE_FULL>. The queue is filled downward.
QueueTail = $0F

;; The key of the queue that goes to the 65C816 next.
QueueHead = $10

;; The queue's modifier keys.
QueueModifiers = $11

;; The queue's characters.
QueueCharacters = $21

;; The built-in keyboard's ten columns, a 0 for each key that is down.
KeyMatrix = $31

;; The code of the last key that went down on the bus. <KEY_UP> says that it is up.
LastCode = $3B

;; <SENDS_DATA>, a flag for <SendBusCommand>.
BusFlags = $3C

;; The bytes for or from the bus, the last one first.
BusData = $3D

;; The second byte that came.
SecondByte = $43

;; The first byte that came.
FirstByte = $44

;; Copies of <SecondByte>, which nothing uses, and of <FirstByte>, for the 65C816.
ByteCopies = $45

;; The keys of a column that have changed.
ChangedKeys = $47

;; The keyboard's layout while a character is looked up.
Layout = $47

;; The built-in keyboard's column.
Column = $48

;; The built-in keyboard's keys that have changed at this look, by place.
NewKeys = $49

;; An address: of <LayoutCharacters> with a key's number, or of the memory that the 65C816 reads.
Pointer = $49

;; The byte of <BusData> that is being sent.
ByteNumber = $4B

;; The key's place among <KeyClasses>. In <Tick>, <WENT_UP> says that it went up.
KeyPlace = $4C

;; The character that was found.
Character = $4D

;; The modifier keys that go with it, in the bits of <GLU_MODIFIERS>.
Modifiers = $4E
.endif

;; A byte for the moment.
Scratch = $4F

;; What went wrong on the bus: the bits begin with <ERROR_LONG_DATA>.
BusErrors = $50

.if ROM_VERSION = 3
;; <STACK_TOP>, as <StartProgram> left it, to see whether the memory is whole.
StackMark = $52
.endif

; The bits of the modes.

;; The keyboard is not asked.
MODE_KEYBOARD_OFF = 0

;; The mouse is not asked.
MODE_MOUSE_OFF = 1

;; Control speeds up the space bar's repeat and Delete's, not the arrows' alone.
MODE_FAST_SPACE = 2

;; Control makes the repeat four times as fast, not twice.
MODE_FOUR_TIMES = 3

;; The keys wait in the queue while a program has not taken the last one.
MODE_BUFFER = 4

;; The keys around the space bar are those of the IIe.
MODE_IIE_LAYOUT = 5

;; Shift gives small letters while Caps Lock is down.
MODE_SHIFT_CAPS = 6

;; Reset works without Control.
MODE_RESET_ALONE = 7

; The bits of the modifier keys, in <Modifiers> and in the queue.

;; Shift.
SHIFT_KEY = 0

;; Control.
CONTROL_KEY = 1

;; Caps Lock.
CAPS_LOCK_KEY = 2

;; The character is a repeated one.
KEY_REPEATED = 3

;; The key is on the keypad.
KEYPAD_KEY = 4

;; The modifier keys have changed since the last key.
MODIFIERS_CHANGED = 5

;; Option.
OPTION_KEY = 6

;; Command, or Open Apple.
COMMAND_KEY = 7

;; The bus's Control key, in <BusModifiers>.
.if ROM_VERSION = 3
BUS_CONTROL = CONTROL_KEY
.else
BUS_CONTROL = 0
.endif

;; In <LastModifiers>, the key does not repeat: the same bit as <KEY_REPEATED>.
NO_REPEAT = 3

; The bits of the status byte. Bits 0-2 are how many bytes follow, less one, or 0 for none.

;; A device of the bus asks for service.
STATUS_REQUEST = 3

;; Control, Command and Delete flush the queue.
STATUS_FLUSH = 4

;; Control, Command and Escape ask for the desk accessories.
STATUS_DESK_MANAGER = 5

;; With <STATUS_FLUSH>, the 65C816 has to forget the last key as well. Alone, the program has lost its way.
STATUS_ABORT = 6

;; The byte answers a command.
STATUS_RESPONSE = 7

;; The status byte of a program that has lost its way.
STATUS_ABORTED = %01000000

; The bits of <ProgramState>.

.if ROM_VERSION = 3
;; The keypad holds the first button down.
FIRST_LOCK = 0

;; The keypad holds the second button down.
SECOND_LOCK = 1

;; The keypad moves the mouse.
MOUSE_KEYS = 3

;; The sticky keys are on.
STICKY_KEYS = 4
.endif

;; An answer waits for the 65C816.
HAS_RESPONSE = 5

;; The mouse has been asked, and the keyboard is next.
ASKS_KEYBOARD = 6

;; The bus's turn is over, and the 65C816's is next.
SERVES_COMMANDS = 7

; The bits of <Held>.

.if ROM_VERSION = 3
;; The mouse's first button is down.
FIRST_BUTTON = 0

;; The mouse's second button is down.
SECOND_BUTTON = 1
.endif

;; Reset is down, by the keyboard's register 2.
RESET_IN_REGISTER = 2

;; Reset is down, by its codes.
RESET_DOWN = 3

.if ROM_VERSION = 3
;; Nothing sets this bit.
UNUSED_HELD = 4

;; The last key is one of the keypad's mouse.
MOUSE_KEY_DOWN = 5

; The bits of <ProgramState2>.

;; Shift has done its work for a key while it is locked.
SHIFT_USED = 1

;; The keypad's mouse moves 3 at a time, as fast as it can.
MOVES_3 = 2

;; The keypad's mouse moves 2 at a time.
MOVES_2 = 3

;; The next <DoCommand::Sync> turns the sticky keys off.
STICKY_KEYS_END = 7

; The bits of <Disabled>.

;; Delete's code comes again with the sticky keys' Command and Control.
FLUSH_KEY = 5

;; Port 1's <PULSE_1> is not pulsed.
NO_PULSE_1 = 6

;; Port 1's <PULSE_2> is not pulsed.
NO_PULSE_2 = 7

; The bits of port 1. No document says what the pins are for, and the logic board leaves them alone.

;; An input that pulses <PULSE_1> while it is 0.
PULSE_INPUT_1 = 1

;; An input that pulses <PULSE_2> while it is 0.
PULSE_INPUT_2 = 2

;; An output that a command sets or clears, and a reset clears.
SETTING_OUTPUT = 3

;; An output that goes to 0 for a moment.
PULSE_1 = 4

;; An output that goes to 0 for a moment.
PULSE_2 = 5

;; An output that a command pulses.
PULSE_3 = 6

;; In <MouseStep>, the next digit is the step.
SETS_STEP = 7
.else
;; The last key that went down was the built-in keyboard's.
BUILT_IN_KEY_DOWN = 4

;; In <KeyPlace>, the key went up.
WENT_UP = 7
.endif

; The bits of <KeyFlags>.

;; The last repeat was Control's faster one.
FAST_REPEAT = 5

;; A key has just gone to the 65C816, which learns only at a later tick that it is up.
KEY_SENT = 6

; The bits of <RepeatSettings>.

;; The delay's bit for no repeat.
REPEAT_OFF = 6

;; The delay is over, and the key repeats.
REPEATS = 7

;; In <QueueTail>, the queue is full.
QUEUE_FULL = 7

;; In <LastCode>, the key is up.
KEY_UP = 7

;; In <BusFlags>, the bytes of <BusData> are being sent, not a command.
SENDS_DATA = 6

; The bits of <BusErrors>.

;; More than eight bytes came.
ERROR_LONG_DATA = 2

;; A bit had no end, or the bytes were not whole.
ERROR_LONG_BIT = 3

;; The first bit was not one.
ERROR_START = 4

;; The line was down when nothing pulled it.
ERROR_LINE_LOW = 5

;; A request for service did not end.
ERROR_LONG_REQUEST = 6

;; The line stayed down after the command.
ERROR_LINE_STUCK = 7

; The bus's commands, for a value whose high half is the device's address.

;; Flushes a device.
BUS_FLUSH = %0001

;; Has a device send a register, whose number is in bits 0-1.
BUS_TALK = %1100

;; The keyboard's register 2: the modifier keys, and the lights in bits 0-2.
KEYBOARD_REGISTER_2 = 2

;; In the first byte of the keyboard's register 2, Reset. A key's bit is 0 while it is down.
REGISTER_2_RESET = %00010000

;; In the first byte of the keyboard's register 2, Control.
REGISTER_2_CONTROL = %00001000

;; In the first byte of the keyboard's register 2, Delete, Control and Command: the keys that flush the queue.
REGISTER_2_FLUSH = %01001001

; The keys' places among <KeyClasses> that the code knows.

;; Escape's place.
PLACE_ESCAPE = $00

;; Delete's place.
PLACE_DELETE = $37

;; Delete's code on the bus.
CODE_DELETE = $33

;; Backslash's code.
CODE_BACKSLASH = $2A

;; The grave accent's code.
CODE_GRAVE = $32

;; Command's code.
CODE_COMMAND = $37

;; Option's code.
CODE_OPTION = $3A

.if ROM_VERSION = 3
;; The keypad's minus.
CODE_KEYPAD_MINUS = $4E

;; The keypad's 5.
CODE_KEYPAD_5 = $57

;; The bus's command that has a device listen to register 2, for an address in the low half.
LISTEN_REGISTER_2 = %10100000
.endif

;; The character that Control, Command and Escape put in the queue: Escape with the top bit set.
DESK_MANAGER_CHARACTER = $9B

;; The queue's size less one, the first place that is filled.
QUEUE_LAST = 15
