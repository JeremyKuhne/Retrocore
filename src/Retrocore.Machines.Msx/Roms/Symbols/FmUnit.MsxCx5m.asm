; rom: $0000-$7FFF sha256=105ca92803e6af70483d5a205b3880fc663449c802c0401885423d01999207cb
; data: $0007-$0007
; data: $000B-$000B
; data: $000F-$000F
; data: $0013-$0013
; data: $0017-$0017
; data: $001B-$001B
; data: $001F-$0023
; data: $0027-$0027
; data: $002D-$002F
; data: $0033-$0037
; data: $003B-$0065
; data: $0068-$008F
; data: $00C6-$00E0
; data: $0123-$0124
; data: $02B8-$02C5
; data: $043E-$04BD
; data: $0691-$0790
; data: $08A7-$09A6
; data: $1492-$1492
; data: $1494-$1494
; data: $1944-$1E23
; data: $217C-$218F
; data: $2286-$228B
; data: $2369-$2370
; data: $23AD-$23AF
; data: $23C8-$23CD
; data: $23D0-$23D0
; data: $23D3-$23D3
; data: $23D6-$23D6
; data: $23D9-$23D9
; data: $23DC-$23DC
; data: $2471-$2476
; data: $2489-$248E
; data: $24B9-$24BE
; data: $2548-$254D
; data: $2593-$2598
; data: $25AB-$25B0
; data: $25ED-$25F2
; data: $289B-$296A
; data: $31A1-$31A3
; data: $31A5-$31D4
; data: $3375-$3392
; data: $33BD-$33E8
; data: $34FC-$3516
; data: $3605-$365D
; data: $366B-$400F
; data: $4076-$407A
; data: $412D-$412D
; data: $41A9-$41A9
; data: $41AC-$41AC
; data: $4265-$484D
; data: $49BC-$49C3
; data: $4A5E-$4ABD
; data: $4B86-$4B86
; data: $4B89-$4B89
; data: $4B8C-$4B8C
; data: $4B8F-$4B8F
; data: $4B92-$4B92
; data: $4B95-$4B95
; data: $4FB0-$4FC9
; data: $50ED-$50FC
; data: $52FE-$530B
; data: $558F-$55A6
; data: $55E3-$55FA
; data: $5726-$5745
; data: $57FC-$5819
; data: $589A-$58BD
; data: $58C0-$58C0
; data: $58C3-$58C3
; data: $58C6-$58C6
; data: $58F6-$58FB
; data: $590B-$5914
; data: $59FA-$5A51
; data: $5A81-$5A85
; data: $5A88-$5A88
; data: $5A8B-$5A8B
; data: $5A8E-$5A8E
; data: $5AA6-$5AAA
; data: $5ABE-$5ABE
; data: $5AC1-$5AC1
; data: $5AC4-$5AC4
; data: $5B04-$5B2B
; data: $5B83-$5B8F
; data: $5C4C-$5C58
; data: $5D16-$5D16
; data: $5D19-$5D19
; data: $5D1C-$5D1C
; data: $5D2E-$5D33
; data: $5F2E-$5F3D
; data: $5FB3-$5FF2
; data: $5FF5-$5FF5
; data: $5FF8-$5FF8
; data: $5FFB-$5FFB
; data: $61A2-$61B1
; data: $6239-$6250
; data: $628E-$62CF
; data: $6900-$6900
; data: $6A58-$6A77
; data: $6EFC-$6F01
; data: $6F24-$6F3B
; data: $6FE7-$6FFE
; data: $718B-$718B
; data: $718E-$718E
; data: $7191-$7191
; data: $71C4-$71C7
; data: $71F0-$71F3
; data: $728C-$729B
; data: $7341-$7380
; data: $745A-$7481
; data: $76FE-$7711
; data: $78FF-$78FF
; data: $7902-$7902
; data: $7908-$793F
; data: $7963-$7B58
; data: $7D76-$7D7C
; data: $7D8F-$7D95
; data: $7DC3-$7DC6
; data: $7F7F-$7FFF
; equate: CartridgeAddress
; equate: CartridgeControl
; equate: CartridgeData
; equate: CartridgeMode
; equate: DISK_MOTORS_OFF
; equate: FIND_TAPE_FILE
; equate: FONT_ADDRESS
; equate: KEYBOARD_TYPE
; equate: KeyboardColumns
; equate: KeyboardRow
; equate: MidiControl
; equate: MidiData
; equate: MidiVector
; equate: MusicKeyboard
; equate: OtherVector
; equate: PrinterData
; equate: PrinterStrobe
; equate: ReadTape
; equate: SlotSelect
; equate: SoundData
; equate: SoundRegister
; equate: StartTapeRead
; equate: StartTapeWrite
; equate: StopTapeRead
; equate: StopTapeWrite
; equate: VdpControl
; equate: VdpData
; equate: WriteTape
;; The names of the CX5M's FM unit's program, $0000-$7FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; The patterns in video RAM, three thirds of 256 with 8 bytes each.
VIDEO_PATTERNS = 0

;; The bit of <RhythmFlags> for a beat's mark that isn't on the screen yet.
BEAT_CHANGED = 1

;; The bit of <RecorderClock> while a change is made and no clock counts.
CLOCK_HELD = 1

;; The bit of <EntryType> for a program that returns to its caller.
ENTRY_RETURNS = 1

;; The bit of <Modes> for the screen of the solo mode.
MODE_SOLO = 1

;; The bit of <Options> to show keys that are down.
OPTION_SHOW_KEYS = 1

;; The bit of <RecorderState> for a recording with both tracks: the second has the chords.
RECORDER_SECOND_TRACK = 1

;; One of `SetupCall`.
SETUP_BUSY = 1

;; A key of the music keyboard, for the routine at <Midb::KEY_TRAP>.
TRAP_KEY = 1

;; The bit of <ReceiveStatus> for a buffer that is full.
MIDI_BUFFER_FULL = 2

;; It is dimmed if the fourth voice has none.
ROW_FOURTH = 2

;; An error, for the routine at <Midb::ERROR_TRAP>.
TRAP_ERROR = 2

;; A change of the chord, for the routine at <Midb::KEY_TRAP>.
TRAP_CHORD = 3

;; It is dimmed if the third voice has no MIDI channel.
ROW_THIRD = 4

;; The accompaniment's chords.
CHORD_INSTRUMENT = 8

;; It is dimmed unless the play mode is single.
ROW_SINGLE = 8

;; The speech.
SPEECH_INSTRUMENT = 12

;; Where a file's type is from the start of what is read of it. It must be 0.
FILE_TYPE_OFFSET = 16

;; The setting of a MIDI channel for none.
NO_CHANNEL = 16

;; It is dimmed with the MIDI clock.
ROW_OWN_CLOCK = 16

;; BASIC's error number for a cassette that can't be read or written, "Device I/O error".
TAPE_ERROR = 19

;; The names on the screen.
DIRECTORY_NAMES = 20

;; What <ScanKeyboard> counts the chord half's bits down from: the low four bits are the key's note.
HIGHEST_CHORD_KEY = 23

;; It is dimmed if the play mode is single and the second voice has no MIDI channel.
ROW_SECOND = 32

;; The bits of its status for errors.
MIDI_ERRORS = 48

;; The line is dimmed unless the play mode is dual.
ROW_DUAL = 64

;; The bit for an address in video RAM to write.
VIDEO_WRITE = 64

;; The bit of <RhythmState> while the accompaniment is on.
RHYTHM_ENABLED = 128

;; The value goes from the last to the first.
ROW_WRAPS = 128

;; The last one down.
LAST_Y = 191

;; The status byte of the clock, sent 24 times a quarter note.
MIDI_CLOCK = 248

;; The status byte that starts the clock.
MIDI_START = 250

;; The one that goes on after a stop.
MIDI_CONTINUE = 251

;; The one that stops it.
MIDI_STOP = 252

;; What <CallDosEntry> returns for an error of the disk.
DOS_DISK_ERROR = 254

;; What <TakeEvent> gives for a queue whose notes stop.
EVENT_STOP_ALL = 255

;; The last point of the screen to the right.
LAST_X = 255

;; The error for a file on a cassette that is larger than its room.
TAPE_TOO_LARGE = 255

;; The colors of the patterns' rows.
VIDEO_COLORS = 8192

;; The time that ends the events.
EVENTS_END = 65535

.scope Channel

KEY_DOWN = 65

.endscope

.scope Dos

SET_TRANSFER = 26

.endscope

.scope Drawing

LINE = 1

UPRIGHT = 2

FRAME = 3

COLOR = 4

WIDE_TEXT = 5

TEXT = 6

TEXT_DOWN = 8

LINES = 9

UPRIGHTS = 10

BLACK_KEYS = 11

LINES_UP = 12

CLEAR = 13

.endscope

.scope EventQueue

;; Bit 0 when it is empty, bit 1 to stop all notes first, bit 7 when it is full.
STATUS = 0

;; 16 events of two bytes: the velocity, 0 for a key that comes up; then the key, with bit 7 set for one that goes
;; down.
EVENTS = 3

.endscope

.scope FileBlock

HEADER = 37

ERROR_PLACE = 60

.endscope

.scope FileMenuKind

DEVICE = 0

OPERATION = 1

.endscope

.scope FileMessage

WRITE_PROTECT = 1

NOT_READY = 2

IO_ERROR = 3

DISK_FULL = 4

NO_DEVICE = 5

NOT_FOUND = 6

BAD_NAME = 7

TOO_BIG = 8

NOTHING = 9

BAD_TYPE = 10

.endscope

.scope FileRequest

ACTION = 0

DEVICE = 1

.endscope

.scope Idb

PORTAMENTO = 5

SUSTAIN = 6

;; Bit 0 sustain, 1 one trigger for tied keys, 2 full portamento, 7 no pitch bend.
MODE = 12

VELOCITY = 88

CARRIER = 92

;; The operators' sustain levels and release rates, in the sound chip's order: 1, 3, 2, 4.
RELEASE = 100

GLIDE_TARGET = 107

CHANNELS = 111

.endscope

.scope Midb

;; Clock A's value, higher for a shorter time between interrupts: the high byte is the second. The manual has the
;; low two bits in bits 6 and 7 of the first, but <LoadClockA> takes bits 2 and 3, and <CountClockA> those of
;; the second, `m.clka`.
CLOCK_A = 0

CLOCK_B = 2

TRANSPOSITION = 4

LFO_WAVE = 19

BRILLIANCE = 25

PITCH_BEND = 26

EVENT_STATUS = 27

;; The chord of the accompaniment, `m.chrd`: the note in bits 0 to 3, minor in 4, seventh in 5, on in 7.
CHORD = 35

RHYTHM_STATE = 36

RHYTHM_PARTS = 37

CARTRIDGE_SIZE = 40

INTERRUPT_VECTOR = 48

CLOCK_A_VECTOR = 50

CLOCK_B_VECTOR = 52

;; A routine for each MIDI byte as it comes, with the byte in C, not in the manual.
RECEIVE_VECTOR = 54

OTHER_VECTOR = 56

MIDI_VECTOR = 58

KEY_TRAP = 60

ERROR_TRAP = 62

EVENT_BUFFER = 64

EVENT_FILE = 68

INSTRUMENTS = 96

CHANNELS = 128

RHYTHM_TABLES = 136

;; Bit 7 of each for the MIDI messages from $F8 on that are sent on as they come, `m.thru`.
MIDI_THRU = 232

.endscope

.scope Operator

LEVEL = 0

.endscope

.scope PatternTables

LENGTHS = 0

;; The semitones of the bass's 8 notes above the chord's, in a major chord and then in a minor one.
BASS_NOTES = 80

.endscope

.scope Row

VALUE_KIND = 2

.endscope

.scope RowDrawing

LINE = 1

NOTHING = 2

BOXES = 3

COLOR = 4

FILL = 5

TEXT = 6

DIM_TEXT = 7

.endscope

.scope SlotWork

INTERRUPT_EXIT = 14

.endscope

.scope Sound

;; The chip's test register, whose bit 1 holds the low frequency oscillator at its start.
TEST = 1

;; Turns the operators in bits 3 to 6 of the channel in bits 0 to 2 on or off.
KEY = 8

TIMERS = 20

CONNECTION = 32

SENSITIVITY = 56

DETUNE = 64

LEVEL = 96

.endscope

.scope Speech

FLAGS = 8

.endscope

.scope TrackEvent

LONG_TIME = 244

FILLER = 246

.endscope

.scope TrackFile

FIRST_SIZE = 24

.endscope

.scope ValueKind

LEVEL = 3

.endscope

.scope Voice

SENSITIVITY = 13

.endscope

.scope Work

;; The accompaniment's parts that have an instrument with the right channels: bit 0 chords, 1 bass, 2 percussion.
PARTS = 42

.endscope


;; Reads a word of a structure.
;; In: HL = the structure's address; E = the word's offset, 0 to 255
;; Out: DE = the word; HL = the address of its high byte
;; Keeps: A, BC
FetchField = $00

;; The BIOS's word with the address of the characters' points.
FONT_ADDRESS = $04

;; <RealtimeEntry> in one byte.
CallRealtime = $08

;; Reads a byte in any slot, as the BIOS's routine at this address does: see <ReadSlot>.
;; Also: RDSLT (MBIOSM)
ReadSlotEntry = $0C

;; <SetupEntry> in one byte.
CallSetup = $10

;; Writes a byte in any slot: see <WriteSlot>.
;; Also: WRSLT (MBIOSM)
WriteSlotEntry = $14

;; Ends a routine with no error. A `RST` to here takes one byte: it drops its own return and goes back to the routine's
;; caller.
;; Out: A = 0, carry = clear
;; Keeps: BC, DE, HL
ReturnOk = $18

;; Calls a routine in any slot: see <CallSlot>.
;; Also: CALSLT (MBIOSM)
CallSlotEntry = $1C

;; Puts a slot in a page: see <SelectSlot>.
;; Also: ENASLT (MBIOSM)
SelectSlotEntry = $24

;; Adds a byte to an address.
;; In: HL = the address; A = the byte
;; Out: HL = the sum; A = its low byte
;; Keeps: BC, DE
AddToPointer = $28

;; The BIOS's byte with the keyboard's type in bits 0 to 3.
KEYBOARD_TYPE = $2C

;; Calls the routine in any slot that the bytes after the `RST` give: see <CallSlotInline>.
;; Also: CALLF (MBIOSM)
CallSlotInlineEntry = $30

;; Interrupts come here in mode 1, while the FM unit is in page 0.
InterruptEntry = $38

;; Goes back: nothing in an MSX uses this interrupt.
NonMaskableInterrupt = $66

;; Yamaha's copyright, which nothing shows.
Copyright = $68

;; What tells programs that this is Yamaha's FM unit.
Signature = $80

;; The hardware: 8 for the SFG-05.
HardwareType = $86

;; Not used.
UnusedType = $87

;; The driver's version: $10 for the SFG-05's, less for the SFG-01's.
SoftwareVersion = $88

;; Starts the driver in operating mode 1.0, which is the SFG-01's: the manual's I-call 1.0. See <StartDriver10>.
Initialize10Entry = $90

;; The printer's strobe in bit 0 when written, and its busy line in bit 1 when read.
PrinterStrobe = $90

;; The character for the printer.
PrinterData = $91

;; Does what can't wait, such as sending notes: the manual's R-call. See <Realtime>.
RealtimeEntry = $93

;; Works with the music keyboard: the manual's K-call. See <Keyboard>.
KeyboardEntry = $96

;; Video RAM's bytes, one after the other from the address set.
VdpData = $98

;; Plays the notes that wait in the queues: the manual's P-call. See <Play>.
PlayEntry = $99

;; The video chip's registers and the address in video RAM when written, and its status when read.
VdpControl = $99

;; Sets the instruments and the rest up: the manual's S-call. See <Setup>.
SetupEntry = $9C

;; Serves an interrupt that another slot's routine took: the manual's IRQC-call. See <HandleInterrupt>.
HandleInterruptEntry = $9F

;; Starts the music monitor in operating mode 1.0. See <StartMonitor>.
StartMonitor10Entry = $A2

;; Reads a byte from MIDI: the manual's M-call. See <Receive>.
ReceiveEntry = $A5

;; Starts the driver in operating mode 1.1, with its storage where the program says: the manual's I-call 1.1. See
;; <StartDriver>.
Initialize11Entry = $A8

;; The primary slot of each 16K page, two bits each, page 0's the lowest.
SlotSelect = $A8

;; The keys of the row chosen, 0 for each that is down.
KeyboardColumns = $A9

;; The keyboard's row in bits 0 to 3, and four outputs that stay as they are.
KeyboardRow = $AA

;; Starts the driver in operating mode 2.0, with the Z80's interrupt mode 2 and buffers for MIDI: the manual's I-call
;; 2.0. See <StartDriver>.
Initialize20Entry = $AB

;; Starts the music monitor as `CALL MUSIC` does.
StartMonitor20Entry = $AE

;; The low byte of the address.
CartridgeAddress = $B0

;; The high byte of the address, and the cartridge's control lines.
CartridgeControl = $B1

;; Works with the MIDI buffers: the manual's F-call. See <Fifo>.
FifoEntry = $B1

;; The byte read or written, or the number of the bank.
CartridgeData = $B2

;; Whether the data port reads or writes.
CartridgeMode = $B3

;; Calls MSX-DOS: the manual's BDOS-call. See <CallDisk>.
DiskEntry = $B4

;; Ends the driver's work: the manual's END-call. See <StopDriver>.
StopEntry = $B7

;; Finds the slot that a page has: the manual's `RDPP.0`. See <ReadPageSlot>.
ReadPageSlotEntry = $BA

;; Turns an event into a MIDI message. See <EventToMidi>.
;; Also: EVCNV0 (MBIOSM)
EventToMidiEntry = $BD

;; Turns a MIDI message into an event. See <MidiToEvent>.
;; Also: EVCNV1 (MBIOSM)
MidiToEventEntry = $C0

;; Checks a MIDI message for a note. See <CheckNote>.
CheckNoteEntry = $C3

;; Entries that only return.
SpareEntries = $C6

;; See <PrintScreen>.
PrintScreenEntry = $E1

;; Starts the cassette and finds a header.
;; Also: TAPION (MSX2TH)
StartTapeRead = $E1

;; See <FindRecordMemory>.
FindRecordMemoryEntry = $E4

;; Reads a byte from the cassette.
;; Also: TAPIN (MSX2TH)
ReadTape = $E4

;; See <LayOutMonitor>.
LayOutMonitorEntry = $E7

;; Stops the cassette after reading.
;; Also: TAPIOF (MSX2TH)
StopTapeRead = $E7

;; See <SetDefaults>.
SetDefaultsEntry = $EA

;; Starts the cassette and writes a header, a long one if A is not 0.
;; Also: TAPOON (MSX2TH)
StartTapeWrite = $EA

;; See <ReadComputerKey>.
ReadComputerKeyEntry = $ED

;; Writes a byte to the cassette.
;; Also: TAPOUT (MSX2TH)
WriteTape = $ED

;; Stops the cassette after writing.
;; Also: TAPOOF (MSX2TH)
StopTapeWrite = $F0

;; See <WaitComputerKey>.
WaitComputerKeyEntry = $F0

;; See <WaitKeyUp>.
WaitKeyUpEntry = $F3

;; See <ClearComputerKeys>.
ClearComputerKeysEntry = $F6

;; See <ScanComputerKeys>.
ScanComputerKeysEntry = $F9

;; See <SetUpAccompaniment>.
SetUpAccompanimentEntry = $FC

;; See <SetUpDriver>.
SetUpDriverEntry = $FF

;; See <LoadChosenVoice>.
LoadChosenVoiceEntry = $0102

;; See <LoadMonitorVoice>.
LoadMonitorVoiceEntry = $0105

;; See <FindSoloInstrument>.
FindSoloInstrumentEntry = $0108

;; See <ReadVoiceLfo>.
ReadVoiceLfoEntry = $010B

;; See <FindAtLeast>.
FindAtLeastEntry = $010E

;; See <FindVoice>.
FindVoiceEntry = $0111

;; See <SetLfoRate>.
SetLfoRateEntry = $0114

;; See <SetTremolo>.
SetTremoloEntry = $0117

;; See <SetVibrato>.
SetVibratoEntry = $011A

;; See <FindVoiceName>.
FindVoiceNameEntry = $011D

;; See <FindChosenVoice>.
FindChosenVoiceEntry = $0120

;; The address of <VersionProgram>.
VersionPointer = $0123

;; Writes a word in a structure.
;; In: HL = the structure's address; A = the word's offset; DE = the word
;; Out: HL = the address of its high byte
;; Keeps: BC, DE
StoreField = $0125

;; Calls the routine at HL, for a `CALL` to here.
JumpToHl = $012F

;; Starts the music monitor from another slot: finds the slot this ROM is in and calls the monitor there, with
;; interrupts in mode 1 again after it.
StartMonitor = $0130

;; Finds the slot that is selected in a page.
;; Interrupts are off when it returns.
;; In: HL = an address in the page
;; Out: A = the slot, as <ReadSlot> takes it
;; Keeps: HL
ReadPageSlot = $014A

;; Reads a byte in any slot.
;;
;; An expanded slot's secondary slot is selected first, through its register at $FFFF. But the address is lost then:
;; the MSX BIOS saves HL before <SelectSecondary>, and this ROM AF, so the byte at the address in A and the flags is
;; read. Interrupts are off when it returns.
;; In: A = the slot: the primary slot in bits 0 and 1, and with bit 7 set the secondary one in bits 2 and 3; HL = the
;;   address
;; Out: A = the byte, E = the byte; HL = the address, but lost for an expanded slot
ReadSlot = $019D

;; Writes a byte in any slot.
;; Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it; HL = the address; E = the byte
;; Keeps: HL
WriteSlot = $01B8

;; Calls a routine in any slot, as <CallSlot>: the slot's byte and the address's two follow the `RST`.
CallSlotInline = $01E6

;; Calls a routine in any slot.
;;
;; The registers reach the routine through the other set, which is lost, and come back as the routine left them.
;; In: IY = the slot in its high byte, as <ReadSlot> takes it; IX = the routine
CallSlot = $01F8

;; Puts a slot in the page an address is in.
;; Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it; HL = an address in the page
SelectSlot = $023F

;; Works out the bits of <SlotSelect> for a slot in a page.
;; Interrupts are off when it returns.
;; In: A = the slot, as <ReadSlot> takes it; HL = an address in the page
;; Out: B = the slot's bits in the page's place; C = a mask of the other pages; D = the primary slot's number four
;;   times over; E = the page's mask; negative = set for an expanded slot
;; Keeps: HL
FindSlotBits = $025F

;; Selects a slot's secondary slot in a page.
;;
;; Page 3 shows the slot meanwhile, as its register is at $FFFF there; page 3 is put back at the end.
;; In: A, D, E = as <FindSlotBits> leaves them and the slot in A
;; Out: A = the primary slot; B = <SlotSelect> before; C = page 3's bits for the slot; D = the secondary slot's bits;
;;   H = the mask of the other pages; L = the secondary slots before
SelectSecondary = $0284

;; The version, which TAB shows on all screens but the file screen: a drawing program (see <RunDrawing>) of a text of 9
;; characters.
VersionProgram = $02B8

;; Writes a register of the sound chip, without a wait before it.
;; In: C = the register; A = the value
;; Keeps: A, BC, DE, HL
WriteSound = $02C6

;; Turns a channel's operators on or off.
;; In: A = the channel in bits 0 to 2 and the operators in 3 to 6, for register 8
;; Keeps: A, B, DE, HL
WriteKey = $02D1

;; Loads the low frequency oscillator and the noise from the `Midb`: R-call $18.
;; Out: A = 0, carry = clear
LoadLfo = $02E4

;; Loads clock A of the sound chip from <Midb::CLOCK_A>.
LoadClockA = $0311

;; Loads clock B from the second byte of <Midb::CLOCK_B>.
LoadClockB = $0325

;; Works the pitch of every channel with a key down out again, after a transposition, a bend or a step of portamento:
;; R-call $19.
;; Out: A = 0, carry = clear
LoadPitches = $0332

;; Loads a channel's pitch: its own, its instrument's transposition and that of <Midb::TRANSPOSITION>.
;; In: IX = the `Channel`
;; Out: H = the sound chip's key code
LoadPitch = $0347

;; Loads the levels of every channel with a key down again, after a change of volume or brilliance, and those of the
;; percussion's two channels: R-call $1A.
;; Out: A = 0, carry = clear
LoadLevels = $0380

;; Loads a channel's levels with bit 7 of each set, of which a YM2151 takes no notice.
;; In: IX = the `Channel`
;; Out: IY = its `Idb`
ChangeLevels = $03AE

;; Loads a channel's levels: each operator's own plus what the instrument's volume and brilliance add.
;;
;; <WriteLevel> is made a jump to the routine that writes one, <LoadLevel> here.
;; In: IX = the `Channel`
;; Out: IY = its `Idb`
LoadChannelLevels = $03B3

;; Writes an operator's level.
;; In: A = the level; C = the register; carry = set or negative = set for a level over 127, which is then 127
;; Out: C = the next operator's register
LoadLevel = $03F3

;; Writes an operator's level with bit 7 set, as <LoadLevel> does without it.
;; In: A = the level; C = the register; carry = set or negative = set for a level over 127, which is then 127
;; Out: C = the next operator's register
ChangeLevel = $0402

;; Works out how much an operator's level changes along the keyboard: a value of <ScalingCurves> times the depth.
;; In: A = the pitch in semitones; C = the depth in bits 0 to 3; D and E are kept
;; Out: A = what to add to the attenuation, 0 to 29
;; Keeps: C, DE
ScaleLevel = $0413

;; The two curves of the level along the keyboard, 64 values each. The first attenuates the high notes, the second the
;; low ones.
ScalingCurves = $043E

;; Works out what the volume and <Midb::BRILLIANCE> add to an instrument's levels.
;;
;; The volume attenuates the operators that are heard, and the brilliance the others that the voice says, by up to 63
;; steps of 0.75 dB.
;; In: IY = the `Idb`
SetAttenuation = $04BE

;; Chooses what an operator's level has added.
;; In: A = its byte of <Idb::CARRIER>; B = the brilliance's; C = the volume's
;; Out: A = the attenuation
;; Keeps: BC
ChooseAttenuation = $04F9

;; Sets an instrument's volume: S-call $13.
;; In: B = the instrument; C = the volume, 0 to 255
;; Out: A = 0, carry = clear
SetVolume = $0507

;; Sets the brilliance of all instruments: S-call $10.
;; In: C = the brilliance, 0 to 255
;; Out: A = 0, carry = clear
SetBrilliance = $0516

;; Sets the pitch bend of the 8 instruments that programs use: S-call $11. <LoadPitches> loads it.
;;
;; The manual says that the bend is signed, but the code takes 128 for none, and then adds the address of
;; <Midb::PITCH_BEND> to every pitch by mistake.
;; In: C = the bend, from 0, which goes the whole range down, to 255, almost the whole range up
;; Out: A = 0, carry = clear
BendPitch = $052D

;; Moves the pitch of each of the first 8 instruments with portamento a step on: R-call $1E.
;; Out: A = 0, carry = clear
Glide = $0573

;; Moves an instrument's pitch a step towards <Idb::GLIDE_TARGET>, and no further than that.
;; In: IY = the `Idb` of an instrument with one channel
;; Keeps: HL
GlideInstrument = $058D

;; Gives the channel the pitch the portamento goes to.
;; In: IX = the `Channel`; DE = the pitch
StopAtTarget = $05C4

;; Works out the pitch of the note played, and starts its portamento if the instrument has one.
;; In: PlayedKey = the key, IX = the `Channel`; IY = the `Idb`
;; Out: PlayedPitch = the pitch
SetNotePitch = $05CB

;; Finds the pitch of a key.
;; In: A = the key
;; Out: A = the semitone
;; Keeps: BC, DE
KeyToSemitone = $062D

;; Finds the key of a pitch.
;; In: A = the semitone
;; Out: A = the key
;; Keeps: BC, DE
SemitoneToKey = $0633

;; Turns an event of a queue into a MIDI message.
;; In: D = the key, with bit 7 set for one that goes down; E = its velocity; C = the MIDI channel, 0 to 15
;; Out: C = the status byte of a note that starts; D = MIDI's key; E = its velocity, 0 for a key that comes up; carry =
;;   clear
;; Keeps: A, B, HL
EventToMidi = $0639

;; Turns a MIDI message into an event of a queue.
;; In: C = the status byte; D = MIDI's key; E = the velocity
;; Out: carry = set if it isn't a note; D = the key, with bit 7 set for one that goes down; E = its velocity
;; Keeps: A, B, HL
MidiToEvent = $065D

;; Checks that a MIDI message is a note.
;; In: C = the status byte; E = the velocity
;; Out: carry = set if not; for a note that ends C = a status byte for one that starts, and E = 0
;; Keeps: A, B, D, HL
CheckNote = $067B

;; The semitone of each key, 128 of them.
KeySemitones = $0691

;; The key of each semitone, 128 of them. The first 13 and those past the last octave are the same notes in
;; another octave.
SemitoneKeys = $0711

;; Starts a note on a channel: R-call $1B.
;; In: IX = the `Channel`; IY = its `Idb`; <PlayedKey>, <PlayedVelocity>, <PlayedPitch>
;; Out: A = 0, carry = clear
StartNote = $0791

;; Works out an operator's attenuation, but for the volume's and the brilliance's.
;;
;; An operator that is heard gets 16 more, and another 8, so that the velocity can make both louder: 128 changes
;; nothing, 255 takes up to 13 or 6 away, and 1 adds as much.
;; In: H = its level; C = its scaling; D = its <Idb::CARRIER>; L = its <Idb::VELOCITY>; <PlayedPitch>;
;;   <LevelVelocity>
;; Out: A = the attenuation, 0 to 127
FindLevel = $0810

;; Starts the low frequency oscillator's wave again.
RestartLfo = $085E

;; Turns a channel's operators off: R-call $1D.
;; In: IX = the `Channel`
;; Out: A = 0, carry = clear
StopNote = $086B

;; Adds to a pitch, and moves it by octaves to stay within 0 to 127 semitones.
;; In: HL = the pitch, in 256ths of a semitone; DE = what to add, positive or negative
;; Out: HL = the sum
;; Keeps: BC, DE
AddPitch = $0878

;; Multiplies two numbers from 0 to 15.
;; In: A = the first in bits 4 to 7; H = the second in bits 0 to 3
;; Out: A = the product
;; Keeps: BC, DE
Multiply = $0892

;; The same with the first in bits 0 to 3 and the second in bits 4 to 7. Nothing calls it.
;; In: A = the first; H = the second
;; Out: A = the product
;; Keeps: BC, DE
MultiplySwapped = $089A

;; The products of two numbers from 0 to 15, the first number's in rows.
Products = $08A7

;; Says where the event buffer is, for recording: S-call $02.
;; In: DE = its address, or 0 for none; BC = its size
;; Out: A = 0, carry = clear
DefineEventBuffer = $09A7

;; Says where the user's voices are: S-call $03.
;; In: DE = the address, or 0 for none
;; Out: A = 0, carry = clear
DefineUserVoices = $09BA

;; Clears the event buffer's first 32 bytes and marks the start of its events: S-call $04.
;;
;; The mark should be <EVENTS_END>, but the first event's time gets the address left in DE, of the high byte of
;; <Midb::EVENT_BUFFER>, and only one byte after it is $FF.
;; Out: A = 0, carry = clear
ClearEventBuffer = $09C3

;; Defines an instrument, or gives it up: S-call $00.
;; In: B = the instrument; DE = the address of its `Idb`, or 0 to give it up
;; Out: A = 0, carry = clear
DefineInstrument = $09DD

;; Gives the sound chip's channels to instruments: S-call $09.
;; In: B, C, D, E = the instruments of channels 0 to 7, four bits each, channel 0's in bits 4 to 7 of B
;; Out: A = 0, carry = clear
AssignChannels = $0A05

;; Notes the channels that an instrument has.
;; In: A = the instrument; IY = its `Idb`
FindChannels = $0A86

;; Finds the accompaniment's parts that can play: chords need channels 3 and 4 for <CHORD_INSTRUMENT>, the bass channel
;; 5, and the percussion channels 6 and 7.
;;
;; An instrument without an address is looked for at 0, where <Copyright> has a space in the place of
;; <Idb::CHANNELS>, so the bass seems to have its channel then.
;; Out: Work::PARTS = the parts
;; Keeps: IX
FindParts = $0ACA

;; Stores the two halves of a byte in two bytes.
;; In: A = the byte, the first in bits 4 to 7; HL = where
;; Out: HL = after them
;; Keeps: BC, DE
StoreTwo = $0B37

;; Chooses the queue an instrument plays and the MIDI channel it sends to: S-call $0A.
;; In: B = the instrument; D = the queue, with bit 7 set; E = the MIDI channel, with bit 7 set, or less for none
;; Out: A = 0, carry = clear
LinkInstrument = $0B46

;; Sets how an instrument plays: S-call $12.
;; In: B = the instrument; C = the <Idb::MODE>
;; Out: A = 0, carry = clear
SetMode = $0B57

;; Loads an instrument's release rates: its voice's, or the sustain's if the mode says so. The voice's operators go to
;; the sound chip in the order 1, 3, 2, 4.
;; In: IY = the `Idb`; HL = its <Idb::RELEASE>
LoadRelease = $0B6A

;; Takes the sustain's rate in place of the voice's.
;; In: A = the sustain level and the rate; IY = the `Idb`
;; Out: A = the same level with <Idb::SUSTAIN>
UseSustain = $0BAD

;; Copies a voice from a library into an instrument, but not to the sound chip: S-call $15.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Out: A = 0, carry = clear
GetVoice = $0BB3

;; Copies an instrument's voice into the user's library: S-call $16.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it, from 64 on
;; Out: A = 0, carry = clear
PutVoice = $0BCD

;; Copies a voice.
;; In: BC, DE, HL = as `LDIR` takes them
;; Out: A = 0, carry = clear
CopyVoice = $0BD3

;; Finds a voice in its library and in an instrument.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Out: carry = set if there is no such instrument or library; HL = the instrument's voice; DE = the library's; BC =
;;   its size; IY = the `Idb`
FindVoiceAndInstrument = $0BD6

;; Finds a voice in its library.
;; In: C = the voice: from 0 on in <FactoryVoices>, and from 64 on in the user's; IY = an `Idb`
;; Out: carry = set if the user has no voices, and DE = <BlankVoice>; otherwise HL = the voice of the `Idb`; DE = the
;;   library's; BC = the voice's size
FindVoice = $0BDB

;; Copies a voice into an instrument and loads it: S-call $19, <GetVoice> and <LoadVoice> in one.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Out: A = 0, carry = clear
UseVoice = $0C2A

;; Loads an instrument's voice into the sound chip's channels: S-call $14.
;; In: B = the instrument
;; Out: A = 0, carry = clear
LoadVoice = $0C2F

;; Stops the notes on all channels of an instrument.
;; In: IY = the `Idb`
StopChannels = $0C9E

;; Takes a voice's oscillator for all instruments.
;; In: IY = the `Idb`
;; Keeps: DE, HL, IX
TakeLfo = $0CB6

;; Loads what a voice says for the whole channel: its outputs, operators' connection, pitch and sensitivity.
;; In: IY = the `Idb`
LoadChannelSettings = $0CE3

;; Takes the levels, the scaling and the velocity's sensitivity of a voice's operators apart, for <FindLevel>.
;; In: IY = the `Idb`
FindVoiceLevels = $0D12

;; Starts a loop over the four operators.
;; In: IY = the `Idb`
;; Out: IX = the `Idb`, to step along the operators; DE = an operator's size; B = 4
PointToOperators = $0D84

;; Loads a voice's operators, all but the levels and the release rates, in the sound chip's order: 1, 3, 2, 4.
;; In: IY = the `Idb`
LoadOperators = $0D8E

;; Gives each of an instrument's channels its own number with the voice's operators, and levels to start with.
;; In: B = the instrument; IY = its `Idb`
PrepareChannels = $0E01

;; Chooses the outputs of an instrument: S-call $17.
;; In: B = the instrument; C = bit 7 for the left output and bit 6 for the right
;; Out: A = 0, carry = clear
SetOutputs = $0E6E

;; Finds the sound chip's connection register for a voice, which has the two outputs' bits the other way round.
;; In: IY = the `Idb`
;; Out: A = the register
;; Keeps: DE, HL
FindConnection = $0E91

;; Sets how much the oscillator changes an instrument: S-call $18.
;; In: B = the instrument; C = the sensitivity, as in <Voice::SENSITIVITY>
;; Out: A = 0, carry = clear
SetSensitivity = $0EA4

;; Plays the notes that wait in the queues: the P-call.
;; In: E = a bit for each of the queues 0 to 7; D = bit 0 for the chords, 1 for the bass, 2 for the percussion
;; Out: A = 0, carry = clear
Play = $0EB1

;; Plays the notes that wait in a queue.
;; In: B = the queue
PlayQueue = $0ED2

;; Plays an event on those of the first 8 instruments that play a queue.
;; In: DE = the event; <PlayedQueue>
PlayOnInstruments = $0F2C

;; Plays a note.
;; In: IY = the `Idb`; <PlayedKey>, <PlayedVelocity>
PressKey = $0F65

;; Ends a note.
;; In: IY = the `Idb`; <PlayedKey>
ReleaseKey = $0FC8

;; Stops a channel's note, with the instrument's release.
;; In: IX = the `Channel`
StopChannel = $100D

;; Finds the channel for an instrument's next note: the next that is silent, or if all sound, the next one.
;; In: IY = the `Idb`
;; Out: IX = the `Channel`; carry = set if it sounds
FindFreeChannel = $1018

;; Finds a channel by its bit.
;; In: A = the bit
;; Out: IX = the `Channel`
;; Keeps: BC
ChannelOfBit = $1043

;; Notes the key that a channel sounds as one still held, and the one held before as the older.
;; In: IX = the `Channel`; IY = the `Idb`
HoldKey = $1052

;; Checks that an instrument plays a key.
;; In: PlayedKey = the key, IY = the `Idb`
;; Out: carry = set if not
;; Keeps: C, DE, HL
CheckRange = $106D

;; Finds the channel that sounds a key.
;; In: PlayedKey = the key, IY = the `Idb`
;; Out: carry = set if there is one, IX = the `Channel`
FindKey = $107A

;; Takes a key out of those held.
;; In: PlayedKey = the key, IY = the `Idb`
;; Keeps: BC, DE, HL
ForgetKey = $10A1

;; Sends a key that comes up to the instrument's MIDI channel, as a note with velocity 0.
;; In: PlayedKey = the key, IY = the `Idb`
SendKeyUp = $10C4

;; Sends a key that goes down to the instrument's MIDI channel.
;; In: PlayedKey = the key, PlayedVelocity = its velocity, IY = the `Idb`
SendKeyDown = $10CA

;; Stops a channel's note at once.
;; In: IX = the `Channel`; IY = the `Idb`
SilenceChannel = $10EB

;; Starts a note with the instrument's own release rates.
;; In: IX = the `Channel`; IY = the `Idb`; <PlayedKey>, <PlayedVelocity>, <PlayedPitch>
StartChannel = $10F9

;; Loads a channel's four release rates.
;; In: IX = the `Channel`; IY = the `Idb`; D = bits to set in each
;; Keeps: DE, HL, IY
LoadChannelRelease = $1109

;; Sends a message to the instrument's MIDI channel, if it has one.
;; In: C = the status byte; D, E = the other two; IY = the `Idb`
;; Keeps: IX
SendInstrumentMidi = $1127

;; Stops all notes of an instrument, on its MIDI channel too: S-call $0B.
;; In: B = the instrument
;; Out: A = 0, carry = clear
StopInstrument = $1150

;; Stops a channel's note.
;; In: C = the channel
;; Keeps: A, BC
StopChannelNumber = $1183

;; Stops all sound at once and all queues' notes: R-call $00.
;; Out: A = 0, carry = clear
Damp = $118F

;; Empties a queue and has all notes stopped of the instruments that play it: R-call $01.
;; In: B = the queue
;; Out: A = 0, carry = clear
StopNotes = $11B6

;; Puts an event in a queue: R-call $02.
;;
;; The percussion's queue doesn't take an event with the same drums as the last.
;; In: B = the queue; DE = the event, as in <EventQueue::EVENTS>
;; Out: carry = set if the queue is full
PutEvent = $11D3

;; Takes an event out of a queue: R-call $03, which the manual doesn't have.
;; In: B = the queue
;; Out: A = 0 and DE = the event; or A = 1 for none; or A = <EVENT_STOP_ALL> to stop all notes
TakeEvent = $1223

;; Starts to record a queue, unless there is no buffer or the driver records or plays back: R-call $08.
;; In: B = the queue
;; Out: A = 0, carry = clear
StartRecording = $126F

;; Records an event: R-call $0E, which the manual doesn't have.
;; In: DE = the event
;; Out: A = 0, carry = clear
RecordEvent = $12BD

;; Ends the recording: R-call $0A.
;; Out: A = 0, carry = clear
StopRecording = $1324

;; Counts a clock of the recording: R-call $09.
;; Out: A = 0, carry = clear
ClockRecording = $136D

;; Records an event of the queue played, if it is the one recorded.
;; In: DE = the event; <PlayedQueue>
RecordPlayed = $137F

;; Ends the recording when the queue played is the one recorded and has its notes stopped.
;; In: PlayedQueue = the queue
StopRecorded = $1387

;; Checks if the queue played is the one recorded.
;; In: PlayedQueue = the queue
;; Out: zero = set if it is
;; Keeps: BC, DE
IsRecorded = $139F

;; Starts to play the recorded events back into a queue: R-call $0B.
;; In: B = the queue
;; Out: A = 0, carry = clear
StartPlayback = $13AF

;; Counts a clock of the playback, and puts the events whose time has come in the queue: R-call $0C.
;; Out: A = 0, carry = clear
ClockPlayback = $13FA

;; Stops all sound and tells the program that a queue is full.
;; In: B = the queue
PlaybackFull = $1466

;; Ends the playback: R-call $0D.
;; Out: A = 0, carry = clear
StopPlayback = $1470

;; Finds an instrument.
;; In: A = the instrument
;; Out: IY = its `Idb`, DE = the same; carry = set if it has none
;; Keeps: BC
FindInstrument = $1491

;; Finds a channel.
;; In: A = the channel
;; Out: IX = the `Channel`
;; Keeps: BC
FindChannel = $14A4

;; Copies <RhythmTables> to the `Midb`, where programs can change them.
CopyRhythmTables = $14AE

;; Starts the rhythm of the accompaniment: R-call $10.
;; In: D = the tempo, the calls of <ClockRhythm> for a step; C = 1 to wait for the first key
;; Out: A = 0, carry = clear
StartRhythm = $14BF

;; Stops the rhythm: R-call $12.
;; Out: A = 0, carry = clear
StopRhythm = $14F1

;; Counts a clock of the rhythm, and puts the step's events in the queues when it is time: R-call $11.
;; Out: A = the step before the call, or $FF if the rhythm doesn't run
ClockRhythm = $1516

;; Puts a step's chord in the queue: first one that ends, then the chord if the pattern has it start.
;; In: B = the step; IX = the `Midb`; IY = the `Work`
PlayChordStep = $1599

;; Puts a step's bass note in the queue: first one that ends, then the note if the pattern has it start.
;; In: B = the step; IX = the `Midb`; IY = the `Work`
PlayBassStep = $15AF

;; Puts a step's percussion in the queue.
;; In: B = the step; IX = the `Midb`; IY = the `Work`
PlayDrumStep = $15E0

;; Checks if a pattern ends with this step, by its <PatternTables::LENGTHS>.
;; In: IX = the `Midb`; IY = the `Work`
;; Out: carry = set if it does
;; Keeps: DE, HL
CheckPatternEnd = $15E6

;; Puts an event in one of the accompaniment's queues. If it is full, all sound stops and the program is told.
;; In: B = the queue; DE = the event
;; Keeps: IX, IY
PutRhythmEvent = $1624

;; Starts a rhythm that waits for a chord.
;; In: C = the chord, as in <Midb::CHORD>
ChordStartsRhythm = $163C

;; Starts a rhythm that waits for a key.
;; In: D = the key, with bit 7 set for one that goes down
KeyStartsRhythm = $164E

;; Chooses the accompaniment's parts, and stops those that C and <Work::PARTS> have different: R-call $13.
;; In: C = the parts, as in <Work::PARTS>, and bit 3 for chords in the pattern's rhythm
;; Out: A = 0, carry = clear
SetParts = $1660

;; Chooses the rhythm's pattern: R-call $14.
;; In: C = the pattern, 0 to 5
;; Out: A = 0, carry = clear
SetPattern = $1695

;; Takes an event of a queue, with interrupts held off.
;; In: B = the queue
;; Out: A = 0 and DE = the event, A = 1 for none, or <EVENT_STOP_ALL>
TakeAccompanimentEvent = $169D

;; Plays the chords that wait in their queue.
PlayChords = $16AB

;; Plays a chord, or stops it.
;; In: PlayedChord = the chord, IY = the chords' `Idb`
PlayChord = $16E4

;; Stops the chord's two channels.
;; Out: A = 0, carry = clear
StopChord = $17D7

;; Loads the release rates of the chord's channels.
;; In: IY = the chords' `Idb`; D = bits to set in each
LoadChordRelease = $17E5

;; Loads a channel's pitch and levels and turns its operators on.
;; In: IX = the `Channel`; A = the channel and its operators, for <WriteKey>
LoadAndStart = $17F5

;; Adds to a pitch in semitones, to stay within 0 to 127.
;;
;; After an addition the code checks the sign of H again where that of the sum was meant, so a sum over 127 stays.
;; In: A = the pitch; H = what to add, positive or negative
;; Out: A = the sum
;; Keeps: BC, DE, HL
AddSemitones = $1800

;; Plays the bass notes that wait in their queue.
PlayBass = $1818

;; Plays a bass note, or stops it.
;; In: D = the chord's note, with bit 7 set for one that starts; E = the semitones above it; IX = the bass's `Channel`;
;;   IY = its `Idb`
PlayBassNote = $184A

;; Stops the bass.
;; In: IX = its `Channel`
StopBass = $1895

;; Loads the bass's release rates.
;; In: D = bits to set in each; IX = its `Channel`; IY = its `Idb`
LoadBassRelease = $1899

;; Loads the bass's pitch and levels and turns its operators on.
;; In: A = the channel and its operators, for <WriteKey>; IX = the `Channel`
StartBass = $18A4

;; Plays the percussion that waits in its queue.
PlayDrums = $18B8

;; Plays a step's percussion. Each channel's operators are in two pairs that sound apart.
;;
;; On channel 6 bit 2 of the event has the first pair hit and let go at once, and bit 7 has it sound on; bit 6 has the
;; second pair. On channel 7 bit 5 has the first pair, and bits 3 and 4 the second.
;; In: C = the event
HitDrums = $18EC

;; Loads the release rates of a channel of the percussion.
;; In: A = the instrument; IX = the `Channel`
;; Keeps: BC
LoadDrumRelease = $1939

;; The tables of the patterns, a `PatternTables`. <CopyRhythmTables> copies them to <Midb::RHYTHM_TABLES>, where the
;; driver reads them, so a program may change them there.
RhythmTables = $1944

;; Pattern 0's steps of the chords and the bass: bit 7 ends the last chord, and bit 6 starts one after it; bit 5 ends
;; the last bass note, and bit 4 starts the one in bits 0 to 2, a place in <PatternTables::BASS_NOTES>.
ChordPattern0 = $19A4

;; Pattern 1's steps of the chords and the bass.
ChordPattern1 = $1A04

;; Pattern 2's steps of the chords and the bass.
ChordPattern2 = $1A64

;; Pattern 3's steps of the chords and the bass.
ChordPattern3 = $1AC4

;; Pattern 4's steps of the chords and the bass.
ChordPattern4 = $1B24

;; Pattern 5's steps of the chords and the bass.
ChordPattern5 = $1B84

;; Pattern 0's steps of the percussion, the events that <HitDrums> takes.
DrumPattern0 = $1BE4

;; Pattern 1's steps of the percussion.
DrumPattern1 = $1C44

;; Pattern 2's steps of the percussion.
DrumPattern2 = $1CA4

;; Pattern 3's steps of the percussion.
DrumPattern3 = $1D04

;; Pattern 4's steps of the percussion.
DrumPattern4 = $1D64

;; Pattern 5's steps of the percussion.
DrumPattern5 = $1DC4

;; Loads the next frame's tones when clock A runs out, or ends the speech when the last frame has been read, whose tones
;; aren't loaded.
;; In: IX = the `Midb`; IY = the `Speech`
LoadFrame = $1E24

;; Goes on to the next frame when clock B runs out.
;; In: IX = the `Midb`; IY = the `Speech`
AdvanceSpeech = $1E58

;; Takes every interrupt while the driver speaks, through <Midb::INTERRUPT_VECTOR>.
SpeechInterrupt = $1E89

;; Speaks: S-call $28. The channels must be <SPEECH_INSTRUMENT>'s.
;; In: DE = the address of the data
;; Out: A = 0, carry = clear
Speak = $1EA4

;; Puts the sound chip back into its normal mode.
;; In: IX = the `Midb`
EndSpeechMode = $1F1C

;; Reads the next frame.
;; In: IY = the `Speech`, at <FileBlockPointer> too
;; Keeps: IX, IY
ReadFrame = $1F2D

;; Reads the start of a pattern.
;; In: IY = the `Speech`
;; Keeps: BC, DE, IX, IY
ReadPattern = $1F55

;; Says where the music keyboard's notes go: K-call $00.
;; In: B = the queue, with bit 7 set, or less for none; C = 1 if its low keys choose the chord; D = the velocity
;; Out: A = 0, carry = clear
LinkKeyboard = $1F6F

;; Stops the notes of the keyboard's queue.
;; In: A = the queue
StopKeyboardQueue = $1FD2

;; Ends the accompaniment's chord, and leaves the note C in <Midb::CHORD>.
ClearChord = $1FD9

;; Reads the music keyboard and sends the keys that changed to its queue, and the chord: K-call $01.
;; Out: A = 0, carry = clear
ScanKeyboard = $1FE4

;; Sends the keys whose bits are set.
;; In: HL = the 9 rows; D = the highest key, with bit 7 set if they went down
SendKeys = $212D

;; Sends a key to the program's trap and the keyboard's queue.
;; In: D = the key, with bit 7 set for one that goes down
;; Keeps: A, BC, DE, HL
SendKey = $213E

;; Stops all sound and tells the program that the queue is full.
;; In: B = the queue
KeyboardFull = $2172

;; Which of the chord's keys are black, from the lowest. <ScanKeyboard> counts the keyboard's unused bits too.
BlackKeys = $217C

;; Reads which keys of the music keyboard are down: K-call $02.
;; In: DE = the address of 9 bytes for the rows, with the highest keys in the first
;; Out: A = 0, carry = clear
ReadKeys = $2190

;; Reads the music keyboard's rows, with a set bit for each key that is down.
;; In: HL = the address of 9 bytes
ReadKeyboard = $2195

;; Waits a moment for the row chosen.
;; Keeps: A, BC, DE, HL
WaitForRow = $21B2

;; Sets the accompaniment's chord, and puts it in its queue unless the rhythm does that: R-call $04.
;; In: C = the chord, as in <Midb::CHORD>; without bit 7 the last one ends
;; Out: carry = set if the queue is full
SetChord = $21B9

;; Changes the chord but not whether it sounds: R-call $05.
;; In: C = the chord, as in <Midb::CHORD>
;; Out: carry = set if the queue is full
ChangeChord = $21DE

;; Stops the clocks' interrupts and MIDI and notes the slots of the pages, before a call of BASIC's ROM.
;; Out: PageSlots = the slots, SavedClocks = the clocks that interrupted
LeaveDriver = $21FC

;; Puts the slots of pages 1 and 2 back and starts MIDI and the clocks again.
ReturnToDriver = $222F

;; Loads the user's voices from the cassette's file `VOICE`: S-call $21.
;; Out: A = 0, or BASIC's error, or $FF if they are larger than the room
ReadVoices = $224C

;; Saves the user's voices in the cassette's file `VOICE`: S-call $22.
;; Out: A = 0, or BASIC's error
WriteVoices = $2252

;; Loads the event buffer from the cassette's file <Midb::EVENT_FILE>: S-call $23.
;; Out: A = 0, or BASIC's error, or $FF if it is larger than the room
ReadEvents = $2258

;; Saves the event buffer in the cassette's file <Midb::EVENT_FILE>: S-call $24.
;; Out: A = 0, or BASIC's error
WriteEvents = $225E

;; Gives BASIC's variables the user's voices as a file.
PrepareVoices = $2264

;; The name of the cassette's file with voices.
VoiceFileName = $2286

;; Gives BASIC's variables the event buffer as a file.
PrepareEvents = $228C

;; Reads the cassette's file.
;; Out: A = the error, or 0
ReadCassette = $22BC

;; Writes the cassette's file.
;; Out: A = the error, or 0
WriteCassette = $22C2

;; Calls MSX-DOS, unless the driver or the disk is busy or there is no disk interface.
;; In: C = the function; A, B, DE, HL = what it takes
;; Out: carry = set if the call wasn't made; otherwise A, BC, DE, HL = the function's
CallDisk = $22D8

;; Reads or writes a file: S-call $20.
;; In: DE = the address of a `FileRequest`
;; Out: carry = set for an error, and A = what the driver was doing, as in <FileBlock::ERROR_PLACE>, and C = the
;;   error; otherwise A = 0
UseFile = $2345

;; The routines of the `FileAction` values.
FileActions = $2369

;; Checks the action and the device, and fills in a voice file's name.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
CheckRequest = $2371

;; A voice file's extension.
VoiceExtension = $23AD

;; Gives a file of voices on the cassette its name.
;; In: IY = the `FileRequest`
;; Out: A = the action without bit 0; BC = 0 if it gave the name; carry = clear
CheckCassetteName = $23B0

;; The name.
VoiceRequestName = $23C8

;; Ends with an error. Each entry's code is the operand of an `LD HL,nn` in those before it, whose first byte is $21.
;; Out: C = the error, carry = set
TransferError = $23CE

.scope TransferError

;; MSX-DOS has an error.
Dos = $23D1

.endscope


;; Reads a file.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
ReadFile = $23E1

;; Reads a file of voices into the user's.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
ReadVoiceFile = $23F1

;; Writes a file.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
WriteFile = $2419

;; Writes the user's voices to a file.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
WriteVoiceFile = $243E

;; Reads the type of the file read.
;; In: IY = the `FileRequest`
;; Out: A = the byte at <FILE_TYPE_OFFSET> in the buffer
ReadFileType = $245B

;; Opens the file to read.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
OpenFile = $2467

;; How to do it for the cassette, the cartridge and a disk.
OpenRoutines = $2471

;; Opens a disk's file.
OpenDiskFile = $2477

;; Reads the 7 bytes before the file and checks that it is of `BSAVE`'s kind.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
ReadHeader = $247F

;; How to do it for the cassette, the cartridge and a disk.
ReadHeaderRoutines = $2489

;; Reads a disk's file's header.
ReadDiskHeader = $248F

;; Reads the file itself.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
ReadBody = $24AF

;; How to do it for the cassette, the cartridge and a disk.
ReadBodyRoutines = $24B9

;; Reads a cassette's file, as the event buffer.
ReadCassetteBody = $24BF

;; Reads the data cartridge, from its first byte to its end or the buffer's.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
ReadCartridge = $24D9

;; Reads a disk's file into the buffer, if it has the room.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
ReadDiskBody = $250E

;; Closes the file written.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
CloseFile = $253E

;; How to do it for the cassette, the cartridge and a disk.
CloseRoutines = $2548

;; Closes a disk's file.
CloseDiskFile = $254E

;; Turns the disk drives' motors off after a file.
;;
;; The test of the hook is the wrong way round, so this happens only when there is no disk interface, whose routine it
;; calls. The test of the device takes the first letter of the name in the `FileBlock` for <FileRequest::DEVICE>.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Keeps: A, BC, IX, IY
StopDrives = $2553

;; Creates the file to write.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
CreateFile = $2589

;; How to do it for the cassette, the cartridge and a disk.
CreateRoutines = $2593

;; Creates a disk's file.
CreateDiskFile = $2599

;; Writes the 7 bytes before the file.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
WriteHeader = $25A1

;; How to do it for the cassette, the cartridge and a disk.
WriteHeaderRoutines = $25AB

;; Writes a disk's file's header, whose addresses start at 0.
WriteDiskHeader = $25B1

;; Writes the file itself.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
WriteBody = $25E3

;; How to do it for the cassette, the cartridge and a disk.
WriteBodyRoutines = $25ED

;; Writes a cassette's file, as the event buffer.
WriteCassetteBody = $25F3

;; Writes the buffer to the data cartridge.
;; In: IY = the `FileRequest`
;; Out: carry = set if it doesn't fit, and C = the error
WriteCartridge = $25FF

;; Writes the buffer to a disk's file.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Out: carry = set for an error, and C = the error
WriteDiskBody = $2622

;; Has MSX-DOS read or write <FileBlock::HEADER> next.
;; Out: carry = set for an error, and C = the error
TransferHeader = $2641

;; Calls a routine and keeps IX and IY.
;; In: HL = the routine
CallKeepingIndexes = $264E

;; Works out a file's size from its header.
;; In: IX = the `FileBlock`
;; Out: HL = the size; carry = as the subtraction leaves it
;; Keeps: A, BC
FindFileSize = $265A

;; Jumps to a routine for the device.
;; In: HL = the address of three routines; IY = the `FileRequest`
ChooseByDevice = $266B

;; Fills the file control block with the drive and the name.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Keeps: DE, HL, IX, IY
PrepareFileBlock = $2679

;; Calls MSX-DOS with the file control block.
;; In: C = the `Dos` function; HL = the records to move
;; Out: carry = set for an error, and C = the error
CallDos = $26A6

;; Calls MSX-DOS and only checks that it can be called.
;; In: C = the `Dos` function; DE, HL = what it takes
;; Out: carry = set for an error, and C = the error
CallDosUnchecked = $26C1

;; Calls MSX-DOS and keeps IX and IY.
;; In: C = the `Dos` function; DE, HL = what it takes
;; Out: carry = set if the call wasn't made
CallDosKeepingIndexes = $26C8

;; Makes the buffer and the name of the request the event buffer's, for the cassette's routines.
;; In: IX = the `FileBlock`; IY = the `FileRequest`
;; Keeps: IX, IY
BorrowEventBuffer = $26D4

;; Puts the event buffer and its file's name back.
;; In: IX = the `FileBlock`
;; Keeps: IX, IY
RestoreEventBuffer = $2727

;; Finds the size of the data cartridge and leaves its contents as they were.
;;
;; It writes a different word at $0000, $1000 and $2000 and looks which is at $0000 then. The third size it looks for
;; can't be found, as nothing writes that word.
;; In: IX = the `CartridgeProbe`
;; Out: Midb::CARTRIDGE_SIZE = the bytes, 0 without a cartridge
TestCartridge = $2750

;; Reads a word of the data cartridge.
;; In: HL = the address
;; Out: BC = the word
;; Keeps: DE, HL
ReadCartridgeWord = $27DC

;; Writes a word to the data cartridge.
;; In: HL = the address; BC = the word
;; Keeps: BC, DE, HL
WriteCartridgeWord = $27E7

;; Reads a byte of the data cartridge.
;; In: HL = the address
;; Out: carry = set if it is past the end; otherwise A = the byte
;; Keeps: BC, DE, HL
ReadCartridgeByte = $27F2

;; Writes a byte to the data cartridge.
;; In: HL = the address; A = the byte
;; Out: carry = set if it is past the end
;; Keeps: BC, DE, HL
WriteCartridgeByte = $2825

;; Chooses the data cartridge's bank.
;; In: HL = the address, as <SwapCartridgeAddress> gives it
;; Keeps: BC, DE, HL
SelectCartridgeBank = $2857

;; Gives the data cartridge the high byte of an address.
;; In: HL = the address, as <SwapCartridgeAddress> gives it
;; Out: A = the byte for <CartridgeControl>; B = the same without bit 7
;; Keeps: C, DE, HL
SelectCartridgePage = $2864

;; Moves bits 11 to 13 of an address to where the data cartridge has them.
;; In: HL = the address
;; Out: HL = bit 11 as bit 13, bit 13 as bit 12, and bit 12 as bit 11
;; Keeps: BC, DE
SwapCartridgeAddress = $2874

;; Checks that an address is in the data cartridge.
;; In: HL = the address
;; Out: carry = set if it isn't
;; Keeps: BC, DE, HL
CheckCartridgeAddress = $288B

;; The routines of the `RealtimeCall` values.
RealtimeCalls = $289B

;; The routines of the `KeyboardCall` values.
KeyboardCalls = $28EB

;; The routines of the `SetupCall` values.
SetupCalls = $28FB

;; The routines of the `FifoCall` values.
FifoCalls = $295B

;; Does nothing, for the numbers without a call.
;; Out: A = 0, carry = clear
UnusedCall = $296B

;; Runs a call's routine, with interrupts on in operating mode 2.0. The registers and the flags are as the routine
;; leaves them, but interrupts are off.
;; In: HL = the routine
;; Keeps: IX, IY
RunCall = $296C

;; Ends the driver's work: clears its storage, and stops the clocks and MIDI's interrupts.
StopDriver = $297C

;; Starts the driver in operating mode 2.0.
;; In: DE = the address of the driver's storage, a `Storage`
;; Out: A = 0, carry = clear
StartDriver20 = $298D

;; Starts the driver in operating mode 1.0, with its storage where the SFG-01's is.
;; Out: A = 0, carry = clear
StartDriver10 = $2999

;; Starts the driver: clears its storage, stops all sound and sets everything to what it is at first.
;; In: DE = the address of the driver's storage, a `Storage`
;; Out: A = 0, carry = clear
StartDriver = $299C

;; Fills in the addresses of the driver's storage and clears it.
;; In: DE = its address
LayOutStorage = $29E9

;; Stops everything and sets the clocks: S-call $08, which the manual doesn't have.
;; In: C = 1 to get ready to speak, with all channels for <SPEECH_INSTRUMENT>; 2 for clock B alone; else both clocks
;; Out: A = 0, carry = clear
Reset = $2A81

;; Chooses the clocks that interrupt: S-call $0D.
;; In: C = bit 0 for clock A, 1 for clock B
;; Out: A = 0, carry = clear
SetClocks = $2AF2

;; Writes the sound chip's register for the clocks, which starts both.
;; In: C = the clocks that interrupt, as <SetClocks> takes them
LoadClocks = $2AFA

;; Chooses which clock's interrupt is served first in operating mode 2.0: S-call $0E.
;; In: C = 0 for clock A, 1 for clock B
;; Out: A = 0, carry = clear
SetPriority = $2B0E

;; Does one of the `RealtimeCall` routines: the R-call.
;;
;; A call that comes while the channels are locked or during another returns with no error, but does nothing.
;; In: A = the call; the rest as the routine takes it
;; Out: BC = lost
;; Keeps: IX, IY
Realtime = $2B13

;; Does one of the `KeyboardCall` routines: the K-call.
;; In: A = the call; the rest as the routine takes it
;; Out: A = 0, or carry = set if another call is at work
;; Keeps: IX, IY
Keyboard = $2B44

;; Runs a call's routine with interrupts as they were before the call.
;; In: HL = the routine; A = what <HoldInterrupts> gave
RunWithInterrupts = $2B75

;; Plays the queues' notes with <Play>: the P-call.
;; In: DE = the queues, as <Play> takes them
;; Out: A = 0, or carry = set if another call is at work
;; Keeps: IX, IY
PlayCall = $2B80

;; Does one of the `SetupCall` routines: the S-call.
;; In: A = the call; the rest as the routine takes it
;; Out: A = 0, or carry = set for an error: A = 0 if another call is at work, else the routine's; C = as the routine
;;   leaves it; B = lost
;; Keeps: IX, IY
Setup = $2B9D

;; Does one of the `FifoCall` routines, in operating mode 2.0 only: the F-call.
;; In: A = the call; C = what the routine takes
Fifo = $2BD6

;; Tells the program of an error through <Midb::ERROR_TRAP>.
;; In: D = the error
CallErrorTrap = $2BF3

;; Calls a program's trap, if it has one and isn't in one.
;; In: HL = the trap's address, or 0; A = what happened; C, DE = more about it
CallTrap = $2BFE

;; Stops all sound at once, as <Damp> does.
;; Keeps: BC, IX, IY
DampAll = $2C2F

;; Enables interrupts in operating mode 2.0.
;; Keeps: BC, DE, HL
EnableIn20 = $2C3D

;; Keeps the interrupts' work away from the channels: in operating mode 2.0 by <BusyFlags>, else by disabling
;; interrupts.
;; Out: A = what <UnlockChannels> takes
;; Keeps: BC, DE, HL
LockChannels = $2C44

;; Ends <LockChannels>.
;; In: A = what it gave
;; Keeps: BC, DE, HL
UnlockChannels = $2C5F

;; Disables interrupts.
;; Out: A = $FF if they were enabled, or 0
;; Keeps: BC, DE, HL
HoldInterrupts = $2C77

;; Enables interrupts if they were, and always in operating mode 2.0.
;; In: A = what <HoldInterrupts> gave
;; Keeps: BC, DE, HL
RestoreInterrupts = $2C7F

;; Ends a call: gives its results back and restores interrupts as <RestoreInterrupts> does.
;; In: A = what <HoldInterrupts> gave; BC = the A and the flags to return
;; Out: A = the call's, carry = the call's
;; Keeps: DE, HL
ReturnFromCall = $2C8F

;; Lets the MIDI bytes that wait go out and stops MIDI's interrupts, for a time with other interrupts.
;; Keeps: DE, HL
SuspendMidi = $2CA4

;; Starts MIDI's interrupts again after <SuspendMidi>.
;; Keeps: DE, HL
ResumeMidi = $2CDB

;; Takes an interrupt at $0038, or lets the program's <Midb::INTERRUPT_VECTOR> have it with all registers as they were.
Interrupt = $2CF6

;; Serves an interrupt: the sound chip's clocks, or another's, for which the program has a routine.
;;
;; Clock A also moves the portamento on. The program's routine returns to what was interrupted, and enables interrupts.
;; Keeps: A, BC, DE, HL, IX, IY
HandleInterrupt = $2D0A

;; Takes the MIDI chip's interrupt in operating mode 2.0: sends the next byte or stores one received.
TakeMidiInterrupt = $2D74

;; Sends a byte to MIDI: R-call $21 and F-call $03.
;;
;; It waits while 128 bytes or more wait to go out.
;; In: C = the byte
SendMidiByte = $2DB5

;; Stores a byte received, for <TakeMidiInterrupt>.
;;
;; <Midb::RECEIVE_VECTOR> gets it first, in C, and sets carry to keep it out of the buffer. A message of one byte from
;; $F8 on is also sent on if <Midb::MIDI_THRU> says so.
StoreReceivedByte = $2DED

;; Puts a byte in the buffer to send, if there is one, without a look at how full it is.
;; In: C = the byte
;; Keeps: BC
PutMidiByte = $2E6F

;; Reads a byte from MIDI: the M-call.
;; Out: E = bit 1 set for a byte in D, clear for none; and errors in <MIDI_ERRORS>
;; Keeps: BC, HL
Receive = $2E8D

;; Takes all interrupts but the MIDI chip's in operating mode 2.0.
;;
;; It counts what interrupted and enables interrupts at once. The counts are then served, unless that would disturb
;; work that was interrupted.
TakeInterrupt = $2EE0

;; Counts an interrupt of clock A and loads the clock again.
;; In: IX = the `Midb`
;; Keeps: B
CountClockA = $2F16

;; Counts an interrupt of clock B and loads the clock again.
;; In: IX = the `Midb`
;; Keeps: B
CountClockB = $2F3E

;; Counts an interrupt of the video chip.
;; Keeps: A, BC, DE
CountOther = $2F59

;; Calls the program's routines for the interrupts counted, and ends the interrupt.
ServeInterrupts = $2F5E

;; Serves an interrupt of clock A: moves the portamento on and calls <Midb::CLOCK_A_VECTOR>, with <ServeMidi> before,
;; between and after.
ServeClockA = $2FFA

;; Serves an interrupt of clock B: calls <Midb::CLOCK_B_VECTOR>.
ServeClockB = $3018

;; Serves another interrupt: calls <Midb::OTHER_VECTOR>.
ServeOther = $302E

;; Calls <Midb::MIDI_VECTOR> if there are received bytes or errors.
ServeMidi = $3042

;; Calls a program's routine with interrupts enabled, which are disabled again after it.
;; In: HL = the routine, or 0 for none
CallVector = $305F

;; Says where the MIDI buffers are: S-call $05. In operating modes 1.0 and 1.1 there are none.
;; In: BC = the address of 256 bytes for bytes to send, or 0; DE = that of 256 for those received, or 0
;; Out: A = 0, carry = clear
DefineMidiBuffers = $306C

;; Resets the MIDI chip, and starts its receive interrupt if there is a buffer for it: S-call $0C.
;; Out: A = 0, carry = clear
StartMidi = $30B5

;; Sends bytes to MIDI: R-call $20.
;; In: DE = their address; BC = how many
SendMidi = $30F3

;; Empties the buffer of bytes to send: F-call $01.
;; Out: A = 0
;; Keeps: BC, DE, HL
ClearSent = $3103

;; Empties the buffer of received bytes and forgets the errors: F-call $00. A buffer that was full stays marked so,
;; as the code clears bit 0 in the place of <MIDI_BUFFER_FULL>.
;; Keeps: BC, DE, HL
ClearReceived = $310B

;; Forgets MIDI's errors: F-call $02.
;; Keeps: BC, DE, HL
ClearErrors = $311B

;; Prints the screen, in graphics mode 2. The keys CTRL and STOP together end it.
;; In: A = the printer's type: 0 for an MSX printer, 2 for an Epson, and 1 more for one dot in place of two for each
;;   point of the screen; DE = the address in video RAM of the screen's characters
;; Out: carry = set if it was ended in the zeros at the start, or if the keys are still down at the end
PrintScreen = $3124

;; Ends a line on the printer.
;; Out: carry = as <PrintText> leaves it
EndPrintedLine = $319E

;; Sets an Epson's space between lines to 8 dots. Each text starts with its length.
EpsonSpacing = $31A5

;; Sets an MSX printer to proportional characters and 16/144 inch between lines.
MsxWideSpacing = $31A9

;; Sets an MSX printer's 16/144 inch between lines.
MsxSpacing = $31B0

;; Sets an Epson's 1/6 inch between lines again.
EpsonEnd = $31B5

;; Sets an MSX printer's characters and space between lines back.
MsxEnd = $31B8

;; Starts 512 columns of graphics on an MSX printer, and on an Epson.
WideGraphics = $31BD

;; Starts 256 columns of graphics on an MSX printer, and on an Epson.
Graphics = $31C9

;; Finds the pattern of a character of the screen.
;; In: D = its line; E = its column
;; Out: HL = the pattern's address in video RAM
FindPrintedCharacter = $31D5

;; Prints the 8 columns of a character.
;; In: HL = its pattern's address in video RAM
;; Out: carry = set if the printing was ended
PrintCharacter = $31F0

;; Reads a character's pattern with a bit set for each point to print black. The rows go to the first 8 bytes.
;; In: HL = the pattern's address in video RAM; DE = the address of 16 bytes
;; Out: HL = the address after the pattern
ReadPrintedPattern = $3228

;; Checks if a color prints black.
;; In: A = the color, in bits 0 to 3
;; Out: carry = set if it does
;; Keeps: BC, DE, HL
IsDark = $3274

;; Reads bytes of video RAM.
;; In: HL = the address there; DE = where to; B = how many
;; Out: HL, DE = after them
ReadVideoRam = $3281

;; Sets the address that video RAM is read from.
;; Interrupts are off when it returns.
;; In: HL = the address
;; Keeps: BC, DE, HL
SetReadAddress = $3290

;; Prints the text after the call, which starts with its length, and returns after it.
;; Keeps: DE, HL
PrintInline = $329A

;; Prints a text.
;; In: HL = the text, which starts with its length
;; Out: HL = after it; carry = set if the printing was ended
;; Keeps: DE
PrintText = $32A0

;; Sends a byte to the printer when it is ready, unless CTRL and STOP are down.
;; In: A = the byte
;; Out: carry = set if the printing was ended
;; Keeps: A, BC, DE, HL
PrintByte = $32AD

;; Checks if CTRL and STOP are both down.
;; Out: carry = set if they are
;; Keeps: BC, DE, HL
IsStopped = $32D4

;; Takes the event buffer's room for the monitor.
;; Out: carry = set if it has less than 8K
;; Keeps: IX
FindRecordMemory = $32F4

;; Gives the monitor's buffers their places in its memory, and the rest to the recorder.
LayOutMonitor = $333E

;; The sizes of the buffers whose addresses start at <SoloInstruments>.
MonitorSizes = $3375

;; Gives the monitor's settings their first values.
SetDefaults = $3393

;; The first <Settings>, a `Setting` structure.
FirstSettings = $33BD

;; Starts the driver and gives it the accompaniment's instruments, with the percussion's voices and channels for solo
;; mode: 0 for the voice #1, 1 for #2, and from 3 on the accompaniment's. Channel 2 goes to instrument 2, which plays
;; nothing in this mode.
SetUpAccompaniment = $33E9

;; Starts the driver in operating mode 2.0 and gives it four instruments, each with a queue of its own.
;;
;; The chords' and the bass's instruments serve as the poly mode's third and fourth.
SetUpDriver = $342E

;; Loads a voice for the monitor from the library it shows, the user's or the factory's.
;; In: B = the instrument; C = the voice, from 0 on
LoadMonitorVoice = $349C

;; Loads a voice for the monitor, with a sustain rate slower than the voice's own by 6, but not 0.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Keeps: IY
LoadChosenVoice = $34A5

;; Finds a voice in the library that the monitor shows.
;; In: A = the voice, from 0 on
;; Out: HL = its address
;; Keeps: BC, DE
FindChosenVoice = $34C9

;; Finds a voice's name, which it starts with.
;; In: A = the voice, as <FindVoice> takes it
;; Out: HL = its address
;; Keeps: BC, DE
FindVoiceName = $34D2

;; Sets the oscillator's frequency.
;; In: A = the frequency's place in <LfoRates>; IY = the `Midb`
SetLfoRate = $34DC

;; Sets how much the oscillator changes the level.
;; In: A = the place in <LfoDepths>; IY = the `Midb`
SetTremolo = $34E8

;; Sets how much the oscillator changes the pitch.
;; In: A = the place in <LfoDepths>; IY = the `Midb`
SetVibrato = $34F2

;; The oscillator's frequencies that the monitor can choose.
LfoRates = $34FC

;; The depths that it can choose.
LfoDepths = $3509

;; Sets the monitor's settings of the oscillator to the first choices that aren't below what the voice loaded.
;; Keeps: IY
ReadVoiceLfo = $3517

;; Finds a value's place in a table of rising values.
;; In: A = the value; HL = the table
;; Out: A = the place of the first that isn't smaller
;; Keeps: BC, DE
FindAtLeast = $3548

;; Finds an instrument, as <FindInstrument>.
;; In: A = the instrument
;; Out: IY = its `Idb`
;; Keeps: A, BC, DE, HL
FindSoloInstrument = $3557

;; Takes the key found, if any.
;; Out: A = the key, or 0
;; Keeps: BC, DE, HL
ReadComputerKey = $3561

;; Waits for a key, up to 24 interrupts of the video chip.
WaitComputerKey = $356D

;; Waits until no key is down.
WaitKeyUp = $357D

;; Forgets the keys found.
ClearComputerKeys = $3583

;; Looks for a key, at each interrupt of the video chip. A key counts when two scans in a row find it, and repeats.
ScanComputerKeys = $3595

;; Handles a key that two scans found.
;; In: C = the key, or 0; A = the same; HL = <KeyRepeat>
TakeKey = $35AA

;; Finds a key that is down.
;; Out: A = the key's code in <ComputerKeys>, or 0
FindComputerKey = $35CD

;; Which bits of the keyboard's rows 0 to 8 have keys that the monitor uses.
UsedKeys = $3605

;; The code of each key, bit 7's first, in rows 0 to 8 and then row 8 with SHIFT; $FF for a key not used, or
;; $00 in row 6.
;;
;; Letters and digits have their ASCII codes. The others are $1C to $1F for the arrows right, left, up and
;; down, $0E and $0F for those right and left with SHIFT, $0D RETURN, $08 BS, $18 SELECT, $1B `ESC`, $09 TAB, $7F DEL,
;; $12 INS, $07 HOME, $06 STOP, $15 GRAPH, and 1 to 5 for F1 to F5.
ComputerKeys = $360E

;; Reads a row of the keyboard.
;; In: C = the row
;; Out: A = a bit set for each key that is down
;; Keeps: BC, DE, HL
ReadKeyRow = $365E

;; The 48 voices, a `Voice` each: the name and the number for the user, the settings of the whole voice, and the four
;; operators.
FactoryVoices = $3680

;; Voice 47, which has no sound, stands for a voice that doesn't exist.
BlankVoice = $3F50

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

;; The header that the BIOS looks for: the letters, no routine for the start, the statement's, and none for a device or
;; a program in BASIC.
CartridgeHeader = $4000

;; Starts the monitor. See <StartFromBasic>.
StartFromBasicEntry = $4010

;; Starts it with the driver in operating mode 1.0. See <StartIn10>.
StartIn10Entry = $4013

;; Starts it in operating mode 2.0. See <StartIn20>.
StartIn20Entry = $4016

;; Puts BASIC's ROM in page 0. See <ShowBasic>.
ShowBasicEntry = $4019

;; Puts the slots back. See <HideBasic>.
HideBasicEntry = $401C

;; Calls MSX-DOS. See <RunDosCall>.
CallDosEntry = $401F

;; Writes a cassette's file. See <WriteTapeFile>.
WriteCassetteEntry = $4022

;; Reads one. See <ReadTapeFile>.
ReadCassetteEntry = $4025

;; Checks a key's code for the keyboard's country. See <FilterKey>.
FilterKeyEntry = $4028

;; The entry of a disk interface's ROM that stops the motors.
DISK_MOTORS_OFF = $4029

;; Takes the statement that `CALL` looks for, if it is `MUSIC`.
;; In: HL = the text pointer
;; Out: carry = set if it isn't, and then HL = the text pointer
MusicStatement = $402B

;; The statement's name. <MusicStatement> compares only its letters.
StatementText = $4076

;; Puts the first secondary slot of slot 0, which has BASIC's ROM, in page 0. Interrupts are off when it returns.
;; Out: B = the old <SlotSelect>; C = the same with slot 0 in page 3; D = the old secondary slots of slot 0
ShowBasic = $407B

;; Puts the slots back after <ShowBasic>. Interrupts are off when it returns.
;; In: B, C, D = as <ShowBasic> gives them
HideBasic = $409B

;; Calls MSX-DOS with the registers that <CallDisk> keeps in <SavedAf> and after it, and leaves the function's there.
RunDosCall = $40AB

.scope RunDosCall

;; Ends a call that works in BASIC's slots: DE and A are what it gives.
Finish = $40C7

.endscope


;; Writes a file to the cassette as `BSAVE` does: the header, the name <FileName>, and the <TransferSize> bytes at
;; <SaveEntry>. The addresses in the file are 0 up.
;; Out: SavedDe = 0 in its low byte, or <TAPE_ERROR>
WriteTapeFile = $40E1

;; Writes a word of 0 to the cassette.
;; Out: carry = set for an error in the second byte
WriteTapeZero = $4138

;; Writes HL to the cassette.
;; Out: carry = set for an error in the second byte
WriteTapeWord = $413B

;; Writes a byte to the cassette.
;; In: A = the byte
;; Out: carry = set for an error
;; Keeps: BC, DE, HL
WriteTapeByte = $4140

;; Reads a file from the cassette as `BLOAD` does: the file with the name <FileName>, to <SaveEntry>, if its size is not
;; more than <TransferSize>.
;; Out: SavedDe = 0 in its low byte, <TAPE_ERROR>, or <TAPE_TOO_LARGE>
ReadTapeFile = $4155

;; Does the work of <ReadTapeFile>.
LoadTapeFile = $4168

;; Reads a word from the cassette. An error ends the file.
;; Out: HL = the word
;; Keeps: BC, DE
ReadTapeWord = $41B7

;; Reads a byte from the cassette. An error ends the file: it goes to <LoadTapeFile>'s end without the return address,
;; as <RunDosCall::Finish> loads the stack pointer.
;; Out: A = the byte
;; Keeps: BC, DE, HL
ReadTapeByte = $41C0

;; Gets ready for BASIC's ROM: takes the hooks of the interrupt and of BASIC's errors, and puts BASIC's ROM in page 0.
;; Out: B, C, D = as <ShowBasic> gives them
TakeHooks = $41CC

;; Ends an interrupt of the BIOS without its work. <TakeHooks> copies it to <SlotWork::INTERRUPT_EXIT>.
InterruptExit = $4224

;; Takes an error of BASIC or the disk: ends the call with A = <DOS_DISK_ERROR>.
ErrorExit = $4237

;; Puts the slots and the hooks back after <TakeHooks>.
;; In: B, C, D = as <ShowBasic> gives them
RestoreHooks = $423D

;; The lines of the solo screen, from the top.
SoloRows = $4265

;; The lines of the poly screen.
PolyRows = $4319

;; The line of the transposition.
TransposeText = $43BB

;; The marks of a pitch: a flat at the left and a sharp at the right.
PitchMarks = $43C8

;; The line of the tuning.
TuningText = $43D5

;; The line of the tempo.
TempoText = $43E2

;; The marks of a speed: `s` for slow and `f` for fast.
SpeedMarks = $43EB

;; The 13 places of a slider, with the middle one marked.
SliderBoxes = $43F5

;; The line of the clock.
ClockText = $4404

;; The line of the low frequency oscillator's speed.
SpeedText = $4422

;; The line of the vibrato.
VibratoText = $442E

;; The line of the tremolo.
TremoloText = $443C

;; The line of the first voice.
FirstVoiceText = $444A

;; The two boxes of a value that is a number and a text.
WideBox = $4457

;; The line of the second voice.
SecondVoiceText = $4464

;; The line of a volume.
VolumeText = $446D

;; The 13 places of a level, with 0 at the left and a plus sign at the right.
LevelBoxes = $4477

;; The line of the balance of the two voices.
BalanceText = $448A

;; The line of the detune.
DetuneText = $44A2

;; The line of the trigger.
TriggerText = $44AF

;; The line of the sustain.
SustainText = $44D0

;; The line of the portamento.
PortamentoText = $44DE

;; The line of the portamento's mode.
PortamentoModeText = $44EF

;; The line of the portamento's speed.
PortamentoRateText = $450C

;; The line of the first voice's octave.
FirstOctaveText = $4521

;; The line of the second voice's octave.
SecondOctaveText = $4531

;; The three choices of an octave.
OctaveChoices = $4537

;; The boxes of three choices. <ShowChoice> copies them to color the one chosen.
ThreeChoiceBoxes = $454F

;; The line of the rhythm's pattern.
PatternText = $4562

;; The line of the bass's voice.
BassText = $4576

;; The line of the chords' voice.
ChordText = $4581

;; The box of a value that is a name.
NameBox = $458A

;; The line of the setting for chords on the music keyboard.
ChordKeysText = $4591

;; The line of how the rhythm starts.
StartModeText = $45A0

;; The line of the MIDI channel.
MidiChannelText = $45C3

;; The line of the poly mode's second voice. Lines of voices that aren't there are dimmed.
PolyVoiceText2 = $45D2

;; The line of the third voice.
PolyVoiceText3 = $45DB

;; The line of the fourth voice.
PolyVoiceText4 = $45E4

;; The line of the first voice's volume.
PolyVolumeText1 = $45ED

;; The line of the second voice's volume.
PolyVolumeText2 = $45FD

;; The line of the third voice's volume.
PolyVolumeText3 = $4606

;; The line of the fourth voice's volume.
PolyVolumeText4 = $460F

;; The line of the play mode.
PlayModeText = $4618

;; The line of the second voice's octave.
PolyOctaveText2 = $4642

;; The line of the first voice's MIDI channel.
PolyChannelText1 = $464B

;; The line of the second voice's MIDI channel.
PolyChannelText2 = $465D

;; The line of the third voice's MIDI channel.
PolyChannelText3 = $4666

;; The line of the fourth voice's MIDI channel.
PolyChannelText4 = $466F

;; The choices of a switch.
OffOnChoices = $4678

;; The boxes of two choices. <ShowChoice> copies them to color the one chosen.
TwoChoiceBoxes = $4685

;; A line between two groups of settings.
DividerText = $4692

;; The bar of a level or a slider. <ClearBar> copies it to set its color and its end.
LevelBar = $46A5

;; The three boxes of a line of the voice screen's list.
VoiceNameBoxes = $46AC

;; A number and a name of the voice screen's list. <ShowVoiceNames> copies it to fill them in.
VoiceNameText = $46BF

;; The screen: its frames, the panel with the function keys and the music keyboard.
MonitorLayout = $46D1

;; The box of INS. <SetModes> takes the corners from its first operation, as from the other boxes', and gives it another
;; color.
PlayBox = $46DD

;; The box of DEL.
RecordBox = $46F4

;; The box of STOP.
StopBox = $470A

;; The box of F1.
SoloBox = $4737

;; The box of F2.
PolyBox = $474D

;; The box of F3.
VoiceBox = $4763

;; The box of F4.
FileBox = $477C

;; The keys of the music keyboard, each at one place of the picture.
KeyboardLayout = $47A0

;; A box for the bit of <Modes> without one: its bytes make a place below the screen, which isn't drawn.
NoBox = $47AC

;; The label of F3 for the user's voices.
UserVoiceLabel = $47AD

;; The label of F3 for the ROM's voices.
SystemVoiceLabel = $47C0

;; The keys that choose the chord, in another color.
ChordKeysLayout = $47D3

;; Makes the list's last line black, over a blue edge.
ListLayout = $47DA

;; Fills the list's last line with light blue.
PanelLayout = $47E8

;; The label of F4 for the file screen.
FileLabel = $47F0

;; The clear box of F4 for the printer's name or the ROM's version.
PrinterBox = $4800

;; The label of F4 for an Epson printer and the large picture.
EpsonDoubleLabel = $4806

;; The label for an Epson printer and the small picture.
EpsonSingleLabel = $4813

;; The label for an MSX printer and the large picture.
MsxDoubleLabel = $4820

;; The label for an MSX printer and the small picture.
MsxSingleLabel = $482D

;; The label of F4 after an error of MIDI.
MidiErrorLabel = $483A

;; Divides.
;; In: L = the number; A = what to divide it by
;; Out: L = the quotient; H = the rest; carry = set if A was 0
;; Keeps: BC, DE
Divide = $484E

;; Multiplies.
;; In: H, A = the numbers
;; Out: HL = the product
;; Keeps: BC, DE
MultiplyByte = $4867

;; Jumps to the routine whose address is in memory. Nothing in the ROM calls it.
;; In: HL = the address of the word
JumpThrough = $4878

;; Jumps to the routine at HL, for a `CALL` to here.
JumpToRoutine = $487E

;; Turns a number into two digits.
;; In: A = the number
;; Out: carry = set, E = the tens' digit's character, and D = the ones'; or carry = clear for 100 and more
;; Keeps: A, HL
ToDecimal = $487F

;; Reads a word of a table.
;; In: HL = the table; A = the number of the word
;; Out: BC = the word, HL = the address of its high byte
;; Keeps: A, DE
ReadTableWord = $4893

;; Finds where a line of the settings is on the screen.
;; In: B = the line
;; Out: carry = set if it isn't on the screen; otherwise A, B = its place below the pointer's line, negative for above
;; Keeps: C, DE, HL
FindRowOnScreen = $489F

;; Sets the address in video RAM of the next byte.
;; In: HL = the address; A = 0 to read, <VIDEO_WRITE> to write
;; Keeps: BC, DE, HL
SetVideoAddress = $48C2

;; The same, but leaves interrupts disabled.
;; In: HL = the address; A = 0 to read, <VIDEO_WRITE> to write
;; Keeps: BC, DE, HL
SetAddressOnly = $48C7

;; Reads a byte of video RAM.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL
ReadVideoByte = $48D5

;; Reads the 8 bytes of a place.
;; In: HL = the address in video RAM; DE = where they go
;; Out: B = 0
;; Keeps: C, DE, HL
ReadVideoCell = $48DC

;; Reads the same row of points of several places, beside each other.
;; In: HL = the address in video RAM; DE = where they go; B = how many places
;; Keeps: A, BC, DE, HL
ReadVideoLine = $48EF

;; Reads rows of points below each other in one column.
;; In: HL = the address in video RAM of the first; C = its row on the screen; B = how many; DE = where they go
;; Keeps: BC, DE, HL
ReadVideoColumn = $4904

;; Reads bytes of video RAM.
;; In: HL = the address; B = how many; DE = where they go
;; Out: DE = the address after them
;; Keeps: A, BC, HL
ReadVideoBlock = $4920

;; Writes a byte to video RAM.
;; In: HL = the address; A = the byte
;; Keeps: A, BC, DE, HL
WriteVideoByte = $4933

;; Writes the 8 bytes of a place.
;; In: HL = the address in video RAM; DE = where they are
;; Out: B = 0
;; Keeps: C, DE, HL
WriteVideoCell = $493D

;; Writes the same row of points of several places, beside each other.
;; In: HL = the address in video RAM; DE = where they are; B = how many places
;; Keeps: BC, DE, HL
WriteVideoLine = $4951

;; Writes rows of points below each other in one column.
;; In: HL = the address in video RAM of the first; C = its row on the screen; B = how many; DE = where they are
;; Keeps: BC, DE, HL
WriteVideoColumn = $4964

;; Writes bytes to video RAM.
;; In: HL = the address; B = how many; DE = where they are
;; Out: DE = the address after them
;; Keeps: A, BC, HL
WriteVideoBlock = $4981

;; Writes a register of the video chip.
;; In: B = the register; A = its value
;; Keeps: BC, DE, HL
SetVideoRegister = $4995

;; Sets the registers of the video chip, with the screen off.
SetUpVideo = $49A5

;; The registers of the video chip: a pattern for each place, sprites of 8 by 8 points, and the addresses above.
FirstVideoRegisters = $49BC

;; Fills video RAM, 256 bytes at a time.
;; In: HL = the address; C = how many times 256; D = the byte
;; Out: B = 0; HL = the address after them; C = 0
;; Keeps: DE
FillVideo = $49C4

;; Writes to video RAM, 256 bytes at a time. Interrupts are off when it returns.
;; In: HL = the address; C = how many times 256; DE = where the bytes are
;; Out: B, C = 0; HL, DE = the addresses after them
WriteVideoPages = $49D9

;; Gives each place of the screen its own pattern: 0 to 255 in each third.
;; Out: BC = 0
FillNames = $49F0

;; Clears all points.
ClearPatterns = $4A0A

;; Gives the whole screen a color.
;; In: D = the color
FillColors = $4A14

;; Clears the screen, and loads the sprites' patterns and the characters.
;; In: D = the screen's color
SetUpScreen = $4A1C

;; The sprites' patterns.
SpritePatterns = $4A5E

;; The program's own characters, 0 to 7.
MonitorCharacters = $4A7E

;; Shows the screen.
;; Keeps: AF, BC, DE, HL
ShowScreen = $4ABE

;; Turns the screen off. Nothing in the ROM calls it.
;; Keeps: AF, BC, DE, HL
HideScreen = $4AC9

;; Clears the screen.
;; In: D = its color
ClearScreen = $4ADB

;; Goes on to the row of points below.
;; In: HL = a row's address in video RAM; A = the next row on the screen
;; Out: HL = the next row's; A = its row in its place, 0 to 7; zero = set if it is in the next line of places
;; Keeps: BC, DE
NextRowAddress = $4AE6

;; Finds the four bytes of a sprite.
;; In: A = the sprite
;; Out: HL = their address in video RAM
;; Keeps: BC, DE
FindSprite = $4AF4

;; Moves a sprite.
;; In: A = the sprite; B = its place down the screen; C = its place across
;; Keeps: AF, BC, DE, HL
MoveSprite = $4AFF

;; Gives a sprite its pattern and color.
;; In: A = the sprite; B = the pattern; C = the color
;; Keeps: AF, BC, DE, HL
SetSpriteLook = $4B11

;; Reads the four bytes of a sprite, with its place down the screen as <MoveSprite> takes it.
;; In: A = the sprite; DE = where they go
;; Keeps: AF, BC, DE, HL
ReadSprite = $4B26

;; Writes the four bytes of a sprite. Nothing in the ROM calls it.
;; In: A = the sprite; DE = where they are, as <ReadSprite> gives them
;; Keeps: AF, BC, DE, HL
WriteSprite = $4B3A

;; Checks a key's code for the keyboard's country, so that the keys keep their letters.
;;
;; <ComputerKeys> has the codes of the international keyboard. The French one has A and Q, W and Z, and M and the
;; semicolon the other way round, and the German one Y and Z.
;; In: A = the code
;; Out: A = the code of the keyboard's letter, 0 for a key that has none here; H = lost
FilterKey = $4B51

;; Finds the place of a point.
;; In: B = its Y; C = its X
;; Out: D, E = the line and the column of its place; B, C = its row and its column there, 0 to 7
;; Keeps: AF, HL
FindPlace = $4B99

;; Finds how far one point is from another, for <Width>, <Height> and their signs.
;; In: B, C = the first point's Y and X; D, E = the second's
;; Keeps: BC, DE, HL
FindDistance = $4BB0

;; Checks if a point is on the screen.
;; In: B, C = its Y and X; H, L = the largest Y and X
;; Out: carry = set if it isn't
;; Keeps: A, BC, DE, HL
CheckPoint = $4BCD

;; Finds the 8 bytes of a place's pattern or colors.
;; In: D, E = the line and the column; HL = <VIDEO_PATTERNS> or <VIDEO_COLORS>
;; Out: HL = their address in video RAM
;; Keeps: AF, BC, DE
FindCell = $4BD8

;; Finds the bytes of a point's pattern and colors.
;; In: B, C = its Y and X
;; Out: HL = the address of the colors' in video RAM; DE = that of the pattern's; B, C = the point's row and column in
;;   its place
;; Keeps: A
FindPoint = $4BF1

;; Finds the bytes of a place's colors.
;; In: B = the row; D, E = the line and the column
;; Out: HL = the address in video RAM; DE = what HL was
;; Keeps: A, BC
FindColorAddress = $4C00

;; Finds a place's name.
;; In: D, E = the line and the column
;; Out: HL = its address in video RAM
;; Keeps: BC, DE
FindName = $4C0D

;; Finds the colors of a pattern.
;; In: HL = an address in <VIDEO_PATTERNS>
;; Out: HL = the same in <VIDEO_COLORS>
;; Keeps: A, BC, DE
FindColors = $4C28

;; Reads a character's points to <ShapeBuffer>.
;; In: A = the character
;; Keeps: BC, DE, HL
ReadCharacter = $4C35

;; Changes the colors of rows of points in memory to those of <DrawingColor>. If that has both halves, both change.
;; In: HL = the first; A = how far apart they are; B = how many; carry = set for the background's color, clear for the
;;   points'
;; Keeps: BC, DE, HL
ColorBytes = $4C4D

;; Sets points in a row that is in memory.
;; In: HL = the first byte; A = how far apart the bytes are; B = how many there are; C = the first point in the first
;;   byte, 0 to 7; E = the last point in the last
;; Keeps: HL
DrawInBytes = $4C6F

;; Reads two points of a drawing program.
;; In: HL = its address
;; Out: C, B = the first's X and Y; E, D = the second's; HL = the address of the last byte read
;; Keeps: AF
ReadPoints = $4CB9

;; Draws a line to the right.
;; In: A = the color; B = its Y; C = the first X; E = the last
;; Keeps: AF, HL
DrawLineRight = $4CC1

;; Draws a line down.
;; In: A = the color; C = its X; B = the first Y; D = the last
;; Keeps: AF, HL
DrawUpright = $4D21

;; Draws a frame.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
DrawFrame = $4D84

;; Changes the background's color in a box, whose sides are at the edges of the places.
;; In: A = the color; B, C = one corner's Y and X; D, E = the opposite corner's; carry = set to clear the points too
;; Out: carry = set if it isn't on the screen
ColorBox = $4D9E

;; Changes the background's color in columns of places.
;; In: HL = the first point's row in video RAM; B = the columns; C = the rows of points
ColorColumns = $4DF4

;; Clears the points in columns of places.
;; In: HL = the first point's row in video RAM; B = the columns; C = the rows of points
ClearColumns = $4E16

;; Draws a filled box.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
FillBox = $4E39

;; Draws a character's points over what is there.
;; In: A = the color of the points; B, C = the top's Y and the left side's X; E = the character
;; Out: carry = set and nothing drawn from Y $B8 or X $F8 on
DrawCharacter = $4E4F

;; Draws text.
;; In: A = the color; HL = the text; B = its characters; C = how far apart they are; D, E = the first's Y and X
;; Out: B = 0; HL = the address after the text
;; Keeps: A, DE
DrawText = $4F69

;; Draws text down the screen.
;; In: A = the color; HL = the text; B = its characters; C = how far apart they are; D, E = the first's Y and X
;; Out: B = 0; HL = the address after the text
;; Keeps: A, DE
DrawTextDown = $4F80

;; Runs one operation of a drawing program.
;; In: DE = its address
;; Out: DE = the address of the next; A = its `Drawing`, zero = set at the end
RunDrawingStep = $4F97

;; The routines of the `Drawing` operations from <Drawing::LINE> on. Each has the color in A and the address after it in
;; DE.
DrawingRoutines = $4FB0

;; Does <Drawing::LINE>.
RunLine = $4FCA

;; Does <Drawing::UPRIGHT>.
RunUpright = $4FD8

;; Does <Drawing::FRAME>.
RunFrame = $4FE6

;; Does <Drawing::COLOR>.
RunColor = $4FF2

;; Does <Drawing::WIDE_TEXT>.
RunWideText = $4FFF

;; Does <Drawing::TEXT>.
RunText = $5003

;; Does <Drawing::TEXT_DOWN>.
RunTextDown = $5013

;; Does <Drawing::LINES>.
RunLines = $5023

;; Does <Drawing::UPRIGHTS>.
RunUprights = $503D

;; Does <Drawing::BLACK_KEYS>.
RunBlackKeys = $505C

;; Does <Drawing::LINES_UP>.
RunLinesUp = $507F

;; Does <Drawing::CLEAR>.
RunClear = $5098

;; Runs a drawing program.
;; In: DE = its address
RunDrawing = $50A6

;; Changes the color of the keys of the picture's keyboard that are left of a key.
;; In: A = the key, B = the color
ColorLowKeys = $50AC

;; Counts the white keys left of a key.
;; In: A = the key less 1
;; Out: A = the white keys
;; Keeps: BC
CountWhiteKeys = $50C6

;; How many of an octave's white keys are left of each key from the C sharp on, which has the second place. The codes
;; without a key have 0.
WhiteKeys = $50ED

;; Colors the keys of the music keyboard white, and those that choose the chord, if they do, in another color.
DrawKeyboard = $50FD

;; Copies names of the next line of the screen, or of the one before, to a line.
;; In: HL = the first name's address in video RAM; Width = how many; carry = set for the next line, clear for the one
;;   before
;; Out: HL = the address that it read
;; Keeps: BC, DE
MoveNames = $510E

;; Finds the byte of a point in <PatternBuffer>.
;; In: D = its row; C = its X
;; Out: HL = the byte's address; D = its column in the byte
;; Keeps: BC, E
FindBufferByte = $5137

;; Reads places of a line, points and colors, to memory.
;; In: HL = the first pattern's address in video RAM; DE = a buffer as <PatternBuffer>; B = how many places
;; Keeps: BC, DE
ReadCells = $514A

;; Writes places of a line, points and colors, from memory.
;; In: HL = the first pattern's address in video RAM; DE = a buffer as <PatternBuffer>; B = how many places
;; Keeps: BC, DE
WriteCells = $5160

;; Copies places in video RAM, points and colors.
;; In: HL = the first pattern's address; DE = that of the place it goes to; B = how many
;; Keeps: AF, BC, DE, HL
CopyCells = $5176

;; Copies 8 bytes for each place in video RAM.
;; In: HL = the address; DE = where they go; B = how many places
;; Out: B = 0; HL, DE = the addresses after them
CopyCellBytes = $5193

;; Clears <PatternBuffer>.
;; In: A = the color
;; Keeps: AF, BC, HL
ClearRowBuffer = $51BA

;; Fills memory.
;; In: HL = the address; B = how many bytes, 0 for 256; A = the byte
;; Out: B = 0; HL = the address after them
;; Keeps: A, DE
FillBytes = $51CC

;; Draws a line to the right in <PatternBuffer>.
;; In: A = the color; B = its row; C = the first X; E = the last
;; Keeps: AF, HL
DrawRowLine = $51D1

;; Draws filled boxes in <PatternBuffer>.
;; In: A = the color; B, C = the first's top and left side; D, E = their height and width less 1; H = how many;
;;   L = how far apart they are
DrawRowBoxes = $5212

;; Changes the background's color in a box in <PatternBuffer>, whose sides are at the edges of the places.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
;; Out: carry = set if it isn't in the buffer
ColorRowBox = $522B

;; Draws a filled box in <PatternBuffer>.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
FillRowBox = $5268

;; Draws a character's points in <PatternBuffer>.
;; In: A = the color; B = the character; C = the left side's X
;; Keeps: AF, BC
DrawRowCharacter = $527E

;; Draws text in <PatternBuffer>.
;; In: A = the color; HL = the text; B = its characters; D = the first's X; C = how far apart they are
;; Out: B = 0; HL = the address after the text
;; Keeps: AF, C
DrawRowText = $52D0

;; Runs one operation of a line's drawing program.
;; In: DE = its address
;; Out: DE = the address of the next; A = its `RowDrawing`, zero = set at the end and for a link
RunRowStep = $52E4

;; The routines of the `RowDrawing` operations from <RowDrawing::LINE> on. Each has the color in A and the address after
;; it in DE.
RowDrawingRoutines = $52FE

;; Does <RowDrawing::LINE>.
RunRowLine = $530C

;; Does <RowDrawing::BOXES>.
RunRowBoxes = $531A

;; Does <RowDrawing::COLOR>.
RunRowColor = $532B

;; Does <RowDrawing::FILL>.
RunRowFill = $5336

;; Does <RowDrawing::DIM_TEXT>.
RunRowDimText = $5341

;; Does <RowDrawing::TEXT>.
RunRowText = $534C

;; Goes on after the last byte read. It is also the routine of <RowDrawing::NOTHING>.
SkipRowByte = $5359

;; Draws a line of a screen in <PatternBuffer>.
;; In: DE = its drawing program; RowPointer = its `Row`, which says if it is dimmed
DrawRow = $5360

;; Checks if a line of the settings has no effect now, so that it is dimmed.
;; In: RowPointer = the `Row`
;; Out: carry = set if it is dimmed
CheckDimmed = $5384

;; Checks <ROW_DUAL>. This and the next five go to <DimRow>, which doesn't return to <CheckDimmed>, if the line is
;; dimmed.
CheckDual = $53B8

;; Checks <ROW_SECOND>.
CheckSecond = $53C0

;; Checks <ROW_OWN_CLOCK>.
CheckOwnClock = $53CE

;; Checks <ROW_SINGLE>.
CheckSingle = $53D6

;; Checks <ROW_THIRD>.
CheckThird = $53DD

;; Checks <ROW_FOURTH>.
CheckFourth = $53E5

;; Ends <CheckDimmed> for a line that is dimmed.
DimRow = $53ED

;; Moves on to the line that a scroll brings on the screen.
;; In: carry = set for the one before the first shown, clear for the one after the last
;; Out: carry = set if there is none; otherwise DE = the line's drawing program and RowPointer = its `Row`
StepRows = $53F2

;; Checks if there is a line after one.
;; In: A = the line
;; Out: A = the next line; carry = set if there is none
;; Keeps: BC, DE, HL
CheckNextRow = $542B

;; Scrolls the list up by a line of places. The new last line is in <PatternBuffer>.
;; Keeps: AF, BC, DE, HL
ScrollUp = $5435

;; Reads the names of a line of the list to <ValueText>.
;; In: HL = the first name's address in video RAM
;; Keeps: DE, HL
ReadNames = $5485

;; Writes <PatternBuffer> to a line of the list.
;; In: HL = the first pattern's address in video RAM
WriteRowBuffer = $548E

;; Writes the names in <ValueText> to a line of the list.
;; In: HL = the first name's address in video RAM
WriteNames = $54A7

;; Gives what the block routines take for the names of a line.
;; Out: B = how many; DE = their address
GetNameBuffer = $54AD

;; Scrolls the list down by a line of places. The new first line is in <PatternBuffer>.
;; Keeps: AF, BC, DE, HL
ScrollDown = $54B6

;; Scrolls the list up to show the setting after the last one shown, if there is one: a line of places that is clear and
;; one with the setting.
;; Keeps: AF
ShowNextRow = $5507

;; Scrolls the list down to show the setting before the first one shown, if there is one.
;; Keeps: AF
ShowPreviousRow = $5525

;; Clears the list and draws its lower edge.
;; Keeps: AF
ClearRows = $5548

;; Shows the first 8 settings of the list, or fewer.
;; Keeps: RowPointer, PointerY
FillRows = $555D

;; Moves a sprite to its first place.
;; In: A = the sprite
;; Keeps: A, BC, DE, HL
PlaceSprite = $557D

;; The first places of the sprites: the X and the Y.
SpritePlaces = $558F

;; Shows a sprite in its color.
;; In: A = the sprite
;; Keeps: AF, BC, DE, HL
ShowSprite = $55A7

;; Makes a sprite transparent.
;; In: A = the sprite
;; Keeps: AF, BC, DE, HL
HideSprite = $55BA

;; The sprites' colors and patterns.
SpriteLooks = $55E3

;; Shows the pointer, and starts its blinking.
;; Keeps: AF, BC, DE, HL
ShowPointer = $55FB

;; Hides the pointer.
;; Keeps: AF, BC, DE, HL
HidePointer = $5611

;; Finds a line's `Row`.
;; In: A = the line
;; Out: RowPointer = HL = its address
;; Keeps: A, BC
FindRow = $5624

;; Moves the pointer to the setting above, and scrolls the list if it isn't on the screen.
MovePointerUp = $5634

;; Moves the pointer to the setting below, and scrolls the list if it isn't on the screen.
MovePointerDown = $5679

;; Marks a key that goes down on the picture of the keyboard, or takes its mark away.
;; In: D = the key, with bit 7 set for one that goes down
;; Keeps: HL
MarkKey = $56C5

;; Takes a free mark for a key.
;; In: D = the key
;; Out: carry = set if it has one or none is free; otherwise A = the mark, 0 to 7
;; Keeps: DE
TakeKeyMark = $5705

;; The place of each key of an octave on the picture: its X in the keyboard's first octave, and its Y, which is higher
;; for a black key. An X can be less than 0.
KeyPlaces = $5726

;; Takes the mark of a key away.
;; In: D = the key
;; Keeps: HL
UnmarkKey = $5746

;; Shows a mark of a key.
;; In: A = the mark, 0 to 7; B, C = its Y and X
;; Keeps: AF, BC, DE, HL
ShowKeyMark = $575D

;; Hides a mark of a key.
;; In: A = the mark, 0 to 7
;; Keeps: AF, BC, DE, HL
HideKeyMark = $576D

;; Hides the marks of all keys.
;; Keeps: AF, HL
HideKeyMarks = $5780

;; Changes the value of a line of the settings, and draws it in <PatternBuffer>.
;; In: RowPointer = the line's `Row`; B = how much to add, negative to go down, or 0 only to show it
ChangeValue = $5794

;; Raises a value up to the largest.
;; In: A = the value; B = how much; IX = the `Row`
;; Out: C = the new value
;; Keeps: AF, B, DE, HL
RaiseValue = $57C2

;; Lowers a value down to 0.
;; In: A = the value; B = how much, as a negative number; IX = the `Row`
;; Out: C = the new value
;; Keeps: B, DE, HL
LowerValue = $57DB

;; Draws a value by its `ValueKind`.
;; In: C = the value; HL = its address in <Settings>; IX = the `Row`
ShowValue = $57EC

;; The routines of the `ValueKind` numbers. Each has the value in A and C and the address of its `Row` in IX.
ValueRoutines = $57FC

;; Draws the name of the chords' voice: none, or one of the ROM's.
;; In: A, C = the value
ShowChordVoice = $581A

;; Draws the name of the bass's voice.
;; In: A, C = the value
ShowBassVoice = $581E

;; Draws a voice's number and name, of the ROM's voices or the user's by <Options>.
;; In: A = the value
ShowVoice = $5833

;; Clears the value's text, and its points in <PatternBuffer>.
;; Out: HL = <ValueText>'s address
ClearValueText = $585F

;; Draws the name of a rhythm.
;; In: A = the value
ShowPattern = $587F

;; The names of the rhythms, 6 characters each.
PatternNames = $589A

;; Draws the MIDI channel of the poly mode's first voice, and how many notes the FM unit plays for it.
;; In: A = the value
ShowChannel1 = $58BE

;; What follows the count.
NotesText = $58F6

;; Draws the MIDI channel of the solo mode.
;; In: A = the value
ShowChannel = $58FC

;; What follows the channel: the solo mode plays one note with two voices.
SoloNotesText = $590B

;; Puts the number of a MIDI channel in the value's text.
;; In: A = the value: the channel less 1, or <NO_CHANNEL>
;; Out: HL = the address of the sixth character
PutChannel = $5915

;; Draws the tuning, with a place of the slider for five steps.
;; In: A = the value
ShowTuning = $592E

;; Draws the choices of a setting with the chosen one lit.
;; In: C = the value; IX = the `Row`
ShowChoice = $5937

;; Draws a slider's mark.
;; In: A = the value; bit 7 makes the mark two places wide, but no value has it
ShowSlider = $5981

;; Draws a level as a bar.
;; In: A = the value
ShowLevel = $5998

;; Draws <LevelBar> with no value, and gets it ready for the value.
;; In: A = the value
;; Out: zero = set for 0; otherwise A = the bar's right side, IY = the program in <TextBuffer> with it
ClearBar = $59A3

;; Runs the routine of a line of the settings.
;; In: RowPointer = the line's `Row`
;; Keeps: IX, IY
ApplySetting = $59CB

;; The routine of each setting in `Setting`. Each has the value in A and C, its address in DE, its own address in HL,
;; and the `Midb` in IY.
SettingRoutines = $59FA

;; Sets the chords' voice.
;; In: A, C = the value
SetChordVoice = $5A52

;; Sets the bass's voice.
;; In: A, C = the value
SetBassVoice = $5A58

;; Sets the solo mode's first voice.
SetFirstVoice = $5A67

;; Sets its second voice.
SetSecondVoice = $5A6E

;; Shows the settings of the low frequency oscillator, which a voice may have changed, on the solo screen.
TakeSoloOscillator = $5A78

;; The lines of the oscillator's settings, for <ShowAndApply>.
SoloOscillatorRows = $5A81

;; Sets the poly mode's first voice.
SetPolyVoice1 = $5A86

;; Shows the settings of the low frequency oscillator on the poly screen.
TakePolyOscillator = $5A9D

;; The lines of the oscillator's settings, for <ShowAndApply>.
PolyOscillatorRows = $5AA6

;; Sets the volume of the accompaniment's four instruments.
SetRhythmVolume = $5AAB

;; Sets the volume of the poly mode's second voice.
SetPolyVolume2 = $5ABC

;; Sets the volume of an instrument.
;; In: HL = the address of the value; B = the instrument
SetLevel = $5ACE

;; Sets the volume of the solo mode.
SetSoloVolume = $5AD9

;; Sets the volumes of the solo mode's two voices, by the balance.
SetBalance = $5AE5

;; Sets the volume of one of them.
;; In: B = its instrument; HL = how much each place of the balance takes from its volume
SetBalancedVolume = $5AF2

;; The volumes for the driver.
VolumeLevels = $5B04

;; What the balance takes from the first voice's volume.
FirstVoiceCuts = $5B12

;; And from the second's.
SecondVoiceCuts = $5B1F

;; Sets the rhythm's pattern.
;; In: C = the value
SetRhythm = $5B2C

;; Sets the tempo, the time between the interrupts of clock B.
;; In: A = the value; IY = the `Midb`
SetTempo = $5B30

;; Sets if the music keyboard's lower keys choose chords.
;; In: C = the value
SetChordKeys = $5B38

;; Chooses the parts of the accompaniment: only the percussion, unless it is on and there are chords from the keyboard
;; or the recorder.
;; In: A = <RHYTHM_ENABLED> if it is on, or 0
ChooseParts = $5B57

;; Sets the play mode: gives the voices their channels and applies the settings that depend on it.
SetPlayMode = $5B72

;; The lines to show, and those to apply: for <ShowAndApply>.
PlayModeRows = $5B83

;; Gives the poly mode's instruments the sound chip's channels: all to the first voice, but two to each other voice that
;; has a MIDI channel, and in split and dual mode the first and the second
;; voice share the rest equally.
;; In: A = the play mode
AssignPolyChannels = $5B90

;; Sets the sustain of the poly mode's first voice, and of the second if the play mode isn't single.
SetPolySustain = $5BEB

;; Sets the sustain of the solo mode's two voices.
SetSustain = $5BFC

;; Sets an instrument's sustain.
;; In: HL = the address of the value; B = the instrument, 0 or 1
SetInstrumentSustain = $5C06

;; Sets the speed of the solo mode's portamento.
SetPortamentoRate = $5C20

;; The times of the portamento for the driver.
PortamentoTimes = $5C4C

;; Sets if the solo mode's portamento is full or only for tied keys.
;; In: C = the value
SetPortamentoMode = $5C59

;; Sets it for one instrument.
;; In: B = the instrument; C = the value; IY = the `Idb`
SetInstrumentPortamento = $5C6A

;; Sets if the solo mode's tied keys share one trigger.
;; In: C = the value
SetTrigger = $5C7A

;; Sets it for one instrument.
;; In: B = the instrument; C = the value; IY = the `Idb`
SetInstrumentTrigger = $5C8B

;; Sets the detune of the poly mode's second voice, which only the dual mode has.
;; In: C = the value
SetPolyDetune = $5C9B

;; Sets the detune of the second voice.
;; In: C = the value, in 32nds of a semitone
SetDetune = $5CA6

;; Sets the octave of the first voice.
;; In: A = the value
SetFirstOctave = $5CB2

;; Sets the octave of the second voice.
;; In: A = the value
SetSecondOctave = $5CC8

;; Sets the transposition and the tuning of all instruments.
;; In: IY = the `Midb`
SetPitch = $5CCE

;; Sets if the recorder and the rhythm have the computer's clock or MIDI's.
;; In: C = the value
SetClock = $5CEA

;; Sets the solo mode's MIDI channel.
;; In: C = the value
SetChannel = $5D0F

;; Sets the MIDI channel of the poly mode's first voice.
;; In: C = the value
SetChannel1 = $5D14

;; The lines to show, and those to apply: for <ShowAndApply>.
ChannelRows = $5D2E

;; Shows lines of the settings again and applies others.
;; In: HL = the numbers of the lines to show and then of those to apply, each list with $FF at its end
ShowAndApply = $5D34

;; Runs the routine of a line.
;; In: A = its number
ApplyRow = $5D4E

;; Draws a line of the settings again, if it is on the screen.
;; In: A = its number
ShowRow = $5D5D

;; Changes the value of the line with the pointer, and applies it.
;; In: B = how much to add, negative to go down
ChangeChosenValue = $5DBA

;; Runs the program for one that uses the driver in operating mode 1.0, and returns to it. It can't use disks.
;;
;; It uses the driver's storage where it is, but clears it, and the event buffer as its memory (<FindRecordMemory>).
;; Errors: carry = set if there isn't enough memory
StartIn10 = $5DE0

;; Runs the program for `CALL MUSIC`, with all of the memory from $8000 on. It doesn't come back to BASIC.
StartFromBasic = $5DED

;; Runs the program for one that uses the driver in operating mode 2.0, as <StartIn10> does. It can use disks.
;; Errors: carry = set if there isn't enough memory
StartIn20 = $5E2A

;; Ends the program if it returns to its caller: the driver's storage is cleared and its clocks
;; stop.
Exit = $5E6C

;; Draws the screen's fixed parts, puts the sprites but the cursor's in their places and hides them, and reads the
;; beat's bytes into the pointer's variables.
DrawMonitor = $5E9C

;; Shows a list of the settings from its first line on, and applies all of them.
;; In: HL = the list, of `Row` structures; A = the number of its last line
ShowSettings = $5EB9

;; Sets <Modes>, and lights the boxes of the function keys for its bits.
;; In: A = the new modes
SetModes = $5EFF

;; Gives the next box of <ModeBoxes> the color of one that is on.
;; In: HL = the address of its entry
;; Out: HL = the address of the next
LightBox = $5F17

;; The boxes for the bits of <Modes>, bit 7's first.
ModeBoxes = $5F2E

;; Shows the solo screen, for F1.
ShowSoloScreen = $5F3E

;; Shows the poly screen, for F2.
ShowPolyScreen = $5F60

;; The routine of a key that does nothing.
IgnoreKey = $5FB2

;; The routines of the keys 0 to 31, whose codes are in <ComputerKeys>, on the screens of the settings.
SettingsKeys = $5FB3

;; Lowers the value by 10, for the left arrow with SHIFT.
LowerFast = $5FF3

;; Makes clock A's interrupts half as frequent while the screen changes. It leaves an address on the stack, where the
;; caller puts $80 to end that.
SlowClock = $6008

;; Moves the pointer up, for the up arrow.
PointUp = $6012

;; Moves it down, for the down arrow.
PointDown = $601A

;; Prints the screen, for HOME: shows the printer at F4, and the next one with each other HOME. HOME pressed
;; twice quickly prints, and STOP ends it.
AskToPrint = $6022

;; Shows the printer that is chosen.
ShowPrinter = $6063

;; Prints the screen, with F4 lit.
Print = $60A6

;; Shows the keys that are down on the picture of the keyboard, or no longer, for GRAPH.
SwitchKeyMarks = $60C3

;; Shows the ROM's version at F4 while TAB is down.
ShowVersion = $60D4

;; Chooses the split of the keyboard on the poly screen, for SELECT: the next key on the music keyboard is the first
;; voice's lowest. STOP ends it, and SELECT pressed twice quickly changes the voices with
;; <ChangeLibrary>. A note from MIDI for the first voice chooses the split too.
ChooseSplit = $60E1

;; Gives the two voices of the poly mode their keys, and shows the split.
;; Keeps: IX, IY
ApplySplit = $612E

;; Changes between the ROM's voices and the user's.
ChangeLibrary = $617B

;; The voices' lines of the solo screen, for <ShowAndApply>.
SoloVoiceRows = $61A2

;; Those of the poly screen.
PolyVoiceRows = $61A8

;; Shows what the interrupts changed: stops the recorder after its end, and draws the settings that changed through
;; MIDI.
ShowChanges = $61B2

;; Takes a byte that an interrupt sets, and clears it.
;; In: HL = its address
;; Out: A = the byte; interrupts are on
;; Keeps: BC, DE, HL
TakeByte = $61F8

;; Does what the interrupts asked for in <Requests>: stops the recorder, and shows an error of MIDI for a while.
CheckRequests = $61FE

;; The lines of the solo screen for the bits of <SoloChanges>, with bit 7 for a voice.
SoloRowsToShow = $6239

;; The lines of the poly screen for the bits of <PolyChanges>, with bit 6 for a voice.
PolyRowsToShow = $6241

;; Those for the bits of <MorePolyChanges>.
MorePolyRows = $6249

;; Shows the voice screen, for F3.
ShowVoiceScreen = $6251

;; The routine of a key that does nothing.
IgnoreVoiceKey = $628D

;; The routines of the keys 0 to 32 on the voice screen.
VoiceKeys = $628E

;; Changes which of the two voices the pointer chooses, for SELECT. SELECT pressed twice quickly changes the
;; library.
SwitchVoice = $62D0

;; Moves the pointer down.
PointDownVoices = $6318

;; Moves it up.
PointUpVoices = $6325

;; Moves it to the column at the right.
PointRightVoices = $6331

;; Moves it to the column at the left.
PointLeftVoices = $633F

;; Moves the pointer to a voice.
;; In: A = the voice; IY = <TextBuffer>'s address
PointVoice = $634A

;; Finds the pointer's place on the screen.
;; Out: B, C = its Y and X
FindPointedPlace = $6360

;; Finds the line and the column of the voice at the pointer.
;; Out: B = the line, 0 to 15; C = the column, 0 to 2
;; Keeps: DE, HL
SplitPointedVoice = $637A

;; Finds a voice's place on the screen.
;; In: A = the voice
;; Out: B, C = its Y and X
FindVoicePlace = $6386

;; Chooses the voice at the pointer, for RETURN and the space bar.
ChooseVoice = $638B

;; Shows the voices that are chosen, if they changed.
ShowChoices = $63DD

;; Takes a byte that an interrupt sets, as <TakeByte> does.
;; In: HL = its address
;; Out: A = the byte; interrupts are on
;; Keeps: BC, DE, HL
TakeChanges = $63FE

;; Shows the solo mode's voices.
ShowSoloChoices = $6404

;; Shows the poly mode's first two.
ShowPolyChoices = $6412

;; Gives the two voices that were chosen the color of the others.
ClearChoices = $6420

;; Colors the two voices that are chosen, or two halves of one.
;; In: D, E = the voices
ShowTwoChoices = $6430

;; Colors a voice's box.
;; In: A = the voice; B = the color
ColorVoice = $645C

;; Finds a voice's box, as <ColorBox> takes it.
;; In: A = the voice; B = the color
;; Out: A = the color, carry = clear; B, C, D, E = the corners
FindVoiceBox = $6462

;; Colors the upper half of a voice's box.
;; In: A = the voice; B = the color
ColorUpperHalf = $6474

;; Colors the lower half.
;; In: A = the voice; B = the color
ColorLowerHalf = $6480

;; Draws the voice screen: the numbers and names of the library's voices, with those that are chosen.
;; Keeps: IX, IY
ShowVoiceNames = $648C

;; Starts the clock from the beginning, for <MIDI_START>.
StartByMidi = $6563

;; Starts the clock. With MIDI's clock it starts only when MIDI does.
StartClock = $6572

;; Starts the clock from where it stopped, for <MIDI_CONTINUE>.
ContinueByMidi = $6583

;; Stops the clock, for <MIDI_STOP>.
StopByMidi = $658D

;; Stops the clock, and sends MIDI a stop and one more clock.
SendStop = $659C

;; Counts a clock of the computer: the routine for clock B's interrupts.
ClockByComputer = $65B1

;; Checks that the clock is the computer's and isn't held. If not, it returns to its caller's caller.
;; Out: HL = <RecorderClock>'s address
;; Keeps: BC, DE
CheckComputerClock = $65CA

;; Checks that the clock is MIDI's and isn't held. If not, it returns to its caller's caller.
;; Out: HL = <RecorderClock>'s address
;; Keeps: BC, DE
CheckMidiClock = $65D6

;; Returns to its caller's caller if the clock is MIDI's.
;; Keeps: BC, DE
SkipForMidiClock = $65E2

;; Sends MIDI a byte about the clock if it is the computer's.
;; In: C = the byte; HL = <RecorderClock>'s address
;; Keeps: HL
SendToMidi = $65EA

;; Gets the recorder ready to record, for DEL. INS starts it.
RecordKey = $65F5

;; Plays or records, for INS.
PlayKey = $660E

;; Stops the recorder, for STOP and wherever the monitor needs it to stand.
StopRecorder = $6634

;; Counts a clock for the recorder, if it is on and hasn't come to an end.
ClockRecorder = $6658

;; Starts the tracks again from the beginning, if the recorder is on.
RestartTracks = $6664

;; Checks if the recorder plays or records.
;; Out: zero = clear if it does
;; Keeps: BC, DE, HL
CheckRecorder = $6680

;; Holds the clock while something changes. No clocks are sent to MIDI.
;; Keeps: AF, BC, DE
HoldClock = $6686

;; Lets the clock count again. If it is the computer's, it is sent to MIDI.
;; Keeps: AF, BC, DE
ReleaseClock = $6690

;; Sets the tracks to their beginnings, to play or to record.
StartTracks = $66AC

;; Starts new tracks. The old ones are lost once something is recorded.
;; Keeps: IX
StartNewTracks = $66FA

;; Starts the second track.
;; In: HL = its address; DE = the bytes for it
StartSecondTrack = $6761

;; Starts the first track.
;; In: HL = its address; DE = the bytes for it
StartFirstTrack = $677A

;; Finds the bytes of a track that can be used, with some left for its end.
;; In: DE = its bytes
;; Out: HL = the bytes; DE = lost
;; Keeps: A, BC
FindTrackRoom = $6793

;; Ends what the recorder did: ends the notes that sound, or the tracks that were recorded.
EndTracks = $6799

;; Ends the notes and the chord of the tracks that play, or puts their ends in those that record.
EndNotes = $680C

;; Counts a clock for the tracks: plays the events that are due, or adds to the time until the next recorded.
ClockTracks = $682C

;; Counts a clock for a track that plays.
;; In: HL = the time until its next event; DE = that event's address
;; Out: HL, DE = the same after the clock
ClockTrack = $6871

;; Plays a track's events up to the next time.
;; In: HL = the address of the next event
;; Out: HL = the address after the time; DE = the time
PlayTrackEvents = $6882

;; The end of a track, for one that has come to its end.
EndOfTrack = $6900

;; Adds a clock to the time since the last events recorded. The time is recorded when it gets
;; large, but twice: <RecordMessage> and <RecordChord> put it before their event, which is the time too.
ClockNewTracks = $6901

;; Records an event in the first track, after the time since the last.
;; In: C, D, E = the event
RecordMessage = $6930

;; Records an event in the second track.
;; In: C, D, E = the event
RecordChord = $6966

;; Checks if the recorder records now.
;; Out: carry = set if it doesn't
;; Keeps: BC, DE
CheckRecording = $69A8

;; Puts an event in a track.
;; In: HL = the address; C, D, E = the event: with <TrackEvent::LONG_TIME>, DE is the time
;; Out: HL = the address after it; B = its bytes
PutTrackEvent = $69C2

;; Writes an event as it is in a track.
;; In: HL = the address; C, D, E = the event; B = 0
;; Out: HL = the address after it; B = its bytes
WriteEvent = $69D2

;; Stops the recorder and takes its tracks away.
ClearTracks = $6A3F

;; Puts an empty `TrackFile` before the tracks.
PutHeader = $6A4B

;; A `TrackFile` without tracks.
EmptyTrackFile = $6A58

;; Finds the size of the tracks with what is before them, for a file.
;; Out: HL = the size; carry = set if there is something else in the memory
;; Keeps: IX
CheckTrackFile = $6A78

;; Stops the recorder and packs its tracks for a file, for the start of the file screen.
;;
;; It packs them to an address 256 bytes lower, where <LayOutMonitor> leaves room, and moves them back.
;; Out: HL = their size with what is before them
;; Keeps: IX
PackTracks = $6A93

;; Finds the size of the tracks with what is before them.
;; In: IX = the `TrackFile`
;; Out: HL = the size; DE = lost
;; Keeps: A, BC
FindTracksSize = $6B1B

;; Copies the first track as it is in a file.
;; In: HL = its address; DE = where it goes; IX = the new `TrackFile`
;; Out: carry = set if there is no room
;; Keeps: IY
PackTrack = $6B2D

;; Goes on after <TrackEvent::FILLER>, in <PackEvents>.
SkipFiller = $6B4C

;; Copies events, for <PackTrack>.
;; In: IY = their address; DE = where they go; IX = the new `TrackFile`
;; Out: carry = set if there is no room
PackEvents = $6B4E

;; Puts the end of a key in the packed track.
;; In: C = the key; HL = the address of its count; DE = where the event goes; IY = the address of the next event to pack
;; Out: DE = the address after it, carry = clear; or carry = set if it would write over the events to pack
;; Keeps: BC, HL
PutKeyEnd = $6BAF

;; Copies a byte of the track and counts it in <TrackFile::FIRST_SIZE>.
;; In: IY = its address; DE = where it goes
;; Out: IY, DE = the next addresses
;; Keeps: BC, HL
CopyTrackByte = $6BDB

;; Takes the tracks of a file that was read into the recorder's memory.
;; Out: carry = set if it has another type; there are no tracks then
;; Keeps: IX
TakeTrackFile = $6BF2

;; Turns the accompaniment on or off on the solo screen, for F5.
SwitchRhythm = $6C84

;; Turns the accompaniment on while the recorder is on or starts.
EnableWithRecorder = $6CAA

;; Turns the accompaniment on. It starts with the clock, or with the first key or chord.
EnableRhythm = $6CB0

;; Turns the accompaniment off, and stops the clock unless the recorder needs it.
DisableRhythm = $6CD6

;; Counts a clock for the rhythm, if it is on and has started.
ClockRhythmIfOn = $6D0A

;; Starts the rhythm's pattern again, if it is on.
RestartRhythm = $6D16

;; Checks that the accompaniment is on, on the solo screen, and that the recorder isn't at its end. If not, it returns
;; to its caller's caller.
;; Keeps: BC, DE, HL
CheckRhythm = $6D1C

;; Stops the accompaniment's notes when MIDI stops the clock.
StopRhythmNotes = $6D2F

;; Starts a rhythm that waits for a note of the keyboard or of MIDI. While the recorder plays, only its notes count.
StartByNote = $6D32

;; Starts one that waits for a note of the recorder's track.
StartByTrackNote = $6D38

;; Starts one that waits for a chord of the keyboard.
StartByChord = $6D3E

;; Starts one that waits for a chord of the track.
StartByTrackChord = $6D44

;; Checks if the recorder plays.
;; Out: zero = set if it does
;; Keeps: BC, DE, HL
CheckPlaying = $6D4A

;; Starts the rhythm if it waits for a note.
;; Keeps: BC, DE, HL
StartWaiting = $6D52

;; Counts a clock for the rhythm, which takes every other one, and shows its beats: the mark is on in the first quarter
;; of the pattern's measures.
ClockBeat = $6D86

;; Starts the rhythm's pattern from its first step.
StartPattern = $6DAC

;; Stops the notes of the chords, the bass and the percussion.
StopAccompaniment = $6DB8

;; Shows the beat's mark, or takes it away, if that changed.
ShowBeat = $6DC6

;; Starts MIDI again, without notes and without errors.
RestartMidi = $6DE1

;; Stops the notes of all MIDI channels that the program plays.
StopMidiNotes = $6DF1

;; Leaves out the messages from $FD on, which the program doesn't use: the routine for each MIDI byte as it comes.
;; In: C = the byte
;; Out: carry = set to leave it out
;; Keeps: BC, DE, HL
FilterMidiByte = $6E03

;; Takes the MIDI bytes that have come: the routine for received MIDI.
TakeMidiBytes = $6E07

;; Takes a byte of a MIDI message and does the message when it is complete.
;; In: D = the byte
TakeMidiByte = $6E20

;; Sends a message to MIDI: notes and the stop of all notes, on channel 1.
;; In: C, D, E = the message
SendMessage = $6ED3

;; The sustain pedal up and a stop of all notes.
AllOffMessages = $6EFC

;; Stops all notes of a source.
;; In: A = the `EventSource`
StopSource = $6F02

;; Ends the chord of a source.
;; In: A = the `ChordSource`
EndChord = $6F09

;; Plays a chord on the solo screen, and records one of the keyboard. It starts a rhythm that waits.
;; In: A = the `ChordSource`; C, D, E = the chord as a MIDI message
SendChord = $6F10

;; The <ChordRoutines> for each `ChordSource`, a bit for each.
ChordTargets = $6F24

;; The routines for the bits from 0 on.
ChordRoutines = $6F2C

;; Plays, records and sends a MIDI message, whatever its source needs.
;; In: A = the `EventSource`; C = the status byte without its channel; D, E = the data bytes
SendEvent = $6F3C

;; Checks that a message is one that <SendEvent> knows.
;; In: C, D = the message
;; Out: carry = set if not
;; Keeps: A, C, DE, HL
CheckEvent = $6F66

;; Finds what a source's messages need on this screen.
;; In: A = the `EventSource`
;; Out: A = a bit for each of the <EventRoutines>; HL = their address
;; Keeps: C, DE
FindEventRoutines = $6F8F

;; Starts a rhythm that waits, for a chord that starts.
;; In: B = the `ChordSource`; E = 0 for a chord that ends
;; Keeps: BC, DE
StartRhythmByChord = $6FB6

;; Starts a rhythm that waits, for a note that starts or another message with a value.
;; In: B = the `EventSource`; E = 0 for a note that ends
;; Keeps: BC, DE
StartRhythmByNote = $6FC4

;; Records a message, and keeps its key for the choice of the split.
;; In: C, D, E = the message
RecordNote = $6FD7

;; The <EventRoutines> for each `EventSource`, a bit for each: 0 plays it in the solo mode, 1 to 4 with a voice of the
;; poly mode, 5 records it and 6 sends it.
EventTargets = $6FE7

;; The routines for the bits from 0 on.
EventRoutines = $6FEF

;; The routine for the driver's errors. It was meant to stop the notes of a queue that is full, and with queue 0 to
;; clear the marks on the keyboard's picture, but its test is the wrong way round: a full queue does nothing, and the
;; other errors stop the queue whose number they have in bits 0 to 3.
;; In: A = <TRAP_ERROR>; D = the error, with the queue in bits 0 to 3
TakeError = $6FFF

;; Links the music keyboard again, with chords from its lower keys if the solo screen wants them, and ends its notes.
LinkMusicKeyboard = $7017

;; Plays a key of the music keyboard or a chord: the routine for the keyboard.
;; In: A = <TRAP_KEY> or <TRAP_CHORD>; D, E = the key as in a queue; C = the chord
TakeKeyboardTrap = $703D

;; Forgets the keys in <KeyRing>, so that all marks of the keyboard's picture go. Interrupts are on after it.
ClearKeyRing = $7060

;; Puts a key in <KeyRing> for the keyboard's picture. All are forgotten if it is full.
;; In: D = the key, with bit 7 set for one that goes down
PutKey = $706F

;; Takes a key from <KeyRing>.
;; Out: carry = clear if there is none, or if the ring is full, until <PutKey> clears it; otherwise A = 0 and D = the
;;   key, or A = $FF if all marks are to go
TakeKeyFromRing = $7095

;; The address in BASIC's ROM of its routine that finds a file on the cassette. It is not one of the documented entries.
FIND_TAPE_FILE = $70B8

;; Shows the keys that went down or came up on the keyboard's picture.
ShowKeys = $70CF

;; Plays a chord with the accompaniment.
;; In: C, D, E = the chord as a MIDI message
PlayAccompanimentChord = $70E5

;; Does a message in the solo mode.
;; In: C, D, E = the message
PlaySolo = $70F3

;; Does a message with the poly mode's first voice.
;; In: C, D, E = the message
PlayPoly1 = $7189

;; The bits of <PolyChanges> for the four voices.
VoiceChanges = $71C4

;; Sets a poly voice's volume by MIDI.
;; In: B = the instrument; E = the volume, 0 to 127
SetPolyVolume = $71C8

;; The bits of <PolyChanges> for the four volumes.
VolumeChanges = $71F0

;; Sets a poly voice's sustain by MIDI. The screen shows the first voice's.
;; In: B = the instrument; E = 0 or 127
SetPolySustainByMidi = $71F4

;; Stops a poly voice's notes.
;; In: B = the instrument
StopPolyNotes = $7208

;; Puts a note in an instrument's queue.
;; In: B = the queue; C, D, E = the note as a MIDI message
PlayNote = $720C

;; Loads a voice by MIDI, if there is one with the number.
;; In: B = the instrument; C = the voice; HL = the address of its setting
SetVoiceByMidi = $7220

;; Reads a switch's value from MIDI. For one that is neither on nor off, it returns to its caller's caller.
;; In: E = the value
;; Out: C = 1 for 127, 0 for 0
;; Keeps: B, DE, HL
ReadSwitch = $7228

;; Takes the monitor's interrupt routines away and stops all that sounds, before a screen changes or a file is used.
PauseMonitor = $7233

;; Stops everything, and gives the driver the monitor's interrupt routines.
ResumeMonitor = $7267

;; The routines for the driver's vectors, from <Midb::INTERRUPT_VECTOR>, which gets none, to <Midb::ERROR_TRAP>.
MonitorVectors = $728C

;; Counts the time, scans the music keyboard and plays the queues: the routine for clock A's interrupts.
;; In: A = 0 as the driver calls it; with another value, it only counts the time
TakeClockA = $729C

;; Counts <KeyWait> down and scans the computer's keyboard: the routine for the video chip's interrupts.
;; In: A = 0 as the driver calls it; with another value, it doesn't scan
TakeVideoInterrupt = $72C4

;; Shows the pointer or hides it when it is time.
BlinkPointer = $72D3

;; Shows the file screen, for F4.
ShowFileScreen = $72F2

;; The routine of a key that does nothing.
IgnoreFileKey = $7340

;; The routines of the keys 0 to 31 on the file screen. The others are characters of the name.
FileKeys = $7341

;; Draws the file screen in place of the settings.
DrawFileScreen = $7381

;; Draws a line and scrolls it in at the bottom of the screen.
;; In: DE = its `RowDrawing` program
ScrollInRow = $73DE

;; Takes a menu and its choice for the keys.
;; In: A = the `FileMenuKind`
;; Out: carry = set if it has no list of choices
;; Keeps: A
SelectMenu = $73EB

;; The choices of each `FileMenuKind`, 0 for none.
MenuChoices = $745A

;; The devices: the program that shows each and the routine that takes it.
DeviceChoices = $7462

;; The operations, in the order of `FileOperation`.
OperationChoices = $746E

;; Takes a cassette as the device.
ChooseCassette = $7482

;; Takes the data cartridge.
ChooseCartridge = $7486

;; Takes a disk.
ChooseDisk = $748A

;; Takes the operation that loads tracks.
ChooseLoad = $7491

;; Takes the one that saves them.
ChooseSave = $7495

;; Takes the one that loads voices.
ChooseLoadVoices = $74A8

;; Takes the one that deletes a file.
ChooseKill = $74B5

;; Takes the one that shows a disk's files.
ChooseFiles = $74BD

;; Gives the name the extension of the task: for tracks or voices on a disk.
ShowExtension = $74C5

;; Puts the box and the pointer at a name of the directory.
;; In: D, E = its Y and X, from <FindNamePlace>
SetDirectoryBox = $74F2

;; Moves the pointer to the menu.
MoveToMenu = $750C

;; Moves the cursor to its place in the name.
;; Keeps: DE, HL
MoveNameCursor = $7516

;; Puts a character in the name, if the pointer is there.
;; In: A = the character
TypeCharacter = $752E

;; Deletes a character of the name, for BS.
DeleteCharacter = $755F

;; Shows the name, in the colors of the pointer's menu if that is the name or the directory.
ShowName = $75B4

;; Shows the pointer in place of the name's cursor.
;; Keeps: AF
UsePointer = $75E4

;; Shows the name's cursor in place of the pointer.
;; Keeps: AF
UseCursor = $75F1

;; Draws the line of a menu that has a title in <PatternBuffer>.
;; In: A = the `FileMenuKind`
;; Out: carry = set for the name, and for the directory, which has no title
;; Keeps: A
DrawMenu = $7601

;; Takes the menu's choice and draws its line again.
;; Keeps: A
ShowNewChoice = $763C

;; Takes a menu and draws its line again.
;; In: A = the `FileMenuKind`
;; Keeps: A
ShowMenu = $7641

;; Finds the place of a name of the directory on the screen.
;; In: A = its number, 1 to <DIRECTORY_NAMES>
;; Out: D, E = its Y and X
;; Keeps: AF, BC, HL
FindNamePlace = $7668

;; Shows a name of the directory as the chosen one. Nothing in the ROM calls it.
ShowChosenName = $7685

;; Clears the message.
ClearMessage = $76A2

;; Shows a message in place of the last.
;; In: A = the `FileMessage`
ShowMessage = $76A8

;; Gives the box of the menu that the pointer comes to a light color.
;; Keeps: AF
LightMenu = $76BF

;; Does it again after the box was drawn.
;; Keeps: AF
LightMenuAgain = $76CB

;; Gives the box of the menu that the pointer leaves its own color.
;; Keeps: AF
DimMenu = $76D3

;; Finds what the chosen operation is with the chosen device.
;; Out: A = the `FileTask`, carry = set if it isn't possible; B = the device's choice, C = the `FileOperation`
;; Keeps: DE, HL
FindTask = $76E2

;; The `FileTask` of each `FileOperation` with a cassette, the data cartridge and a disk.
FileTasks = $76FE

;; Takes the menu's next choice that is possible, and after the last the first.
NextChoice = $7712

;; Takes the choice before, and before the first the last.
PreviousChoice = $772F

;; Takes the next choice, moves right in the name or to the next column of the directory, for the right arrow.
RightKey = $774B

;; Takes the choice before, or moves left, for the left arrow.
LeftKey = $7777

;; Goes to the menu above, or to the name above in the directory, for the up arrow.
UpKey = $77A4

;; Goes to the menu below, or to the name below in the directory, for the down arrow.
DownKey = $781A

;; Does the operation, for RETURN.
DoFileKey = $785E

;; The `FileMenu` structures, in the order of `FileMenuKind`.
FileMenus = $7908

;; Draws the choice of the device or the operation in its line.
DrawChoice = $7940

;; Clears the name and draws it in its line.
DrawEmptyName = $7947

;; The line of the menu of the devices.
DeviceTitle = $7963

;; The line of the choice of a cassette.
CassetteText = $7974

;; The line of the choice of the data cartridge.
CartridgeText = $7981

;; The line of the choice of a disk.
DiskText = $798F

;; The line of the menu of the operations.
OperationTitle = $7998

;; The line of the choice to load voices.
LoadVoicesText = $79AC

;; The line of the choice to load tracks.
LoadText = $79C0

;; The line of the choice to save them.
SaveText = $79CB

;; The end of the last two.
EventDataText = $79D3

;; The line of the choice to delete a file.
KillText = $79E3

;; The line of the choice to show a disk's files.
FilesText = $79F3

;; The line of the name.
NameTitle = $79FD

;; The upper part of the box for the messages.
MessageBoxTop = $7A11

;; Its lower part.
MessageBoxBottom = $7A18

;; A line of the directory without names: the edges of its two columns.
DirectoryLine = $7A1F

;; The box of the device's choice.
DeviceBox = $7A3A

;; The box of the operation's.
OperationBox = $7A40

;; The box of the name.
NameMenuBox = $7A46

;; The box of a name in the directory. <SetDirectoryBox> puts it in its place.
DirectoryBox = $7A4C

;; The clear box of the name while the pointer is in it or in the directory.
LitNameBox = $7A52

;; The clear box of the name otherwise.
ClearNameBox = $7A58

;; Clears the directory's two columns.
ClearDirectoryBoxes = $7A5E

;; Clears the message.
ClearMessageBox = $7A6B

;; The messages for each `FileMessage`.
FileMessages = $7A71

;; Each message is one operation of `Drawing`.
CompleteMessage = $7A87

;; The message of <FileMessage::WRITE_PROTECT>.
WriteProtectMessage = $7A96

;; The message of <FileMessage::NOT_READY>.
NotReadyMessage = $7AA8

;; The message of <FileMessage::IO_ERROR>.
ErrorMessage = $7AB9

;; The message of <FileMessage::DISK_FULL>.
DiskFullMessage = $7AC7

;; The message of <FileMessage::NO_DEVICE>.
NoDeviceMessage = $7AD5

;; The message of <FileMessage::NOT_FOUND>.
NotFoundMessage = $7AEA

;; The message of <FileMessage::BAD_NAME>.
BadNameMessage = $7AFD

;; The message of <FileMessage::TOO_BIG>.
TooBigMessage = $7B0F

;; The message of <FileMessage::NOTHING>.
NoMessage = $7B20

;; The message of <FileMessage::BAD_TYPE>.
BadTypeMessage = $7B21

;; The message for a file on a cassette that has another name. <ShowSkipped> puts the name in.
SkipMessage = $7B33

;; The extension of a file of voices.
UserVoiceExtension = $7B48

;; The extension of a file of tracks.
TrackExtension = $7B4B

;; The name of every file of tracks on a cassette, with an extension of three spaces, for the request.
TapeTrackName = $7B4E

;; Loads or saves a file, for the `FileMenu` of the operations.
TransferFile = $7B59

;; Finds the message for an error with a cassette or the data cartridge.
;; In: A = the `FileDevice`; C = the error
;; Out: B = the `FileMessage`
;; Keeps: AF, C, DE, HL
FindTapeError = $7BFA

;; Finds the message for an error with a disk.
;; In: C = the error; D = what the driver was doing, as in <FileBlock::ERROR_PLACE>
;; Out: B = the `FileMessage`
;; Keeps: AF, C, DE, HL
FindDiskError = $7C0A

;; Deletes a file of a disk, and shows the directory's names that were on the screen again, or the first ones.
KillFile = $7C30

;; Shows a disk's files, 20 at a time.
ShowFiles = $7CA6

;; Checks if the tracks that were read from a cassette have the name that was typed. An empty name fits all.
;; Out: carry = clear if they have, and <TypedName> = the file's name; otherwise carry = set, A = 1 for another name or
;;   2 for something else than tracks
CheckTracksName = $7CE6

;; Checks if the voices that were read have the name that was typed. An empty name fits all.
;; Out: carry = set if not
CheckVoicesName = $7D31

;; Asks if an operation is wanted.
;; Out: carry = set for yes; the question is gone for no
AskSure = $7D61

;; The question, with its length before it.
SureText = $7D76

;; Asks if more names are wanted.
;; Out: carry = set for yes
AskNext = $7D7D

;; That question.
NextText = $7D8F

;; Shows a question, waits for a key, and shows a Y or an N for it.
;; In: HL = the question, with its length before it; D, E = its Y and X
;; Out: carry = set for yes
AskYesNo = $7D96

;; The keys for yes, with a 0 at the end.
YesKeys = $7DC3

;; Waits for a key.
;; In: HL = the keys for yes, with a 0 at the end
;; Out: carry = set if it is one of them
WaitAnswer = $7DC7

;; Shows the name of a file on a cassette that isn't the one wanted.
ShowSkipped = $7DDB

;; Clears the names of the directory from the screen.
ClearDirectory = $7E15

;; Starts without a directory and with an empty name.
StartDirectory = $7E1B

;; Clears the names of the directory in memory.
ClearNames = $7E37

;; Fills <DirectoryBlock> in for all files.
ClearFileControl = $7E46

;; Calls MSX-DOS.
;; In: C = the `Dos` function; DE = the file control block, or the address for <Dos::SET_TRANSFER>
;; Out: A = 0, or $FF if there is no such file, or a `FileMessage` for an error of the disk
;; Keeps: IX, IY
DoDiskFunction = $7E5F

;; Finds the name with the number <DirectoryPlace> in memory.
;; Out: HL = its address
FindDirectoryName = $7E89

;; Takes that name as the file's.
TakeDirectoryName = $7E97

;; Fills <DirectoryBlock> in for the file's name.
SetFileControl = $7EA3

;; Deletes the file with the name on a disk.
;; Out: carry = set for an error, with A as from <DoDiskFunction>, and 6 for a file that isn't there
DeleteFile = $7EBA

;; Calls the timer's hook 512 times without the wait for its interrupts, so that a disk interface that counts them there
;; stops its drive's motor. Without a disk interface it does nothing.
;; Keeps: AF
StopMotor = $7ED0

;; Reads the first names of a disk's directory.
;; Out: carry, A = as from <ReadNextNames>
ReadFirstNames = $7EE9

;; Reads the next names of a disk's directory, and shows them if <ShowNames> says so.
;; Out: carry = clear if the screen is full; otherwise carry = set, and A as from <DoDiskFunction>
ReadNextNames = $7EED

;; Finds a name in a disk's directory.
;; In: A = 0 for the first, otherwise the next
;; Out: A = as from <DoDiskFunction>
SearchName = $7F3F

;; Puts the name that was found in the list, with a point, and shows it if <ShowNames> says so.
;; Out: carry = set if the list is full
TakeName = $7F4D

;; The rest of the ROM. The computer sees nothing from $7F80 on, and the unit's registers from $7FF0 to $7FF7.
UnusedEnd = $7F7F

;; Where the storage goes when BASIC starts the program.
BASIC_STORAGE = $8000

;; Where the user's voices go then.
BASIC_VOICES = $8780

;; Where the recorder's buffer goes.
BASIC_EVENTS = $93A0

;; The address of a word with the address of the disk BASIC's error routine.
DiskErrorVector = $F323

;; The number of disk drives, 0 without a disk interface.
DiskDrives = $F347

;; The entry of MSX-DOS's functions for programs of BASIC and cartridges.
DOS_ENTRY = $F37D

;; Reads a byte in the slots A selects.
;; Also: RDPRIM (MSXTDB)
ReadPrimary = $F380

;; Writes E in the slots A selects.
;; Also: WRPRIM (MSXTDB)
WritePrimary = $F385

;; Calls the routine at IX in the slots A selects.
;; Also: CLPRIM (MSXTDB)
CallPrimary = $F38C

;; The name of a cassette's file for BASIC.
;; Also: FILNAM (MSXTDB)
FileName = $F866

;; Bit 0 while a program loads; bit 7 keeps the files open.
;; Also: NLONLY (MSXTDB)
LoadFlags = $F87C

;; The last address of a file to save.
;; Also: SAVEND (MSXTDB)
SaveEnd = $F87D

;; The two vectors of interrupt mode 2, a word each: <TakeMidiInterrupt> and <TakeInterrupt>. The driver's variables
;; take the place of the first of BASIC's queues for `PLAY`, so it stops `PLAY`.
;; Also: VOICAQ (MSXTDB)
InterruptVectors = $F975

;; The address of the `Midb`.
MidbPointer = $F979

;; The address of <Midb::INSTRUMENTS>.
InstrumentsPointer = $F97B

;; The address of <Midb::CHANNELS>.
ChannelsPointer = $F97D

;; The address of the `Work`.
WorkPointer = $F97F

;; The address of a table with the addresses of the 11 `EventQueue` structures.
QueuesPointer = $F981

;; The address of the `FileBlock`.
FileBlockPointer = $F983

;; The address of the `SlotWork`.
SlotWorkPointer = $F985

;; The address of storage that the ROM doesn't use.
SparePointer = $F987

;; The addresses of the eight `Channel` structures.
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

;; The first track's `Track`.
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

;; The `EventSource` or `ChordSource` of the track that plays.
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

;; The address of the line's `Row`.
RowPointer = $FA7F

;; Which voice of the screen's two the voice screen chooses: 0 for the first, 1 for the second.
VoicePlace = $FA81

;; The voice at the voice screen's pointer.
PointedVoice = $FA82

;; The two voices that the voice screen shows as chosen.
LitVoices = $FA83

;; The screens' settings, a `Setting` structure.
Settings = $FA85

;; The choices of the file screen's four menus: the device, the operation, the place in the name and the place in the
;; directory.
FileChoices = $FAB1

;; The file screen's menu, a `FileMenuKind`.
FileMenuNumber = $FAB5

;; The address of its `FileMenu`.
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
ListedDrive = $FACA

;; A name's place on the screen, 1 to 20.
DirectoryPlace = $FACB

;; How many files of the directory have been read, and one more after the last.
FilesRead = $FACC

;; Bit 0 to show the names that are read.
ShowNames = $FACD

;; The file's name as it is typed.
TypedName = $FAD2

;; The `FileRequest` for the driver.
Request = $FADE

;; The solo mode's portamento, for <Idb::PORTAMENTO>.
PortamentoTime = $FAEF

;; The solo mode's volume, before the balance.
SoloVolume = $FAF0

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

