; retrocore: style=strict

; What the parts of the FM unit's ROM share: the ports, constants, data layouts and variables.

; Ports of the computer.

;; Video RAM's bytes, one after the other from the address set.
VdpData = $98
;; The video chip's registers and the address in video RAM when written, and its status when read.
VdpControl = $99
;; The printer's strobe in bit 0 when written, and its busy line in bit 1 when read.
PrinterStrobe = $90
;; The character for the printer.
PrinterData = $91
;; The primary slot of each 16K page, two bits each, page 0's the lowest.
SlotSelect = $A8
;; The keys of the row chosen, 0 for each that is down.
KeyboardColumns = $A9
;; The keyboard's row in bits 0 to 3, and four outputs that stay as they are.
KeyboardRow = $AA

; Ports of Yamaha's data cartridge, the UDC-01.

;; The low byte of the address.
CartridgeAddress = $B0
;; The high byte of the address, and the cartridge's control lines.
CartridgeControl = $B1
;; The byte read or written, or the number of the bank.
CartridgeData = $B2
;; Whether the data port reads or writes.
CartridgeMode = $B3

; Variables, hooks and routines of the BIOS and BASIC.

;; Reads a byte in the slots A selects.
;; Also: RDPRIM (MSXTDB)
ReadPrimary = $F380
;; Writes E in the slots A selects.
;; Also: WRPRIM (MSXTDB)
WritePrimary = $F385
;; Calls the routine at IX in the slots A selects.
;; Also: CLPRIM (MSXTDB)
CallPrimary = $F38C
;; A bit for each voice that `PLAY` is playing.
;; Also: MUSICF (MSXTDB)
MusicPlaying = $FB3F
;; The first address above the memory BASIC may use.
;; Also: HIMEM (MSXTDB)
HighMemory = $FC4A
;; Whether `BLOAD` runs what it loads.
;; Also: RUNBNF (MSXTDB)
BinaryRun = $FCBE
;; The entry address of `BLOAD` and `BSAVE`.
;; Also: SAVENT (MSXTDB)
SaveEntry = $FCBF
;; The word before <ExpandedSlots>, whose first byte is the slot of BASIC's ROM: a call of <CallSlotEntry> takes the
;; slot in a register pair's high byte.
SlotOfBasic = $FCC0
;; For each primary slot, $80 if it is expanded.
;; Also: EXPTBL (MSXTDB)
ExpandedSlots = $FCC1
;; For each expanded slot, what its secondary slot register holds.
;; Also: SLTTBL (MSXTDB)
SecondarySlots = $FCC5
;; The name of the statement that `CALL` looks for.
;; Also: PROCNM (MSXTDB)
StatementName = $FD89
;; Called at the start of every interrupt.
;; Also: H_KEYI (MSXTDB)
HookInterrupt = $FD9A
;; Called in every interrupt of the video chip.
;; Also: H_TIMI (MSXTDB)
HookTimer = $FD9F
;; Called by the BIOS's entry for disk sectors. A disk interface puts a call there.
;; Also: H_PHYD (MSXTDB)
HookDiskSectors = $FFA7
;; Called by every error.
;; Also: H_ERRO (MSXTDB)
HookError = $FFB1
;; Called by `PLAY`.
;; Also: H_PLAY (MSXTDB)
HookPlayStatement = $FFC5
;; An expanded slot's secondary slot register, which reads back inverted.
SecondarySlotRegister = $FFFF

; Entries of the BIOS, for the calls while BASIC's ROM is in page 0.

;; Starts the cassette and finds a header.
;; Also: TAPION (MSX2TH)
StartTapeRead = $00E1
;; Reads a byte from the cassette.
;; Also: TAPIN (MSX2TH)
ReadTape = $00E4
;; Stops the cassette after reading.
;; Also: TAPIOF (MSX2TH)
StopTapeRead = $00E7
;; Starts the cassette and writes a header, a long one if A is not 0.
;; Also: TAPOON (MSX2TH)
StartTapeWrite = $00EA
;; Writes a byte to the cassette.
;; Also: TAPOUT (MSX2TH)
WriteTape = $00ED
;; Stops the cassette after writing.
;; Also: TAPOOF (MSX2TH)
StopTapeWrite = $00F0

;; The registers of the sound chip, a YM2151. Those from <Sound::CONNECTION> to <Sound::SENSITIVITY> have one for each
;; channel, and those from <Sound::DETUNE> on one for each channel of the first operator, then of the third, the second
;; and the fourth.
.enum Sound
    ;; The chip's test register, whose bit 1 holds the low frequency oscillator at its start.
    TEST = 1
    ;; Turns the operators in bits 3 to 6 of the channel in bits 0 to 2 on or off.
    KEY = 8
    NOISE = $0F                     ;; The noise, on with bit 7, and its frequency.
    CLOCK_A = $10                   ;; The high eight bits of clock A's time.
    CLOCK_A_LOW = $11               ;; Its low two bits.
    CLOCK_B = $12                   ;; Clock B's time.
    TIMERS = $14                    ;; Starts the clocks, lets them interrupt and clears their interrupts.
    LFO_RATE = $18                  ;; The low frequency oscillator's frequency.
    LFO_DEPTH = $19                 ;; Its depth: of the tremolo with bit 7 clear, of the vibrato with bit 7 set.
    LFO_WAVE = $1B                  ;; Its waveform, and the chip's two free outputs.
    CONNECTION = $20                ;; The outputs, the feedback and how the operators connect.
    KEY_CODE = $28                  ;; The octave and the note.
    KEY_FRACTION = $30              ;; The fraction of a semitone in bits 2 to 7.
    SENSITIVITY = $38               ;; How much the oscillator changes the channel.
    DETUNE = $40                    ;; The fine detune and the multiple of the pitch.
    LEVEL = $60                     ;; The attenuation in steps of 0.75 dB.
    ATTACK = $80                    ;; The rate scaling and the attack rate.
    DECAY_1 = $A0                   ;; The tremolo's enable and the first decay rate.
    DECAY_2 = $C0                   ;; The coarse detune and the second decay rate.
    RELEASE = $E0                   ;; The sustain level and the release rate.
.endenum

; The values for the sound chip.

;; The bit of <Sound::TEST> that holds the low frequency oscillator at its start.
SOUND_LFO_RESET = 2
;; All four operators, for <Sound::KEY>.
SOUND_ALL_ON = $78
;; The first two operators for <Sound::KEY>, which make one sound of the percussion.
SOUND_FIRST_PAIR = $18
;; The other two.
SOUND_SECOND_PAIR = $60
;; The bits of <Sound::TIMERS> that start clocks A and B.
TIMERS_START = 3
;; The bits of <Sound::TIMERS> that clear their interrupts.
TIMERS_CLEAR = $30
;; The two clocks' interrupt bits, once they are moved to bits 0 and 1.
CLOCKS_ON = 3

; MIDI messages.

;; The status byte for a key that comes up.
MIDI_NOTE_OFF = $80
;; The status byte for a key that goes down.
MIDI_NOTE_ON = $90
;; The status byte for a controller's change.
MIDI_CONTROL = $B0
;; The controller that is the sustain pedal.
MIDI_SUSTAIN = $40
;; The controller that stops all notes.
MIDI_ALL_OFF = $7B
;; The status byte for a choice of a voice.
MIDI_PROGRAM = $C0
;; The status byte for a key's pressure.
MIDI_POLY_PRESSURE = $A0
;; The controller that is the portamento's time.
MIDI_PORTAMENTO_TIME = 5
;; The controller that is the volume.
MIDI_VOLUME = 7
;; The controller that turns the portamento on.
MIDI_PORTAMENTO = $41
;; The last of the controllers that also stop all notes.
MIDI_POLY_ON = $7F
;; The status byte of the clock, sent 24 times a quarter note.
MIDI_CLOCK = $F8
;; The status byte that starts the clock.
MIDI_START = $FA
;; The one that goes on after a stop.
MIDI_CONTINUE = $FB
;; The one that stops it.
MIDI_STOP = $FC
;; The bits of a status byte for the channel.
MIDI_CHANNEL_BITS = $0F

; The MIDI chip, a YM2148. It has no published data sheet: the meanings are from what this program does with it.

;; The bit of <MidiControl> that turns sending on.
MIDI_SEND_ON = 1
;; The bit of <MidiControl> for interrupts when a byte can be sent.
MIDI_SEND_INTERRUPT = 2
;; The bit of <MidiControl> that turns receiving on.
MIDI_RECEIVE_ON = 4
;; The bit of <MidiControl> for interrupts when a byte has come.
MIDI_RECEIVE_INTERRUPT = 8
;; The number of that bit.
MIDI_RECEIVE_INTERRUPT_BIT = 3
;; The bit of <MidiControl> that clears the errors.
MIDI_CLEAR_ERRORS = $10
;; The command <StartMidi> starts from: sending and receiving on, with interrupts for neither.
MIDI_COMMAND = $65
;; The command that resets the chip.
MIDI_RESET = $80
;; The bit of its status for a byte that has come.
MIDI_RECEIVED = 2
;; The number of that bit.
MIDI_RECEIVED_BIT = 1
;; The bit of its status for a byte that was lost.
MIDI_OVERRUN = $10
;; The bits of its status for errors.
MIDI_ERRORS = $30
;; The bit of <ReceiveStatus> for a buffer that is full.
MIDI_BUFFER_FULL = 2
;; The number of that bit.
MIDI_BUFFER_FULL_BIT = 1

; Instruments and voices.

;; How many instruments the driver has: 8 for the user, the chords, the bass, two for percussion and the speech.
INSTRUMENTS = 13
;; The accompaniment's chords.
CHORD_INSTRUMENT = 8
;; Its bass.
BASS_INSTRUMENT = 9
;; The first of its two for percussion.
DRUM_INSTRUMENT = $0A
;; The speech.
SPEECH_INSTRUMENT = $0C
;; The voice of the first percussion instrument; the second has the next.
DRUM_VOICE = $2C
;; The voice of the speech.
SPEECH_VOICE = $2E
;; The bytes of a user's voice, a <Voice> with 16 more.
USER_VOICE_SIZE = $40
;; The bytes before the user's voices.
USER_VOICES_HEADER = $20
;; The bytes of all the user's voices, with those before them.
USER_VOICES_SIZE = $0C20
;; What <Channel::KEY_DOWN> has for a note of the chords or the bass.
CHANNEL_CHORD = $C0

; The event queues and the event buffer.

;; How many queues there are: 8 for the user, and one each for the chords, the bass and the percussion.
QUEUES = 11
;; A bit for each queue.
ALL_QUEUES = $07FF
;; The chords' queue.
CHORD_QUEUE = 8
;; The bass's.
BASS_QUEUE = 9
;; The percussion's.
DRUM_QUEUE = 10
;; The bit of <EventQueue::STATUS> for a queue without events.
QUEUE_EMPTY = 1
;; The bit of <EventQueue::STATUS> to stop its notes at the next <Play>.
QUEUE_STOP = 2
;; The bytes before the events in the event buffer.
EVENT_HEADER_SIZE = $20
;; The time that ends the events.
EVENTS_END = $FFFF
;; The bit of <Midb::EVENT_STATUS> while recording or playing.
EVENTS_BUSY = 1
;; The bit of <Midb::EVENT_STATUS> while recording.
EVENTS_RECORDING = 2
;; What <TakeEvent> gives for a queue whose notes stop.
EVENT_STOP_ALL = $FF
;; The bit of an event's key for a key that goes down.
EVENT_KEY_DOWN = $80

; The accompaniment.

;; What <Midb::RHYTHM_STATE> has while the rhythm runs.
RHYTHM_ON = 3
;; The bits of <Midb::RHYTHM_STATE> for a rhythm that has been started.
RHYTHM_RUNS = 3
;; <Midb::RHYTHM_STATE> for a rhythm that waits for a key of the melody.
RHYTHM_ON_KEY = $41
;; <Midb::RHYTHM_STATE> for one that waits for a chord.
RHYTHM_ON_CHORD = $81
;; The bits of <Midb::RHYTHM_STATE> with a meaning.
RHYTHM_STATE_MASK = $C3
;; Its bits for a rhythm that waits.
RHYTHM_WAITS = $C0
;; The bit of <Midb::RHYTHM_PARTS> for the chords.
PART_CHORDS = 1
;; The bit for the bass.
PART_BASS = 2
;; The bit for the percussion.
PART_DRUMS = 4
;; The bit for chords in the pattern's rhythm; without it they sound until the chord changes.
PART_CHORD_RHYTHM = 8

; The music keyboard and its chords.

;; The number of the first bit that the music keyboard gives, above its highest key.
HIGHEST_KEY = $5F
;; What <ScanKeyboard> counts the chord half's bits down from: the low four bits are the key's note.
HIGHEST_CHORD_KEY = $17
;; How many bits of the chord half's rows <ScanKeyboard> looks at for the chord's note, from <HIGHEST_CHORD_KEY> down.
CHORD_KEY_BITS = $13
;; The split of the keyboard at first: middle C, in the numbers of the keys that the manual gives.
FIRST_SPLIT_KEY = $3E
;; The bit of <Midb::CHORD> for a chord that sounds.
CHORD_ON = $80
;; The number of its bit for a minor chord.
CHORD_MINOR_BIT = 4
;; The number of its bit for a seventh.
CHORD_SEVENTH_BIT = 5

; The screen of the program of `CALL MUSIC`, in the video chip's mode with a pattern for each place.

;; The bit for an address in video RAM to write.
VIDEO_WRITE = $40
;; The bit for a number of a register rather than an address.
VIDEO_REGISTER = $80
;; The bit of the video chip's register 1 that shows the screen.
VIDEO_SCREEN_ON = $40
;; The patterns in video RAM, three thirds of 256 with 8 bytes each.
VIDEO_PATTERNS = 0
;; The colors of the patterns' rows.
VIDEO_COLORS = $2000
;; The sprites' patterns.
VIDEO_SPRITES = $1800
;; The sprites' places, patterns and colors, 4 bytes each.
VIDEO_SPRITE_TABLE = $1C00
;; The pattern of each place of the screen, 24 lines of 32.
VIDEO_NAMES = $3800
;; The characters' points, which the program reads to draw text.
VIDEO_FONT = $3B00
;; The last point of the screen to the right.
LAST_X = $FF
;; The last one down.
LAST_Y = $BF
;; The sprite of the pointer.
SPRITE_POINTER = 0
;; The sprite of the voice screen's pointer.
SPRITE_VOICE_POINTER = 1
;; The sprite that shows the beat.
SPRITE_BEAT = 2
;; The first of the 8 sprites that mark the keys that are down.
SPRITE_KEYS = 3
;; The sprite of the cursor in the file's name.
SPRITE_CURSOR = $0B
;; How many sprites there are.
SPRITES = $0C
;; The place down the screen of a sprite that is hidden, below the last point.
SPRITE_OFF_Y = $D0
;; The BIOS's word with the address of the characters' points.
FONT_ADDRESS = 4
;; The BIOS's byte with the keyboard's type in bits 0 to 3.
KEYBOARD_TYPE = $2C
;; The type of a French keyboard.
KEYBOARD_FRENCH = 2
;; The type of a German one.
KEYBOARD_GERMAN = 4

; What the traps are called with.

;; A key of the music keyboard, for the routine at <Midb::KEY_TRAP>.
TRAP_KEY = 1
;; An error, for the routine at <Midb::ERROR_TRAP>.
TRAP_ERROR = 2
;; A change of the chord, for the routine at <Midb::KEY_TRAP>.
TRAP_CHORD = 3
;; The error of a queue without room.
ERROR_QUEUE_FULL = $10
;; The end of a recording, as the event buffer is full or the queue was stopped.
ERROR_RECORDING_END = $20
;; The end of the events played back.
ERROR_PLAYBACK_END = $21

; The calls at work, in <BusyFlags>.

;; One of <SetupCall>.
SETUP_BUSY = 1
;; The number of that bit.
SETUP_BUSY_BIT = 0
;; The P-call, <Play>.
PLAY_BUSY = 2
;; The number of that bit.
PLAY_BUSY_BIT = 1
;; One of <KeyboardCall>.
KEYBOARD_BUSY = 4
;; The number of that bit.
KEYBOARD_BUSY_BIT = 2
;; One of <RealtimeCall>.
REALTIME_BUSY = 8
;; The number of that bit.
REALTIME_BUSY_BIT = 3
;; An interrupt's work.
INTERRUPT_BUSY = 16
;; The number of that bit.
INTERRUPT_BUSY_BIT = 4
;; The channels change hands, so the interrupts leave them alone.
CHANNELS_BUSY = 32
;; The number of that bit.
CHANNELS_BUSY_BIT = 5
;; A trap's routine.
TRAP_BUSY = 64
;; The number of that bit.
TRAP_BUSY_BIT = 6
;; All of them.
BUSY_ALL = $7F
;; Those that keep a <SetupCall> from starting.
BUSY_FOR_SETUP = $2F
;; Those that keep an interrupt's work waiting.
BUSY_FOR_INTERRUPT = $79

; The speech.

;; The bit of <Speech::FLAGS> for the last frame of a pattern.
SPEECH_LAST_FRAME = $80
;; The bit of <Speech::FLAGS> for the last pattern.
SPEECH_LAST_PATTERN = $40
;; The bit of <Midb::LFO_WAVE> for the chip's output CT1, which turns the filter on for the speech.
SPEECH_MODE_BIT = 6

;; What the file driver does, in <FileRequest::ACTION>.
.enum FileAction
    READ = 0                        ;; Reads a file's bytes.
    WRITE = 1                       ;; Writes a file's bytes.
    READ_VOICES = 2                 ;; Reads a file of voices.
    WRITE_VOICES = 3                ;; Writes one.
    COUNT = 4                       ;; How many there are.
.endenum

;; Where the file driver has its files, in <FileRequest::DEVICE>.
.enum FileDevice
    CASSETTE = 0                    ;; A cassette.
    CARTRIDGE = $10                 ;; The data cartridge.
    DISK = $20                      ;; A disk.
.endenum

;; The menus of the file screen, the numbers of <FileMenus>.
.enum FileMenuKind
    DEVICE = 0                      ;; The device.
    OPERATION = 1                   ;; What to do.
    NAME = 2                        ;; The file's name.
    DIRECTORY = 3                   ;; The names of a disk's files.
.endenum

;; What the file screen does, the choice of <FileMenuKind::OPERATION>.
.enum FileOperation
    LOAD = 0                        ;; Reads the recorder's tracks.
    SAVE = 1                        ;; Writes them.
    LOAD_VOICES = 2                 ;; Reads the user's voices.
    KILL = 3                        ;; Deletes a file.
    FILES = 4                       ;; Shows a disk's files.
.endenum

;; An operation with a device, from <FileTasks>.
.enum FileTask
    NONE = 0                        ;; One that isn't possible.
    LOAD_TAPE = 1                   ;; Reads tracks from a cassette.
    SAVE_TAPE = 2                   ;; Writes them.
    VOICES_TAPE = 3                 ;; Reads voices from a cassette.
    VOICES_CARTRIDGE = 4            ;; Reads voices from the data cartridge.
    LOAD_DISK = 5                   ;; Reads tracks from a disk.
    SAVE_DISK = 6                   ;; Writes them.
    VOICES_DISK = 7                 ;; Reads voices from a disk.
    KILL = 8                        ;; Deletes a file of a disk.
    FILES = 9                       ;; Shows a disk's files.
.endenum

;; The messages of the file screen, the numbers of <FileMessages>.
.enum FileMessage
    COMPLETE = 0                    ;; All went well.
    WRITE_PROTECT = 1               ;; The disk can't be written.
    NOT_READY = 2                   ;; There is no disk.
    IO_ERROR = 3                    ;; Another error.
    DISK_FULL = 4                   ;; The disk is full.
    NO_DEVICE = 5                   ;; The device isn't there.
    NOT_FOUND = 6                   ;; There is no such file.
    BAD_NAME = 7                    ;; The name isn't right.
    TOO_BIG = 8                     ;; The file is larger than its room.
    NOTHING = 9                     ;; No message.
    BAD_TYPE = $0A                  ;; The file is of another type.
    COUNT = $0B                     ;; How many there are.
.endenum

;; The functions of MSX-DOS that the ROM calls.
.enum Dos
    OPEN = $0F                      ;; Opens a file.
    CLOSE = $10                     ;; Closes one.
    SEARCH_FIRST = $11              ;; Finds the first file that a name with question marks fits.
    SEARCH_NEXT = $12               ;; Finds the next.
    DELETE = $13                    ;; Deletes a file.
    CREATE = $16                    ;; Creates a file.
    SET_TRANSFER = $1A              ;; Sets the address in memory for what is read and written.
    WRITE_BLOCK = $26               ;; Writes records.
    READ_BLOCK = $27                ;; Reads records.
.endenum

; Files.

;; The bits of <FileRequest::ACTION> that say that it is about voices.
VOICE_ACTION_MASK = $FE
;; The bits of <FileRequest::DEVICE> for the <FileDevice>.
FILE_DEVICE_MASK = $F0
;; Where a file's type is from the start of what is read of it. It must be 0.
FILE_TYPE_OFFSET = $10
;; The first place of <FileBlock::ERROR_PLACE>, which says what failed: the request itself.
PLACE_START = 1
;; Opening the file.
PLACE_OPEN = 2
;; Reading its header.
PLACE_READ_HEADER = 3
;; Reading the rest.
PLACE_READ_BODY = 4
;; Closing it.
PLACE_CLOSE = 5
;; Creating it.
PLACE_CREATE = 6
;; Writing its header.
PLACE_WRITE_HEADER = 7
;; Writing the rest.
PLACE_WRITE_BODY = 8
;; The cassette or the data cartridge failed.
ERROR_TRANSFER = 7
;; MSX-DOS found an error.
ERROR_DOS = 8
;; There is no such action or device.
ERROR_REQUEST = 9
;; The file has another type.
ERROR_TYPE = $0A
;; The file doesn't fit.
ERROR_SIZE = $0B
;; The driver is already at work on a file.
ERROR_BUSY = $0C
;; What <CallDosEntry> returns for an error of the disk.
DOS_DISK_ERROR = $FE
;; The entry of MSX-DOS's functions for programs of BASIC and cartridges.
DOS_ENTRY = $F37D
;; The byte that a file of `BSAVE` on a cassette starts with, ten times.
TAPE_BINARY = $D0
;; BASIC's error number for a cassette that can't be read or written, "Device I/O error".
TAPE_ERROR = $13
;; The error for a file on a cassette that is larger than its room.
TAPE_TOO_LARGE = $FF
;; The address in BASIC's ROM of its routine that finds a file on the cassette. It is not one of the documented entries.
FIND_TAPE_FILE = $70B8
;; The entry of a disk interface's ROM that stops the motors.
DISK_MOTORS_OFF = $4029
;; The first byte of a file of BASIC's `BSAVE`.
BSAVE_FILE = $FE
;; The bytes of its header.
BSAVE_HEADER_SIZE = 7

; The data cartridge, whose bytes go through <CartridgeData> once their address is set.

;; <CartridgeMode> to write to it.
CARTRIDGE_WRITE = $80
;; <CartridgeControl> while nothing moves.
CARTRIDGE_IDLE = $80
;; <CartridgeMode> to read from it.
CARTRIDGE_READ = $89
;; The line of <CartridgeControl> that reads.
CARTRIDGE_READ_LINE = $40
;; The line that writes.
CARTRIDGE_WRITE_LINE = $40
;; The bits of <CartridgeControl> above the address.
CARTRIDGE_BANK = $E0

; The printer.

;; The bit of <PrinterType> for Epson's commands rather than the MSX printers'.
PRINTER_EPSON = 2
;; The number of that bit.
PRINTER_EPSON_BIT = 1
;; The character that starts a printer's command.
ESC = $1B

; Instructions that the ROM writes in memory.

;; `RET`.
OPCODE_RET = $C9
;; `POP HL`.
OPCODE_POP_HL = $E1
;; `JP`.
OPCODE_JP = $C3
;; `RST $30`, which calls the routine in another slot that the bytes after it give.
OPCODE_RST_30 = $F7

; The program of `CALL MUSIC`.

;; The bit of <Modes> for the screen of the solo mode.
MODE_SOLO = 1
;; The number of that bit.
MODE_SOLO_BIT = 0
;; The bit for the poly mode's.
MODE_POLY = 2
;; The number of that bit.
MODE_POLY_BIT = 1
;; The bit for the voice screen.
MODE_VOICE = 4
;; The bit for the file screen.
MODE_FILE = 8
;; The bit while the recorder plays.
MODE_PLAY = $10
;; The bit while it records.
MODE_RECORD = $20
;; The bit while it stands.
MODE_STOPPED = $40
;; The bit for a pointer that shows.
MODE_CURSOR = $80
;; The number of that bit.
MODE_CURSOR_BIT = 7
;; The bit of <Options> to show keys that are down.
OPTION_SHOW_KEYS = 1
;; The bit for the user's voices rather than the driver's.
OPTION_USER_VOICES = 2
;; The number of that bit.
OPTION_USER_VOICES_BIT = 1
;; The bits for the printer: 0 for an MSX printer in double size, 4 in single, 8 for an Epson in double, $0C in single.
OPTION_PRINTER = $0C
;; The difference between two of them.
OPTION_NEXT_PRINTER = 4
;; The bit of <EntryType> for a program that returns to its caller.
ENTRY_RETURNS = 1
;; The bit for one that can use disks.
ENTRY_DISK = 2
;; The number of that bit.
ENTRY_DISK_BIT = 1
;; The choice of <FileMenuKind::DEVICE> for a disk, after 0 for the cassette and 1 for the data cartridge.
DISK_CHOICE = 2
;; The names in a column of the directory.
DIRECTORY_COLUMN = 10
;; The names on the screen.
DIRECTORY_NAMES = 20
;; Where the storage goes when BASIC starts the program.
BASIC_STORAGE = $8000
;; Where the user's voices go then.
BASIC_VOICES = $8780
;; Where the recorder's buffer goes.
BASIC_EVENTS = $93A0
;; The bytes left for the stack above it.
BASIC_STACK_ROOM = $200

; The recorder and the rhythm.

;; The voice of the ROM without sound, for an accompaniment without chords or bass.
NO_VOICE = $2F
;; The first of the ROM's voices for the chords.
CHORD_VOICES = $24
;; The first of those for the bass.
BASS_VOICES = $28
;; The bit of <RecorderClock> while a change is made and no clock counts.
CLOCK_HELD = 1
;; The number of that bit.
CLOCK_HELD_BIT = 0
;; The bit from a start until the next clock.
CLOCK_STARTS = $20
;; The number of that bit.
CLOCK_STARTS_BIT = 5
;; The bit after that clock.
CLOCK_RUNS = $40
;; The number of that bit.
CLOCK_RUNS_BIT = 6
;; The number of the bit for MIDI's clock.
CLOCK_FROM_MIDI_BIT = 7
;; The bit of <RecorderState> for a recording with both tracks: the second has the chords.
RECORDER_SECOND_TRACK = 1
;; The number of that bit.
RECORDER_SECOND_TRACK_BIT = 0
;; The bit while it plays or records.
RECORDER_ON = $40
;; The number of that bit.
RECORDER_ON_BIT = 6
;; The bit for recording.
RECORDER_RECORDS = $80
;; The number of that bit.
RECORDER_RECORDS_BIT = 7
;; The number of the bit of <RecorderFlags> once something is recorded.
RECORDER_WROTE_BIT = 6
;; The bytes of the recorder's memory for the track of chords.
CHORDS_SPACE = $800
;; How far a clock moves a track, in 384ths of a quarter note.
CLOCK_TIME = $10
;; The bit of <RhythmState> while the accompaniment is on.
RHYTHM_ENABLED = $80
;; The bit of <RhythmFlags> for a beat's mark that isn't on the screen yet.
BEAT_CHANGED = 1
;; The number of that bit.
BEAT_CHANGED_BIT = 0
;; The bit for a mark that shows.
BEAT_SHOWN = 2
;; The number of that bit.
BEAT_SHOWN_BIT = 1
;; The bit for a rhythm that waits for a chord rather than for any note.
RHYTHM_FOR_CHORD = $20
;; The number of that bit.
RHYTHM_FOR_CHORD_BIT = 5
;; The bit for one that runs.
RHYTHM_STARTED = $40
;; The number of that bit.
RHYTHM_STARTED_BIT = 6
;; The number of the bit of <Requests> to stop the recorder.
STOP_REQUEST_BIT = 0
;; The number of the bit after an error of MIDI.
MIDI_ERROR_BIT = 1

;; The events of the recorder's tracks. The others are MIDI messages without a channel. Only the first byte of an event
;; has bit 7 set.
.enum TrackEvent
    START = $F1                     ;; The start, before a byte that is 0.
    END = $F2                       ;; The end.
    SHORT_TIME = $F3                ;; A time below 128 before the next event.
    LONG_TIME = $F4                 ;; A time in two bytes, the lower 7 bits first.
    FILLER = $F6                    ;; Nothing.
.endenum

;; Where notes and controllers come from, for <SendEvent>.
.enum EventSource
    SOLO_MIDI = 0                   ;; The MIDI channel of the solo mode.
    POLY_MIDI = 1                   ;; That of the poly mode's first voice, and up to 4 for the others.
    KEYBOARD = 5                    ;; The music keyboard.
    TRACK = 6                       ;; The recorder's first track.
.endenum

;; Where chords come from, for <SendChord>.
.enum ChordSource
    KEYBOARD = 0                    ;; The music keyboard.
    TRACK = 1                       ;; The recorder's second track.
.endenum

; The computer's keys that the parts of the monitor wait for, as <ComputerKeys> has them.

;; `STOP`.
KEY_STOP = 6
;; `HOME`.
KEY_HOME = 7
;; `SELECT`.
KEY_SELECT = $18
;; `DEL`.
KEY_DELETE = $7F
;; MIDI's key of the event for a chord that ends.
NO_CHORD_KEY = $18

;; The operations of the programs that draw a screen, which <RunDrawing> runs. Each has a color and then what the macros
;; in DrawingMacros.asm say. X and Y are the point of the screen, and a color has the points' in its high half and the
;; background's in its low half.
.enum Drawing
    END = 0                         ;; The end.
    LINE = 1                        ;; A line to the right.
    UPRIGHT = 2                     ;; A line down.
    FRAME = 3                       ;; A frame.
    COLOR = 4                       ;; The color of a box, whose points stay.
    WIDE_TEXT = 5                   ;; Text, 8 points for each character.
    TEXT = 6                        ;; Text, 6 points for each character.
    NOTHING = 7                     ;; Nothing.
    TEXT_DOWN = 8                   ;; Text down the screen.
    LINES = 9                       ;; Lines to the right, each below the last.
    UPRIGHTS = $0A                  ;; Lines down, each right of the last.
    BLACK_KEYS = $0B                ;; The black keys of four octaves.
    LINES_UP = $0C                  ;; Lines to the right, each above the last.
    CLEAR = $0D                     ;; A clear box of a color.
    COUNT = $0E                     ;; How many there are.
.endenum

;; The operations of the programs that draw a line of a screen, which <DrawRow> runs. A line has 8 rows of points, and Y
;; is one of them, 0 to 7.
.enum RowDrawing
    END = 0                         ;; The end.
    LINE = 1                        ;; A line to the right, which no program uses.
    NOTHING = 2                     ;; Nothing.
    BOXES = 3                       ;; Filled boxes, each right of the last.
    COLOR = 4                       ;; The background's color of a box.
    FILL = 5                        ;; A filled box.
    TEXT = 6                        ;; Text, 6 points for each character.
    DIM_TEXT = 7                    ;; Text that is dimmed when the line is.
    COUNT = 8                       ;; How many there are.
    LINK = $FF                      ;; Goes on with the program at the address after it.
.endenum

;; What shows a line's value, in <Row::VALUE_KIND>: the numbers of <ValueRoutines>.
.enum ValueKind
    NOTHING = 0                     ;; Nothing.
    CHOICE_OF_2 = 1                 ;; One of two choices.
    CHOICE_OF_3 = 2                 ;; One of three.
    LEVEL = 3                       ;; A bar.
    SLIDER = 4                      ;; A mark in one of 13 places.
    VOICE = 5                       ;; A voice's number and name.
    BASS = 6                        ;; The name of the bass's voice.
    CHORD = 7                       ;; The name of the chords' voice.
    PATTERN = 8                     ;; The name of a rhythm.
    TUNING = 9                      ;; The tuning, as a slider.
    CHANNEL = $0A                   ;; The MIDI channel of the solo mode.
    CHANNEL_1 = $0B                 ;; The MIDI channel and the notes of the poly mode's first voice.
    CHANNEL_2 = $0C                 ;; The same for the second.
    CHANNEL_3 = $0D                 ;; The same for the third.
    CHANNEL_4 = $0E                 ;; The same for the fourth.
    NONE = $FF                      ;; A line without a setting.
.endenum

; When a line of the settings is dimmed, in <Row::FLAGS>, and how its value changes.

;; The value goes from the last to the first.
ROW_WRAPS = $80
;; The number of that bit.
ROW_WRAPS_BIT = 7
;; The line is dimmed unless the play mode is dual.
ROW_DUAL = $40
;; The number of that bit.
ROW_DUAL_BIT = 6
;; It is dimmed if the play mode is single and the second voice has no MIDI channel.
ROW_SECOND = $20
;; The number of that bit.
ROW_SECOND_BIT = 5
;; It is dimmed with the MIDI clock.
ROW_OWN_CLOCK = $10
;; The number of that bit.
ROW_OWN_CLOCK_BIT = 4
;; It is dimmed unless the play mode is single.
ROW_SINGLE = 8
;; The number of that bit.
ROW_SINGLE_BIT = 3
;; It is dimmed if the third voice has no MIDI channel.
ROW_THIRD = 4
;; The number of that bit.
ROW_THIRD_BIT = 2
;; It is dimmed if the fourth voice has none.
ROW_FOURTH = 2
;; The number of that bit.
ROW_FOURTH_BIT = 1
;; The setting of a MIDI channel for none.
NO_CHANNEL = $10

;; The driver's calls for playing, which <CallRealtime> takes in A.
.enum RealtimeCall
    DAMP = 0                        ;; <Damp>.
    STOP_NOTES = 1                  ;; <StopNotes>.
    PUT_EVENT = 2                   ;; <PutEvent>.
    TAKE_EVENT = 3                  ;; <TakeEvent>.
    SET_CHORD = 4                   ;; <SetChord>.
    CHANGE_CHORD = 5                ;; <ChangeChord>.
    START_RECORDING = 8             ;; <StartRecording>.
    CLOCK_RECORDING = 9             ;; <ClockRecording>.
    STOP_RECORDING = $0A            ;; <StopRecording>.
    START_PLAYBACK = $0B            ;; <StartPlayback>.
    CLOCK_PLAYBACK = $0C            ;; <ClockPlayback>.
    STOP_PLAYBACK = $0D             ;; <StopPlayback>.
    RECORD_EVENT = $0E              ;; <RecordEvent>.
    START_RHYTHM = $10              ;; <StartRhythm>.
    CLOCK_RHYTHM = $11              ;; <ClockRhythm>.
    STOP_RHYTHM = $12               ;; <StopRhythm>.
    SET_PARTS = $13                 ;; <SetParts>.
    SET_PATTERN = $14               ;; <SetPattern>.
    LOAD_LFO = $18                  ;; <LoadLfo>.
    LOAD_PITCHES = $19              ;; <LoadPitches>.
    LOAD_LEVELS = $1A               ;; <LoadLevels>.
    START_NOTE = $1B                ;; <StartNote>.
    STOP_NOTE = $1D                 ;; <StopNote>.
    GLIDE = $1E                     ;; <Glide>.
    SEND_MIDI = $20                 ;; <SendMidi>.
    SEND_MIDI_BYTE = $21            ;; <SendMidiByte>.
    COUNT = $28                     ;; How many numbers there are.
.endenum

;; Its calls for the music keyboard, which <KeyboardEntry> takes.
.enum KeyboardCall
    LINK = 0                        ;; <LinkKeyboard>.
    SCAN = 1                        ;; <ScanKeyboard>.
    READ = 2                        ;; <ReadKeys>.
    COUNT = 8                       ;; How many numbers there are.
.endenum

;; Its calls for setting up, which <CallSetup> takes.
.enum SetupCall
    DEFINE_INSTRUMENT = 0           ;; <DefineInstrument>.
    DEFINE_EVENT_BUFFER = 2         ;; <DefineEventBuffer>.
    DEFINE_USER_VOICES = 3          ;; <DefineUserVoices>.
    CLEAR_EVENT_BUFFER = 4          ;; <ClearEventBuffer>.
    DEFINE_MIDI_BUFFERS = 5         ;; <DefineMidiBuffers>.
    RESET = 8                       ;; <Reset>.
    ASSIGN_CHANNELS = 9             ;; <AssignChannels>.
    LINK_INSTRUMENT = $0A           ;; <LinkInstrument>.
    STOP_INSTRUMENT = $0B           ;; <StopInstrument>.
    START_MIDI = $0C                ;; <StartMidi>.
    SET_CLOCKS = $0D                ;; <SetClocks>.
    SET_PRIORITY = $0E              ;; <SetPriority>.
    SET_BRILLIANCE = $10            ;; <SetBrilliance>.
    BEND_PITCH = $11                ;; <BendPitch>.
    SET_MODE = $12                  ;; <SetMode>.
    SET_VOLUME = $13                ;; <SetVolume>.
    LOAD_VOICE = $14                ;; <LoadVoice>.
    GET_VOICE = $15                 ;; <GetVoice>.
    PUT_VOICE = $16                 ;; <PutVoice>.
    SET_OUTPUTS = $17               ;; <SetOutputs>.
    SET_SENSITIVITY = $18           ;; <SetSensitivity>.
    USE_VOICE = $19                 ;; <UseVoice>.
    USE_FILE = $20                  ;; <UseFile>.
    READ_VOICES = $21               ;; <ReadVoices>.
    WRITE_VOICES = $22              ;; <WriteVoices>.
    READ_EVENTS = $23               ;; <ReadEvents>.
    WRITE_EVENTS = $24              ;; <WriteEvents>.
    SPEAK = $28                     ;; <Speak>.
    COUNT = $30                     ;; How many numbers there are.
.endenum

;; Its calls for the MIDI buffers, which <FifoEntry> takes.
.enum FifoCall
    CLEAR_RECEIVED = 0              ;; <ClearReceived>.
    CLEAR_SENT = 1                  ;; <ClearSent>.
    CLEAR_ERRORS = 2                ;; <ClearErrors>.
    SEND_BYTE = 3                   ;; <SendMidiByte>.
    COUNT = 8                       ;; How many numbers there are.
.endenum

;; One of a voice's four operators. The names in backquotes are the manual's (MBIOSM).
.struct Operator
    LEVEL .byte                     ;; The attenuation in steps of 0.75 dB, `v.tl`.
    ;; Bit 7 for the scaling curve that rises, how much the velocity counts in bits 4 to 6, and bit 0 if brilliance
    ;; changes it, `v.vel`.
    VELOCITY .byte
    ;; How much the scaling counts in bits 4 to 7, and an attenuation added to <LEVEL> below, `v.ks`.
    SCALING .byte
    DETUNE .byte                    ;; The fine detune in bits 4 to 6, and the multiple of the pitch, `v.dtl`.
    ATTACK .byte                    ;; The rate scaling in bits 6 and 7, and the attack rate, `v.ar`.
    ;; Bit 7 for one that is heard, whose level the tremolo changes, and the first decay rate, `v.dlr`.
    DECAY_1 .byte
    DECAY_2 .byte                   ;; The coarse detune in bits 6 and 7, and the second decay rate, `v.d2r`.
    RELEASE .byte                   ;; The sustain level in bits 4 to 7, and the release rate, `v.rr`.
.endstruct

;; A voice, 48 bytes in the driver's library and 64 in the user's. The names in backquotes are the manual's (MBIOSM).
.struct Voice
    NAME .res 7                     ;; The name, `v.name`.
    USER .byte                      ;; A number for the user; the driver ignores bits 0 to 6, `v.type`.
    LFO_RATE .byte                  ;; The low frequency oscillator's frequency, `v.lfo`.
    TREMOLO .byte                   ;; Bit 7 to load the oscillator, and how much it changes the level, `v.amd`.
    ;; Bit 7 to start the oscillator with each key, and how much it changes the pitch, `v.pmd`.
    VIBRATO .byte
    OPERATORS .byte                 ;; The operators that sound, in bits 3 to 6, `v.slot`.
    ;; Bit 7 for the left output, 6 for the right, the feedback in bits 3 to 5, and how the operators connect, `v.cnct`.
    CONNECTION .byte
    SENSITIVITY .byte               ;; The vibrato's in bits 4 to 6 and the tremolo's in bits 0 and 1, `v.pms`.
    ;; The noise in bit 7 and bits 0 to 4, and the oscillator's wave in bits 5 and 6, `v.nois`.
    NOISE .byte
    TRANSPOSITION .byte             ;; In semitones, `v.trns`.
    OPERATOR_1 .tag Operator        ;; An <Operator>.
    OPERATOR_2 .tag Operator        ;; Another.
    OPERATOR_3 .tag Operator        ;; Another.
    OPERATOR_4 .tag Operator        ;; The last, which is always heard.
.endstruct

;; An instrument: 128 bytes, which the manual calls an Instrument Definition Block. The names in backquotes are the
;; manual's (MBIOSM).
.struct Idb
    HIGHEST_KEY .byte               ;; The highest key it plays, `i.krng`.
    LOWEST_KEY .byte                ;; The lowest.
    BEND_RANGE .byte                ;; How far the pitch bend goes, in semitones, `i.pchb`.
    ;; What is added to its notes' pitch, in 256ths of a semitone, `i.trns`. A pitch bend changes it.
    TRANSPOSITION .word
    PORTAMENTO .byte                ;; The time of its portamento, 0 for none, `i.port`.
    SUSTAIN .byte                   ;; The operators' release rate with sustain, `i.sust`.
    .res 1
    QUEUE .byte                     ;; The queue it plays, with bit 7 set.
    MIDI_CHANNEL .byte              ;; The MIDI channel its notes are sent to, with bit 7 set.
    LFO_SYNC .byte                  ;; Bit 7 to start the low frequency oscillator again with each key.
    VOLUME .byte                    ;; Its volume, 255 the loudest.
    ;; Bit 0 sustain, 1 one trigger for tied keys, 2 full portamento, 7 no pitch bend.
    MODE .byte
    ;; Bit 0 while its pitch moves to the next note, bit 1 for an instrument with one channel.
    GLIDE .byte
    .res 2
    VOICE .tag Voice                ;; Its <Voice>, `v.name` in the manual.
    .res 16
    LEVELS .res 4                   ;; The four operators' levels, in the voice's order as the next four are.
    SCALING .res 4                  ;; How their level changes along the keyboard.
    VELOCITY .res 4                 ;; How much the velocity changes it.
    CARRIER .res 4                  ;; Bit 7 for an operator that is heard, bit 0 for one brilliance changes.
    ATTENUATION .res 4              ;; What the volume and the brilliance add to the operators' levels.
    ;; The operators' sustain levels and release rates, in the sound chip's order: 1, 3, 2, 4.
    RELEASE .res 4
    VOICE_TRANSPOSITION .byte       ;; The voice's transposition in semitones.
    ONE_CHANNEL .word               ;; The <Channel> of an instrument with one.
    GLIDE_TARGET .word              ;; The pitch portamento goes to.
    GLIDE_STEP .word                ;; How far it moves at an interrupt.
    CHANNELS .byte                  ;; A bit for each channel it has.
    CHANNEL_TURN .byte              ;; The bit of the channel that had the last note.
    KEY .byte                       ;; A key held back while a newer one sounds, with one channel, or 0.
    KEY_VELOCITY .byte              ;; Its velocity.
    OLDER_KEY .byte                 ;; The key held before it, or 0.
    OLDER_VELOCITY .byte            ;; Its velocity.
    .res 11
.endstruct

;; A channel of the sound chip. The eight structures interleave, each 4 bytes after the last.
.struct Channel
    INSTRUMENT .word                ;; Its <Idb>.
    ;; The pitch: a fraction of a semitone in the low byte, the semitone in the high.
    PITCH .word
    .res 28
    ;; The attenuation of the four operators with the key's velocity, before the volume.
    LEVELS .res 4
    .res 28
    NUMBER .byte                    ;; The channel in bits 0 to 2, and the operators that a key turns on above.
    KEY_DOWN .byte                  ;; Bit 6 while its key is down; the chords' and the bass's have bit 7 set too.
    KEY .byte                       ;; The key.
    VELOCITY .byte                  ;; Its velocity.
.endstruct

;; A queue of notes to play.
.struct EventQueue
    ;; Bit 0 when it is empty, bit 1 to stop all notes first, bit 7 when it is full.
    STATUS .byte
    READ_INDEX .byte                ;; Where the next event is taken from.
    WRITE_INDEX .byte               ;; Where the next goes.
    ;; 16 events of two bytes: the velocity, 0 for a key that comes up; then the key, with bit 7 set for one that goes
    ;; down.
    EVENTS .res 32
.endstruct

;; The driver's settings and state for all instruments, 256 bytes at the address given to <StartDriver>: the manual's
;; Master Instrument Definition Block. Programs change some of them directly, before the call that uses them. The names
;; in backquotes are the manual's (MBIOSM).
.struct Midb
    ;; Clock A's value, higher for a shorter time between interrupts: the high byte is the second. The manual has the
    ;; low two bits in bits 6 and 7 of the first, but <LoadClockA> takes bits 2 and 3, and <CountClockA> those of
    ;; the second, `m.clka`.
    CLOCK_A .res 2
    CLOCK_B .res 2                  ;; Clock B's value, in the second byte, `m.clkb`.
    TRANSPOSITION .word             ;; What is added to every note's pitch, in 256ths of a semitone, `m.trns`.
    .res 10
    LFO_RATE .byte                  ;; The low frequency oscillator's frequency, `m.lfo`.
    TREMOLO .byte                   ;; How much the oscillator changes the level, `m.amd`.
    VIBRATO .byte                   ;; How much the oscillator changes the pitch, `m.pmd`.
    LFO_WAVE .byte                  ;; The oscillator's waveform, and in bit 6 the output CT1, `m.ctrl`.
    NOISE .byte                     ;; The noise, on with bit 7, and its frequency, `m.nois`.
    .res 3
    START_MODE .byte                ;; What <Reset> was given last.
    BRILLIANCE .byte                ;; How bright every instrument is, 255 the brightest.
    PITCH_BEND .byte                ;; The pitch bend of all instruments, 128 for none.
    EVENT_STATUS .byte              ;; Bit 0 while recording or playing, bit 1 for recording, `f.evb`.
    RECORDED_QUEUE .byte            ;; The queue recorded, with bit 7 set.
    PLAYED_QUEUE .byte              ;; The queue that is played back into, as <StartPlayback> takes it.
    TIMER_CONTROL .byte             ;; Which of the clocks interrupt, in bits 2 and 3, for register $14.
    .res 1
    KEYBOARD_MODE .byte             ;; Bit 0 for a music keyboard whose low keys choose the chord.
    KEYBOARD_QUEUE .byte            ;; The queue the music keyboard's notes go to, with bit 7 set, or 0 for none.
    KEYBOARD_VELOCITY .byte         ;; The velocity of the music keyboard's notes.
    ;; The chord of the accompaniment, `m.chrd`: the note in bits 0 to 3, minor in 4, seventh in 5, on in 7.
    CHORD .byte
    RHYTHM_STATE .byte              ;; 3 while the rhythm runs; $41 waits for a melody key and $81 for a chord.
    RHYTHM_PARTS .byte              ;; The parts wanted, as in <Work::PARTS>.
    RHYTHM_PATTERN .byte            ;; The pattern's number, 0 to 7.
    RHYTHM_TEMPO .byte              ;; The clocks for a step of the pattern.
    CARTRIDGE_SIZE .res 2           ;; The bytes in the data cartridge, `m.sram`.
    MIDI_CLOCK .byte                ;; Bit 0 to send a MIDI clock at each interrupt of clock A, bit 1 of clock B.
    .res 5
    INTERRUPT_VECTOR .word          ;; A routine that takes every interrupt in mode 1, or 0, `m.i38h`.
    CLOCK_A_VECTOR .word            ;; A routine for clock A's interrupts, or 0, `m.icka`.
    CLOCK_B_VECTOR .word            ;; A routine for clock B's, `m.ickb`.
    ;; A routine for each MIDI byte as it comes, with the byte in C, not in the manual.
    RECEIVE_VECTOR .word
    OTHER_VECTOR .word              ;; A routine for the interrupts that aren't the FM unit's, `m.iund`.
    MIDI_VECTOR .res 2              ;; A routine called when there are MIDI bytes in the buffer, `m.trmd`.
    KEY_TRAP .word                  ;; A routine called with each key of the music keyboard, `m.trmk`.
    ERROR_TRAP .word                ;; A routine called with an error, `m.trer`.
    EVENT_BUFFER .word              ;; The event buffer's address, or 0.
    EVENT_SIZE .word                ;; Its size.
    EVENT_FILE .res 6               ;; The name of its file on a cassette, `m.fevb`.
    .res 3
    FACTORY_VOICES .word            ;; The address of <FactoryVoices>.
    USER_VOICES .word               ;; The address of the user's voices, or 0.
    .res 15
    INSTRUMENTS .res 32             ;; The address of each instrument's <Idb>, or 0; the first 8 are the user's.
    CHANNELS .res 8                 ;; The instrument that has each of the sound chip's channels.
    RHYTHM_TABLES .res 96           ;; A copy of <RhythmTables>.
    ;; Bit 7 of each for the MIDI messages from $F8 on that are sent on as they come, `m.thru`.
    MIDI_THRU .res 8
    .res 16
.endstruct

;; What the speech keeps in <FileBlock>'s place.
.struct Speech
    LEVELS .res 4                   ;; The levels of the frame's four tones.
    KEYS .res 4                     ;; Their pitches, as the sound chip's key codes.
    FLAGS .byte                     ;; Bit 7 in a pattern's last frame, bit 6 in the last pattern.
    FRAME_READY .byte               ;; Bit 7 when <LEVELS> has a new frame.
.endstruct

;; The driver's working storage, after the <Midb>.
.struct Work
    KEYS .res 9                     ;; The music keyboard's rows, a bit for each key that is down.
    KEYS_RELEASED .res 9            ;; The keys that came up since the last scan.
    KEYS_PRESSED .res 9             ;; The keys that went down.
    CHORD_KEYS .res 3               ;; The keys of the chord half that are down.
    OLD_CHORD_KEYS .res 3           ;; The same at the last scan.
    KEYED_CHORD .byte               ;; The chord they made, as in <Midb::CHORD>.
    PLAY_TIME .word                 ;; The clocks until the next event played back.
    RECORD_TIME .word               ;; The clocks since the last event recorded.
    EVENT_POSITION .word            ;; The address in the event buffer.
    EVENT_ROOM .res 2               ;; The bytes left in it.
    ;; The accompaniment's parts that have an instrument with the right channels: bit 0 chords, 1 bass, 2 percussion.
    PARTS .byte
    RHYTHM_CLOCKS .byte             ;; The clocks left of the pattern's step.
    RHYTHM_STEP .byte               ;; The step.
    LAST_DRUMS .byte                ;; The last event of the percussion's queue.
    MIDI_MESSAGE .res 3             ;; A message to send.
.endstruct

;; The storage of the file driver. While it speaks, the driver's speech keeps a frame's levels and pitches here.
.struct FileBlock
    DRIVE .byte                     ;; The file control block of the MSX-DOS calls: its drive.
    NAME .res 11                    ;; The name and extension.
    .res 2
    RECORD_SIZE .res 2              ;; The bytes in a record.
    FILE_SIZE .res 4                ;; The file's size.
    .res 13
    RECORD_NUMBER .res 4            ;; The record.
    HEADER .byte                    ;; The 7 bytes before a file saved with BSAVE: this is $FE.
    FIRST .word                     ;; The first address.
    LAST .word                      ;; The last address.
    START .word                     ;; And the address it starts at.
    SAVED_BUFFER .word              ;; The event buffer's address while the cassette's driver uses its pointer.
    SAVED_SIZE .word                ;; Its size.
    SAVED_NAME .res 6               ;; Its file's name.
    .res 6
    ERROR_PLACE .byte               ;; What the driver was doing, the manual's error location.
.endstruct

;; What the test of a data cartridge's size keeps in <FileBlock>'s place.
.struct CartridgeProbe
    .res 50
    FIRST .res 2                    ;; The bytes that were at $0000.
    SECOND .word                    ;; At $1000.
    THIRD .word                     ;; At $2000.
.endstruct

;; What the file driver is asked: the manual's control block.
.struct FileRequest
    ACTION .byte                    ;; A <FileAction>.
    DEVICE .byte                    ;; A <FileDevice>, in bits 4 to 7, and a disk drive in bits 0 to 3.
    BUFFER .word                    ;; The address for the data.
    SIZE .word                      ;; Its size.
    NAME .res 8                     ;; The name.
    EXTENSION .res 3                ;; The extension on a disk.
.endstruct

;; What <TakeHooks> keeps while BASIC's ROM is in the lower pages.
.struct SlotWork
    HANDLER .word                   ;; The address of <HookError>, for a disk error's vector, which points here.
    OLD_INTERRUPT .res 5            ;; What was at <HookInterrupt>.
    OLD_ERROR .res 5                ;; What was at <HookError>.
    OLD_VECTOR .word                ;; What was at <DiskErrorVector>.
    INTERRUPT_EXIT .res 19          ;; A copy of <InterruptExit>.
.endstruct

;; A line of a screen's settings.
.struct Row
    TEXT .word                      ;; The drawing program of its text.
    VALUE_KIND .byte                ;; What shows its value, in <ValueRoutines>, or $FF for a line without one.
    ;; The setting, an offset in <Setting>, whose routine is in <SettingRoutines>.
    SETTING .byte
    LARGEST .byte                   ;; The largest value.
    ;; Bit 7 for a value that starts again after the last; the others say when it is dimmed.
    FLAGS .byte
.endstruct

;; What the screens' lines set, in <Settings>.
.struct Setting
    UNUSED .byte                    ;; Not used.
    TRANSPOSE .byte                 ;; The transposition, 0 to 12 with 6 for none.
    TUNING .byte                    ;; The tuning, 0 to 64 with 32 for none.
    TEMPO .byte                     ;; The tempo.
    CLOCK .byte                     ;; 1 for the MIDI clock.
    LFO_RATE .byte                  ;; The low frequency oscillator's speed.
    TREMOLO .byte                   ;; The tremolo's depth.
    VIBRATO .byte                   ;; The vibrato's.
    VOICES .res 2                   ;; The solo mode's voices, #1 and #2.
    VOLUME .byte                    ;; Its volume.
    BALANCE .byte                   ;; The balance of its two voices.
    DETUNE .byte                    ;; The detune of the second.
    TRIGGER .byte                   ;; 1 for single triggers.
    SUSTAIN .byte                   ;; 1 for sustain.
    PORTAMENTO .byte                ;; 1 for portamento.
    PORTAMENTO_MODE .byte           ;; 1 for full portamento, 0 only for tied keys.
    PORTAMENTO_RATE .byte           ;; Its speed.
    OCTAVES .res 2                  ;; The two voices' octaves: 0 one down, 1 as played, 2 one up.
    RHYTHM .byte                    ;; The rhythm's pattern.
    BASS .byte                      ;; The bass's voice.
    CHORD .byte                     ;; The chord's voice.
    RHYTHM_VOLUME .byte             ;; The accompaniment's volume.
    CHORD_KEYS .byte                ;; 1 to choose chords on the music keyboard.
    SYNC_START .byte                ;; 1 for a rhythm that waits for the first key.
    MIDI_CHANNEL .byte              ;; The solo mode's MIDI channel, 16 for none.
    POLY_VOICES .res 4              ;; The poly mode's four voices.
    POLY_VOLUMES .res 4             ;; Their volumes.
    POLY_SUSTAIN .byte              ;; The sustain of the first, and of the second in split and dual mode.
    PLAY_MODE .byte                 ;; 0 single, 1 split, 2 dual.
    POLY_DETUNE .byte               ;; The detune of the second voice in dual mode.
    POLY_OCTAVES .res 2             ;; The octaves of the first two.
    POLY_MIDI .res 4                ;; The four voices' MIDI channels.
.endstruct

;; A menu of the file screen.
.struct FileMenu
    X .byte                         ;; The pointer's place on the screen.
    Y .byte                         ;; And down it.
    CHOICE .byte                    ;; Its number, whose choice is in <FileChoices>.
    LAST_CHOICE .byte               ;; The last choice.
    .res 1
    ABOVE .byte                     ;; The menu above it, for the up arrow, or $FF for none.
    BELOW .byte                     ;; The menu below it, for the down arrow.
    .res 1
    TITLE .word                     ;; The <RowDrawing> program of its title, or $FFFF.
    SHOW .word                      ;; The routine that shows its choice, or $FFFF.
    BOX .word                       ;; The <Drawing> program of its box.
.endstruct

;; What the driver knows of the rhythm's patterns, room for 8 of them.
.struct PatternTables
    LENGTHS .res 8                  ;; How long each is: 0 for 48 steps, 1 for 96, 2 for 36.
    .res 8
    CHORDS .res 16                  ;; The addresses of their steps for the chords and the bass.
    .res 16
    DRUMS .res 16                   ;; The addresses of their steps for the percussion.
    .res 16
    ;; The semitones of the bass's 8 notes above the chord's, in a major chord and then in a minor one.
    BASS_NOTES .res 16
.endstruct

;; How the driver divides the storage given to <StartDriver>.
.struct Storage
    MIDB .res 256                   ;; The <Midb>.
    WORK .res 49                    ;; The <Work>.
    QUEUE_TABLE .res 22             ;; The addresses of the queues.
    FILE_BLOCK .res 61              ;; The <FileBlock>.
    QUEUES .res 385                 ;; The 11 <EventQueue> structures.
    CHANNELS .res 96                ;; The 8 <Channel> structures.
    .res 71
    SLOT_WORK .res 33               ;; The <SlotWork>.
    .res 691
    SPARE .res 256                  ;; Not used.
.endstruct

;; Where one of the recorder's two tracks is.
.struct Track
    START .word                     ;; The address of its first event.
    POSITION .word                  ;; The address of the next.
    TIME .word                      ;; The time until it, in 384ths of a quarter note.
    ROOM .res 2                     ;; The bytes left for it.
.endstruct

;; What is before the tracks in the recorder's memory, and in a file.
.struct TrackFile
    TYPE .res 8                     ;; `COM-ESEQ`.
    NAME .res 8                     ;; The file's name.
    MARK .byte                      ;; $80.
    MARK_2 .byte                    ;; Its bits 4 to 7 are 0.
    KIND .byte                      ;; $61 for the solo mode's tracks and the poly mode's.
    .res 1
    SECOND_SIZE .res 2              ;; The bytes of the second track, which comes first, or 0.
    SECOND_SIZE_HIGH .word          ;; More bits of it, which must be 0.
    FIRST_SIZE .res 2               ;; The bytes of the first track, or 0.
    FIRST_SIZE_HIGH .word           ;; More bits of it, which must be 0.
    HAS_FIRST .byte                 ;; 1 if there is a first track.
    .res 3
.endstruct

; The FM unit's registers, which are in the ROM's last bytes before a page's end. The sound chip needs a wait after
; each.

;; The sound chip's register, when written.
SoundRegister = $3FF0
;; The register's value when written, and the chip's status when read: bit 7 while it is busy, bits 0 and 1 for the
;; interrupts of clocks A and B.
SoundData = $3FF1
;; The row of the music keyboard, a bit for each when written, and its keys when read, 0 for each that is down.
MusicKeyboard = $3FF2
;; The interrupt vector of the MIDI chip's own interrupts, when written.
MidiVector = $3FF3
;; The vector of the other interrupts.
OtherVector = $3FF4
;; A byte sent or received.
MidiData = $3FF5
;; The MIDI chip's command when written, and its status when read.
MidiControl = $3FF6

; Variables of BASIC and the disk interface that the file driver uses.

;; The address of a word with the address of the disk BASIC's error routine.
DiskErrorVector = $F323
;; The number of disk drives, 0 without a disk interface.
DiskDrives = $F347
;; The name of a cassette's file for BASIC.
;; Also: FILNAM (MSXTDB)
FileName = $F866
;; Bit 0 while a program loads; bit 7 keeps the files open.
;; Also: NLONLY (MSXTDB)
LoadFlags = $F87C
;; The last address of a file to save.
;; Also: SAVEND (MSXTDB)
SaveEnd = $F87D

; Variables of the driver, in the memory of the queues of BASIC's `PLAY`.

;; The two vectors of interrupt mode 2, a word each: <TakeMidiInterrupt> and <TakeInterrupt>. The driver's variables
;; take the place of the first of BASIC's queues for `PLAY`, so it stops `PLAY`.
;; Also: VOICAQ (MSXTDB)
InterruptVectors = $F975
;; The address of the <Midb>.
MidbPointer = $F979
;; The address of <Midb::INSTRUMENTS>.
InstrumentsPointer = $F97B
;; The address of <Midb::CHANNELS>.
ChannelsPointer = $F97D
;; The address of the <Work>.
WorkPointer = $F97F
;; The address of a table with the addresses of the 11 <EventQueue> structures.
QueuesPointer = $F981
;; The address of the <FileBlock>.
FileBlockPointer = $F983
;; The address of the <SlotWork>.
SlotWorkPointer = $F985
;; The address of storage that the ROM doesn't use.
SparePointer = $F987
;; The addresses of the eight <Channel> structures.
ChannelPointers = $F989
;; 1 in operating mode 2.0, otherwise 0.
DriverMode = $F999
;; Which of the driver's calls are at work, see <SETUP_BUSY>.
BusyFlags = $F99A
;; Bit 0 to serve clock B before clock A.
ClockPriority = $F99B
;; The address of the 256 bytes for received MIDI bytes, or 0.
ReceiveBuffer = $F99C
;; Where in it the next byte is read.
ReceivedRead = $F99E
;; Where the next goes.
ReceivedWritten = $F99F
;; The address of the 256 bytes for MIDI bytes to send, or 0.
SendBuffer = $F9A0
;; Where in it the next byte is read.
SentRead = $F9A2
;; Where the next goes.
SentWritten = $F9A3
;; Bit 1 when <ReceiveBuffer> is full, and the MIDI chip's errors in <MIDI_ERRORS>.
ReceiveStatus = $F9A4
;; The command of the MIDI chip, but for the bits that are only written for a moment.
MidiCommand = $F9A5
;; The interrupts of clock A that wait to be served.
ClockACount = $F9A6
;; Those of clock B.
ClockBCount = $F9A7
;; Those that aren't the FM unit's.
OtherCount = $F9A8
;; The stack pointer that an error goes back to.
SavedStack = $F9A9
;; Where the speech reads its data.
SpeechPointer = $F9AB
;; The second byte of clock B for the time of a frame.
SpeechFrameTime = $F9AD
;; Clock A for the voice's pitch in the frame.
SpeechPitch = $F9AE
;; Not 0 while a disk's call is at work.
DiskBusy = $F9B0
;; The bytes moved.
TransferSize = $F9B1
;; The clocks that interrupted before the file driver stopped their interrupts, bit 0 for A and bit 1 for B.
SavedClocks = $F9B3
;; The slots of pages 0, 1 and 2 before the file driver changed them.
PageSlots = $F9B4
;; A and the flags for a call of MSX-DOS.
SavedAf = $F9B7
;; BC for it.
SavedBc = $F9B9
;; DE for it.
SavedDe = $F9BB
;; HL for it.
SavedHl = $F9BD
;; The key of the note played.
PlayedKey = $F9C1
;; Its velocity.
PlayedVelocity = $F9C3
;; Its pitch, in 256ths of a semitone.
PlayedPitch = $F9C4
;; The velocity that its levels depend on.
LevelVelocity = $F9C6
;; The chord played, as in <Midb::CHORD>.
PlayedChord = $F9C7
;; The queue played.
PlayedQueue = $F9C8
;; The 8 colors and the 8 bytes of a character's pattern, for the printer.
PrinterLine = $F9C9
;; A bit for each color that prints black, color 0's the highest.
PrintedDarkColors = $F9D9
;; The colors of the last 8 pixels printed.
PrintedColors = $F9DB
;; What <ReadPrintedPattern> found for them.
PrintedShade = $F9DC
;; The address in video RAM of the screen's characters.
PrintedNames = $F9DD
;; The printer's type, as <PrintScreen> takes it.
PrinterType = $F9DF
;; A jump to the routine that writes an operator's level.
WriteLevel = $F9E0

; Variables of the program of `CALL MUSIC`.

;; The address of the recorder's buffer.
;; Also: VOICBQ (MSXTDB)
EventBuffer = $F9F5
;; Its size.
EventBufferSize = $F9F7
;; The monitor's stack pointer when it starts a screen.
StackLimit = $F9F9
;; The address of the user's voices.
UserVoices = $F9FB
;; The address of <FactoryVoices>.
FactoryVoicesPointer = $F9FD
;; The first address that the recorder can use.
RecordMemory = $F9FF
;; How many bytes it can use.
RecordMemorySize = $FA01
;; The addresses of the solo mode's two instruments, 0 and 1: the first word of the table that <LayOutMonitor> fills.
SoloInstruments = $FA03
;; The address of the chords' instrument.
ChordInstrument = $FA07
;; The address of the bass's.
BassInstrument = $FA09
;; The addresses of the percussion's two.
DrumInstruments = $FA0B
;; The address of the 512 bytes of MIDI buffers.
MidiBuffers = $FA0F
;; The address of 512 bytes to draw a line of places in: 256 for its points and 256 for its colors.
PatternBuffer = $FA11
;; The address of 32 bytes for a drawing program.
TextBuffer = $FA13
;; The address of 32 bytes for a value's text, and for the names of a line that scrolls.
ValueText = $FA15
;; The address of a ring of 16 keys that went down or came up, for the picture of the keyboard.
KeyRing = $FA17
;; The address of 8 bytes for a character's points.
ShapeBuffer = $FA19
;; The address of 256 bytes with a disk's file names.
DirectoryNames = $FA1B
;; The address of a file control block.
DirectoryBlock = $FA1D
;; The address of 128 bytes with the keys that are down in the recorder's tracks.
RecordedKeys = $FA1F
;; Where <KeyRing> is written.
RingWritten = $FA21
;; Where it is read.
RingRead = $FA22
;; Bit 0 when it is full, bit 1 after <ClearKeyRing>.
RingFlags = $FA23
;; The keys that the screen's keyboard shows down.
ShownKeys = $FA24
;; The address in <ShownKeys> of a place without a key, while <TakeKeyMark> looks for one.
FreeMark = $FA2C
;; The last key of the music keyboard or of the first voice's MIDI, for the choice of the split; 0 for none yet.
SplitKey = $FA2E
;; The lowest key of the first voice in split mode. The second has those below.
SplitState = $FA2F
;; Counts the pointer's blinks.
BlinkClock = $FA30
;; Counts clock A's interrupts.
Ticks = $FA31
;; The computer's key to handle, or 0.
FoundKey = $FA33
;; The computer's key that is down, or 0.
HeldKey = $FA34
;; The key found by the last scan.
LastKey = $FA35
;; Counts down the time that <WaitComputerKey> has left.
KeyWait = $FA36
;; Counts down to the held key's next repeat.
KeyRepeat = $FA37
;; The computer's keyboard, from the BIOS's byte at $002C: 2 for a French one, 4 for a German one.
KeyboardType = $FA38
;; How the recorder and the rhythm take their clock: the <CLOCK_HELD> bits.
RecorderClock = $FA39
;; Bit 6 once the recorder has written something.
RecorderFlags = $FA3A
;; What the recorder does: the <RECORDER_SECOND_TRACK> bits.
RecorderState = $FA3B
;; The first track's <Track>.
FirstTrack = $FA3C
;; The second track's.
SecondTrack = $FA44
;; The first track's start before a recording.
OldFirstTrack = $FA4C
;; The second track's.
OldSecondTrack = $FA4E
;; What <EndTracks> puts back at the first track's start when nothing was recorded.
FirstTrackWord = $FA50
;; And at the second's.
SecondTrackWord = $FA52
;; The <EventSource> or <ChordSource> of the track that plays.
TrackSource = $FA54
;; The address of the routine that plays its events.
TrackPlayer = $FA55
;; What the rhythm does: the <BEAT_CHANGED> bits.
RhythmFlags = $FA57
;; Counts the clocks, of which the rhythm takes every other one.
RhythmClocks = $FA58
;; Bit 7 while the accompaniment is on.
RhythmState = $FA59
;; What the main loops do for the interrupts: bit 0 to stop the recorder, bit 1 after an error of MIDI.
Requests = $FA5A
;; The lines of <SoloRowsToShow> that changed through MIDI.
SoloChanges = $FA5B
;; The lines of <PolyRowsToShow> that did.
PolyChanges = $FA5C
;; And those of <MorePolyRows>.
MorePolyChanges = $FA5D
;; The status byte of the MIDI message that is received.
MidiStatus = $FA5E
;; Its first data byte.
MidiFirstData = $FA5F
;; What comes next of it: 0 for nothing, 1 for the only data byte, 3 for the first of two, 2 for the second.
MidiExpected = $FA60
;; Three bytes of a message to send.
MidiMessage = $FA62
;; The screen: 0 solo, 1 poly, 2 voice, 3 file.
Screen = $FA65
;; What the user chose apart from the settings: the <OPTION_SHOW_KEYS> bits.
Options = $FA66
;; How the program was started: the <ENTRY_RETURNS> bits.
EntryType = $FA67
;; The screen and what the recorder does: the <MODE_SOLO> bits. The labels of the function keys are lit by it.
Modes = $FA68
;; The color that is drawn with.
DrawingColor = $FA69
;; The address in video RAM of the names that <MoveNames> read.
LineAddress = $FA6A
;; What was last written to register 1 of the video chip.
VideoMode = $FA6C
;; 1 if the second point is left of the first.
HorizontalSign = $FA6D
;; How far right of it, or left, it is; also the columns that a scroll moves.
Width = $FA6E
;; 1 if the second point is above the first.
VerticalSign = $FA6F
;; How far below it, or above, it is.
Height = $FA70
;; The place across the screen of what is drawn.
DrawingX = $FA71
;; Its place down the screen.
DrawingY = $FA72
;; 1 while a dimmed line is drawn.
Dimmed = $FA73
;; The address of the screen's lines, <SoloRows> or <PolyRows>.
RowTable = $FA74
;; The number of the last line.
LastRow = $FA76
;; The number of the first line on the screen.
FirstShown = $FA77
;; The number of the last line on the screen.
LastShown = $FA78
;; The number of the line with the pointer.
ChosenRow = $FA79
;; The sprite of the pointer.
PointerSprite = $FA7A
;; The pointer's place down the screen, the first of its four bytes for the video chip.
PointerY = $FA7B
;; Its place across the screen.
PointerX = $FA7C
;; The address of the line's <Row>.
RowPointer = $FA7F
;; Which voice of the screen's two the voice screen chooses: 0 for the first, 1 for the second.
VoicePlace = $FA81
;; The voice at the voice screen's pointer.
PointedVoice = $FA82
;; The two voices that the voice screen shows as chosen.
LitVoices = $FA83
;; The screens' settings, a <Setting> structure.
Settings = $FA85
;; The choices of the file screen's four menus: the device, the operation, the place in the name and the place in the
;; directory.
FileChoices = $FAB1
;; The file screen's menu, a <FileMenuKind>.
FileMenuNumber = $FAB5
;; The address of its <FileMenu>.
MenuAddress = $FAB6
;; The address of its choice in <FileChoices>.
ChoiceAddress = $FAB8
;; The drawing program of the choice.
ChoiceText = $FABA
;; The address of the operation's routine.
FileRoutine = $FABC
;; The pointer's place across the screen, and down it.
MenuPointer = $FABE
;; The color of the menu's box while the pointer is elsewhere.
MenuBoxColor = $FAC0
;; How many characters can be typed.
NameLength = $FAC1
;; The drawing program of the menu's box: its operation, color and corners.
MenuBox = $FAC2
;; The drive for the directory, always 0 for the one in use.
DirectoryDrive = $FACA
;; A name's place on the screen, 1 to 20.
DirectoryPlace = $FACB
;; How many files of the directory have been read, and one more after the last.
FilesRead = $FACC
;; Bit 0 to show the names that are read.
ShowNames = $FACD
;; The file's name as it is typed.
TypedName = $FAD2
;; The <FileRequest> for the driver.
Request = $FADE
;; The solo mode's portamento, for <Idb::PORTAMENTO>.
PortamentoTime = $FAEF
;; The solo mode's volume, before the balance.
SoloVolume = $FAF0
