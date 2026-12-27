; retrocore: style=strict

;; The constants that the firmware's modules share.

; Sizes that depend on the model.

.if MODEL = 464

;; The bytes of the high kernel, which are copied to <HIGH_KERNEL>.
HIGH_KERNEL_SIZE = $1E9
;; The bytes that the kernel clears at the start, from <KERNEL_VARIABLES> on.
KERNEL_VARIABLES_SIZE = $C0
;; The upper ROMs that are looked for: numbers 0 to 7.
ROM_COUNT = 8
;; The entries of the firmware jump block that turn the upper ROM off.
LOW_JUMP_COUNT = 191
;; The entries after them, which leave the upper ROM as it is.
FIRM_JUMP_COUNT = 48
;; The bytes that a text stream keeps while another one is selected.
STREAM_STATE_SIZE = 15
;; The bytes that are cleared from <FIRMWARE_VARIABLES> on.
FIRMWARE_VARIABLES_SIZE = $800

.else

;; The bytes of the high kernel, which are copied to <HIGH_KERNEL>.
HIGH_KERNEL_SIZE = $1E4
;; The upper ROMs that are looked for: numbers 0 to 15.
ROM_COUNT = 16
;; The entries after <LOW_JUMP_COUNT>, which leave the upper ROM as it is.
FIRM_JUMP_COUNT = 32
;; The bytes that a text stream keeps while another one is selected.
STREAM_STATE_SIZE = 14

.endif

.if MODEL = 664

;; The bytes that the kernel clears at the start, from <KERNEL_VARIABLES> on.
KERNEL_VARIABLES_SIZE = $CC
;; The bytes that are cleared from <FIRMWARE_VARIABLES> on.
FIRMWARE_VARIABLES_SIZE = $7F9
;; The entries of the firmware jump block that turn the upper ROM off.
LOW_JUMP_COUNT = 202

.elseif MODEL = 6128

;; The bytes that the kernel clears at the start, from <KERNEL_VARIABLES> on.
KERNEL_VARIABLES_SIZE = $CD
;; The bytes that are cleared from <FIRMWARE_VARIABLES> on.
FIRMWARE_VARIABLES_SIZE = $7FA
;; The entries of the firmware jump block that turn the upper ROM off.
LOW_JUMP_COUNT = 203

.endif

; The hardware.

;; The addresses of the ports. A device answers when one bit of the high byte is 0.
.scope Port

;; The gate array, which gets a command in the high bits of the byte: <GateArray>.
GATE_ARRAY = $7F00
;; The video chip's register number. Its registers are written at $BD00.
CRTC_SELECT = $BC00
;; The number of the upper ROM.
ROM_SELECT = $DF00
;; The printer's data in bits 0 to 6, and <Printer::STROBE>.
PRINTER = $EF00
;; The 8255's port A, which leads to the sound chip and through it to the keyboard.
PPI_A = $F400
;; The 8255's port B: the tape, the printer's state, the links on the board and the frame flyback.
PPI_B = $F500
;; The 8255's port C: the keyboard's row, the recorder and the sound chip's control lines.
PPI_C = $F600
;; The 8255's control register.
PPI_CONTROL = $F700
;; Resets the devices on the expansion port with $FF.
PERIPHERAL_RESET = $F800
;; The disk drives' motors.
DISK_MOTOR = $FA7E

.endscope

;; The commands of the gate array, at <Port::GATE_ARRAY>.
.scope GateArray

;; Chooses the color register for the border, instead of an ink's.
BORDER = $10
;; Sets the color of the chosen register, in bits 0 to 4.
COLOR = $40
;; Sets the screen's mode in bits 0 and 1, and the ROMs.
MODE_AND_ROMS = $80
;; The mode's bits.
MODE_MASK = %11
;; Turns the upper ROM off, with <MODE_AND_ROMS>.
UPPER_ROM_OFF = %1000
;; Turns both ROMs off, with <MODE_AND_ROMS>.
BOTH_ROMS_OFF = %1100
;; Chooses the RAM's banks on the 6128, in bits 0 to 2.
BANKS = $C0

.endscope

;; The bit of a <GateArray::MODE_AND_ROMS> command that turns the lower ROM off.
LOWER_ROM_BIT = 2
;; The bit of a <GateArray::MODE_AND_ROMS> command that turns the upper ROM off.
UPPER_ROM_BIT = 3
;; The color's bits in a <GateArray::COLOR> command.
COLOR_MASK = %11111

;; The bits of the 8255 and its control words.
.scope Ppi

;; The control word for port A as an output.
PORT_A_OUT = $82
;; The control word for port A as an input.
PORT_A_IN = $92
;; The link in port B that chooses 50 Hz.
LINK_50_HZ = $10
;; The links in port B that choose the maker's name.
LINKS_MAKER = %1110
;; The recorder's motor in port C.
MOTOR = $10
;; The motor and the signal for the tape in port C.
MOTOR_AND_WRITE = $30
;; The sound chip's lines in port C: read the chosen register.
PSG_READ = $40
;; The sound chip's lines in port C: write the chosen register.
PSG_WRITE = $80
;; The sound chip's lines in port C: choose a register.
PSG_SELECT = $C0
;; The control word that clears bit 4 of port C, the motor.
CLEAR_BIT_4 = 4<<1
;; The control word that clears bit 5 of port C, the signal for the tape.
TAPE_LOW = 5<<1
;; The control word that sets bit 5 of port C, the signal for the tape.
TAPE_HIGH = 5<<1|1

.endscope

;; The printer's port.
.scope Printer

;; Tells the printer that a character is there. The hardware inverts it.
STROBE = $80

.endscope

;; The signal from the tape in <Port::PPI_B>.
TAPE_INPUT = $80
;; The inks.
INKS = 16
;; The video chip's registers that are set.
CRTC_REGISTERS = 16
;; The video chip's register for the high part of the screen's start.
CRTC_START_HIGH = 12
;; The sound chip's register for the noise's period.
PSG_NOISE = 6
;; The sound chip's register that turns tones and noise on, with 0 for on.
PSG_MIXER = 7
;; The sound chip's register for channel A's amplitude. Those for B and C follow.
PSG_AMPLITUDE_A = 8
;; The sound chip's register for the low half of its envelope's period.
PSG_ENVELOPE = 11
;; The sound chip's register for its envelope's shape.
PSG_SHAPE = 13
;; The sound chip's port, which reads the keyboard.
PSG_PORT_A = 14
;; The amplitude that takes the sound chip's envelope.
PSG_USE_ENVELOPE = $10

; Memory.

;; The restarts, which are copied to the RAM.
RESTARTS_SIZE = $40
;; The first byte for programs.
MEMORY_START = $0040
;; The last byte for programs, before the ROMs take some for themselves.
MEMORY_TOP = $ABFF
;; The firmware's variables, all of which are cleared at the start of a program.
FIRMWARE_VARIABLES = $B100
;; Where the high kernel is in the RAM. Its jump block starts it.
HIGH_KERNEL = $B900
;; The firmware jump block, with three bytes for each entry.
JUMP_BLOCK = $BB00
;; Where the stack starts, below the screen.
STACK_TOP = $C000
;; Where the screen is at the start.
SCREEN_START = $C000
;; The bytes of the screen.
SCREEN_SIZE = $4000
;; The code of `JP`.
JP_OPCODE = $C3

; Upper ROMs.

;; An upper ROM's first byte: 0 for one that a program starts in, 1 for one that adds commands, 2 for a further part of
;; the one before; $80 for the one on the board.
ROM_KIND = $C000
;; The address of an upper ROM's command names.
ROM_COMMANDS = $C004
;; An upper ROM's first entry: its jump block follows the names' address.
ROM_ENTRY = $C006
;; The numbers from this on choose the state of the ROMs instead of an upper ROM: both on, only the upper, only the
;; lower, and none.
ROMS_UPPER_LOWER = $FC
;; The characters of a command's name.
COMMAND_NAME_SIZE = 16

; Events.

;; An event block.
.struct Event
    CHAIN .word                             ;; The next one in a queue.
    ;; The kicks that wait. A negative number disarms the event: <DISARMED>.
    COUNT .byte
    ;; The class: <CLASS_ASYNCHRONOUS>, <CLASS_EXPRESS> and <CLASS_NEAR>, and the priority in bits 1 to 4.
    CLASS .byte
    ROUTINE .word                           ;; The routine.
    ROM .byte                               ;; The ROM that the routine is in, unless it is <CLASS_NEAR>.
.endstruct

;; A block of an event that is kicked after a number of fiftieths of a second.
.struct Ticker
    CHAIN .word                             ;; The next one.
    COUNT .word                             ;; The ticks until the next kick, or 0 if it is off.
    RECHARGE .word                          ;; The count after a kick, or 0 for only one kick.
    EVENT .tag Event                        ;; The event.
.endstruct

;; An event's class: its routine is in the lower ROM or the RAM in the middle.
CLASS_NEAR = $01
;; An event's class: it goes before all that have only a priority.
CLASS_EXPRESS = $40
;; An event's class: it runs from the interrupt, and not when the program looks for it.
CLASS_ASYNCHRONOUS = $80
;; The count of an event that is disarmed.
DISARMED = $C0
;; The bit of <Kernel::InterruptFlags> that says that the tickers are to be counted.
TICKER_DUE = 0
;; The bit of <Kernel::CurrentPriority> that keeps the normal synchronous events waiting.
EVENTS_DISABLED = 5
;; The bit of <Kernel::InterruptFlags> that says that asynchronous events wait.
EVENTS_PENDING = 6
;; The bit of <Kernel::InterruptFlags> that says that asynchronous events run.
EVENTS_RUNNING = 7
;; The interrupts in a fiftieth of a second.
INTERRUPTS_PER_TICK = 6

; The screen and text.

;; The last row of characters.
LAST_ROW = 24
;; The lines of dots.
SCREEN_LINES = 200
;; The points across the screen, by the numbers that programs use.
SCREEN_WIDTH = 640
;; The lines of a character.
CHARACTER_LINES = 8
;; The bytes of the pixels' masks: one for each pixel in a byte of mode 2.
MODE_MASKS = 8
;; The text streams.
STREAMS = 8
;; The bit of a stream's flags for a cursor that the program has switched off.
CURSOR_DISABLED = $01
;; The bit of a stream's flags for a cursor that is off while the firmware doesn't wait for a key.
CURSOR_OFF = $02
;; The bit of a stream's flags for a display that is off.
DISPLAY_OFF = $80
;; A character with all dots set, which is recognized as an inverted space.
SOLID_BLOCK = $8F
;; The copyright sign.
CHARACTER_COPYRIGHT = $A4
;; The control codes, from 0 on.
CONTROL_CODES = 32
;; The most characters of a control code with its parameters.
CONTROL_BUFFER_SIZE = 10
;; The number of parameters in a control code's byte in <Text::FirstControls>.
CONTROL_PARAMETERS = $0F
;; The bit of a control code's byte for one that does nothing while the display is off.
NEEDS_DISPLAY = $80
;; What the printer's translation gives for a character that isn't printed.
NOT_PRINTED = $FF
;; The characters that the printer's table has space for.
PRINTER_TRANSLATIONS = 20
;; Marks the end of the list of places that a fill comes back to.
FILL_END = 1
;; The bytes of a place that a fill comes back to.
FILL_ENTRY_SIZE = 7

; The keyboard.

;; The rows of keys.
KEY_ROWS = 10
;; The keys, and the bytes of a table for them.
KEYS = 80
;; The bytes of <Keyboard::FirstKeys>: three tables, and a bit for each key that repeats.
FIRST_KEYS_SIZE = 3*KEYS+KEYS/8
;; The keys that <Keyboard::KeyBuffer> has space for.
KEY_BUFFER_ENTRIES = 20
;; The row's bits in an entry of <Keyboard::KeyBuffer>, whose bits 4 to 7 are the shift keys and others.
KEY_ROW = $0F
;; The bit for the shift key in an entry of <Keyboard::KeyBuffer>, and in <SHIFT_ROW>.
SHIFT_DOWN = $20
;; The bit for the control key in an entry of <Keyboard::KeyBuffer>, and in <SHIFT_ROW>.
CONTROL_DOWN = $80
;; The bit of the flags in the scan for a new key in the escape key's row, except TAB: it may be a break.
MAY_BREAK = 6
;; The row of the shift and the control key.
SHIFT_ROW = 2
;; The row of the second joystick.
JOYSTICK_1_ROW = 6
;; The row of the escape and the tab key.
ESCAPE_ROW = 8
;; The bit of the escape key.
ESCAPE_BIT = 2
;; The bit of the tab key.
TAB_BIT = 4
;; The row of the first joystick.
JOYSTICK_0_ROW = 9
;; The bits of a joystick.
JOYSTICK_BITS = $7F
;; The number of the escape key.
ESCAPE_KEY = ESCAPE_ROW*8+ESCAPE_BIT
;; What a table gives for a key without a character.
IGNORED_KEY = $FF
;; What a table gives for the key that locks the shift.
SHIFT_LOCK_KEY = $FE
;; What a table gives for the key that locks the capitals.
CAPS_LOCK_KEY = $FD
;; What a table gives for the escape key.
ESCAPE_TOKEN = $FC
;; What the keyboard gives for the escape key after a break.
BREAK_CHARACTER = $EF
;; What <Keyboard::ReturnedCharacter> is without a character.
NO_CHARACTER = $FF
;; The first of the characters that stand for expansion strings.
FIRST_TOKEN = $80
;; The last of the characters that stand for expansion strings.
LAST_TOKEN = $9F
;; The expansion strings.
TOKENS = LAST_TOKEN-FIRST_TOKEN+1
;; The bytes of the first expansion strings: the ten digits' and <Keyboard::FirstStrings>, and the lengths of the rest.
FIRST_STRINGS_SIZE = 49
;; The expansion strings that are empty at the start.
FIRST_TOKENS_EMPTY = 19
;; The bytes for the expansion strings at the start.
EXPANSION_BUFFER_SIZE = 152

;; What the keys give that the line editor obeys.
.scope Key

;; Deletes the character at the cursor.
CLEAR = Ascii::DLE
;; Deletes the character to the left of the cursor.
DELETE = $7F
;; Copies a character.
COPY = $E0
;; Changes between inserting and writing over.
INSERT = $E1
;; What a break leaves in the keys.
BREAK = BREAK_CHARACTER
;; The cursor key for up.
CURSOR_UP = $F0
;; The cursor key for down.
CURSOR_DOWN = $F1
;; The cursor key for left.
CURSOR_LEFT = $F2
;; The cursor key for right.
CURSOR_RIGHT = $F3
;; Moves the copy cursor up: a cursor key with shift.
COPY_UP = $F4
;; Moves the copy cursor down.
COPY_DOWN = $F5
;; Moves the copy cursor to the left.
COPY_LEFT = $F6
;; Moves the copy cursor to the right.
COPY_RIGHT = $F7
;; Goes to the start of the line: a cursor key with control.
LINE_START = $F8
;; Goes to the end of the line.
LINE_END = $F9
;; Goes to the start of the row.
ROW_START = $FA
;; Goes to the end of the row.
ROW_END = $FB

.endscope

;; The most characters of a line that is edited.
MAXIMUM_LENGTH = 255

; Sound.

;; The channels.
CHANNELS = 3
;; A bit for each channel.
ALL_CHANNELS = %111
;; The sounds that wait in a channel's queue.
QUEUE_SIZE = 4
;; What the mixer has when all is off.
MIXER_OFF = $3F
;; The interrupts in a hundredth of a second.
TICK_INTERRUPTS = 3
;; The bit of a channel's status for a sound that is held.
HELD_BIT = 3
;; A channel's status while it sounds.
SOUNDING = $10
;; The state of an envelope that pauses. Bit 0 is set when the pause is over.
PAUSED = $80
;; The bit of a volume that must be sent to the sound chip.
VOLUME_IS_NEW_BIT = 7
;; What a volume envelope's routine gives when the sound is over.
SOUND_IS_OVER = $FF
;; The bit of a tone envelope's number of sections for one that starts again at its end.
REPEATS = $80
;; The numbers of steps from this on in a tone envelope set a period.
SETS_PERIOD = $F0
;; The envelopes of each kind that a program can set, from 1 on.
ENVELOPES = 15
;; The bytes of an envelope.
ENVELOPE_SIZE = 16

;; A channel's variables.
.struct Channel
    NUMBER .byte                            ;; The channel, 0 to 2.
    BIT .byte                               ;; Its bit, which is its tone's in the mixer too.
    NOISE .byte                             ;; Its noise's bit in the mixer.
    ;; <SOUNDING>, the bit <HELD_BIT>, or the bits of the channels that it waits for; 0 if it does nothing.
    STATUS .byte
    TONE_STATE .byte                        ;; The tone envelope: 0 or <PAUSED>.
    TONE_PAUSE .byte                        ;; The hundredths of a second until its next step.
    AMPLITUDE_PAUSE .byte                   ;; The hundredths of a second until the volume's next step.
    AMPLITUDE_STATE .byte                   ;; The volume envelope: 0 or <PAUSED>.
    DURATION .word                          ;; What is left of the sound, as in its block.
    ENVELOPE .word                          ;; The volume envelope's address.
    SECTIONS .byte                          ;; Its sections that are left.
    POSITION .word                          ;; The address of the size in its present section.
    AMPLITUDE .byte                         ;; The volume now.
    STEPS .byte                             ;; The steps that are left in the section.
    TONE_ENVELOPE .word                     ;; The tone envelope's address.
    TONE_SECTIONS .byte                     ;; Its sections that are left.
    TONE_POSITION .word                     ;; The address of the size in its present section.
    PERIOD .word                            ;; The tone's period now.
    TONE_STEPS .byte                        ;; The steps that are left in the section.
    NEXT_SOUND .byte                        ;; The queue's place of the sound that starts next.
    SOUNDS .byte                            ;; The sounds in the queue, without the one that sounds.
    NEXT_FREE .byte                         ;; The queue's place for the next sound.
    FREE .byte                              ;; The free places in the queue.
    EVENT .word                             ;; The event to kick when a place is free, or 0 in the high byte.
    QUEUE .res QUEUE_SIZE*8                 ;; The queue, with eight bytes for a sound.
.endstruct

;; The bytes of a channel's variables.
CHANNEL_SIZE = .sizeof(Channel)

; The cassette.

;; The most bytes of a block.
BLOCK_SIZE = 2048
;; The bytes of a block's header.
HEADER_SIZE = 64
;; The characters of a file's name.
NAME_SIZE = 16
;; The byte before a header.
HEADER_SYNC = $2C
;; The byte before data.
DATA_SYNC = $16
;; The type of a file of text.
ASCII_FILE = $16
;; The one bits of a leader.
LEADER_BITS = 2049
;; The one bits after a record, and one more: <Cassette::WriteBit> writes a bit when it gets the next one.
TRAILER_BITS = 33

;; The variables of an open file: the state and the buffer, and the header that is on the tape.
.struct File
    STATE .byte                             ;; 0 or <FILE_OPENED> and so on.
    BUFFER .word                            ;; The address of the buffer.
    LOCATION .word                          ;; The address in the buffer.
    NAME .res NAME_SIZE                     ;; The name, with zeros after it. The header starts here.
    BLOCK .byte                             ;; The block's number, from 1 on.
    LAST .byte                              ;; Not 0 for the last block.
    TYPE .byte                              ;; The type.
    LENGTH .word                            ;; The bytes of data in the block.
    ADDRESS .word                           ;; Where the data was.
    FIRST .byte                             ;; Not 0 for the first block.
    TOTAL .word                             ;; The bytes of the whole file.
    ENTRY .word                             ;; Where the program starts.
.endstruct

;; The state of a file that is open and wasn't used yet.
FILE_OPENED = 1

.if MODEL = 464

;; The state of a file that is read or written by characters.
FILE_CHARACTERS = 2
;; The state of a file that is read or written as a whole.
FILE_DIRECT = 3
;; The state of a file whose reading or writing the escape key ended.
FILE_FAILED = 4
;; The state of the input while the catalog is made.
FILE_CATALOG = 5

.else

;; The state of a file that is read or written as a whole.
FILE_DIRECT = 2
;; The state of a file whose reading or writing the escape key ended.
FILE_FAILED = 3
;; The state of the input while the catalog is made.
FILE_CATALOG = 4
;; The state of a file that is read or written by characters.
FILE_CHARACTERS = 5

.endif

;; The file for reading uses the recorder.
USES_INPUT = 1
;; The file for writing uses the recorder.
USES_OUTPUT = 2

;; An error: a bit came too late to be read, or was to be written too late.
LATE_ERROR = 1
;; An error: the checksum is wrong.
CHECKSUM_ERROR = 2
;; An error: the tape has something else than the memory.
DIFFERENT_ERROR = 3
;; An error: a block has more than <BLOCK_SIZE> bytes.
TOO_LONG_ERROR = 4
;; An error: the file isn't open, or is used in another way.
NOT_OPEN_ERROR = $0E
;; An error: the file has no more characters.
END_OF_FILE_ERROR = $0F

;; The number in <Cassette::Messages> of `Press PLAY then any key:`.
PRESS_PLAY_MESSAGE = 3
;; The number of the message `Press REC and PLAY then any key:`.
PRESS_REC_MESSAGE = 4
;; The number of the message `Read error `, which gets a letter.
READ_ERROR_MESSAGE = 5
;; The number of the message `Write error `, which gets a letter.
WRITE_ERROR_MESSAGE = 6
;; The number of the message `Rewind tape`.
REWIND_MESSAGE = 7
;; The number of the message `Found `.
FOUND_MESSAGE = 8
;; The number of the message `Loading `.
LOADING_MESSAGE = 9
;; The number of the message `Saving `.
SAVING_MESSAGE = 10
;; The number of the empty message.
EMPTY_MESSAGE = 11
;; The number of the message `Ok`.
OK_MESSAGE = 12
;; The number of the message `block `.
BLOCK_MESSAGE = 13
;; The number of the message `Unnamed file `.
UNNAMED_MESSAGE = 14

; Arithmetic.

;; A real number.
.struct Real
    ;; The mantissa's lower three bytes, low byte first.
    MANTISSA .res 3
    ;; The mantissa's highest byte, with the sign in place of its highest bit.
    SIGN .byte
    EXPONENT .byte                          ;; The exponent of 2, plus <REAL_BIAS>; 0 for the number 0.
.endstruct

;; What is added to the exponent of a real number.
REAL_BIAS = $80
;; What the random numbers are multiplied with, and what is added to them then.
RANDOM_FACTOR = $6C078965
;; Where the random numbers start: the halves of <RANDOM_FACTOR> the other way round.
FIRST_SEED = $89656C07
