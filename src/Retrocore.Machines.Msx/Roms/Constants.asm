; retrocore: style=strict

; The constants and data layouts the BIOS and BASIC share.

; The computers that `MODEL` chooses from.

;; The Spectravideo SVI-728, for NTSC.
MODEL_SVI728 = 0
;; The Yamaha CX5MU, for NTSC.
MODEL_CX5MU = 1
;; The Yamaha CX5M, for PAL, with a British keyboard.
MODEL_CX5M = 2
;; The Philips NMS 8250, an MSX2, for PAL.
MODEL_NMS8250 = 3
;; The Panasonic FS-A1WX, an MSX2+, for Japan.
MODEL_FSA1WX = 4
;; The Panasonic FS-A1ST, an MSX turbo R, for Japan.
MODEL_FSA1ST = 5

.if MODEL = MODEL_CX5M
;; BASIC's sign for money: the pound, which the British keyboard has a key for.
CURRENCY = $9C
.elseif MODEL >= MODEL_FSA1WX
;; BASIC's sign for money: the yen, which Japanese characters have in the backslash's place.
CURRENCY = $5C
.else
;; BASIC's sign for money.
CURRENCY = '$'
.endif

.if MODEL < MODEL_FSA1WX
;; PRINT USING's sign at both ends of a string's field.
STRING_FIELD = '\'
;; PRINT USING's sign for a whole string.
WHOLE_STRING = '&'
.else
;; PRINT USING's sign at both ends of a string's field, since the yen has the backslash's place.
STRING_FIELD = '&'
;; PRINT USING's sign for a whole string.
WHOLE_STRING = '@'
.endif

; Ports of the video chip: a TMS9918A, a V9938 in an MSX2 or a V9958 in an MSX2+ and after.

;; Video RAM's bytes, one after the other from the address set.
VdpData = $98
;; The video chip's registers and the address in video RAM when written, and its status when read.
VdpControl = $99
;; The palette of the MSX2's video chip, two bytes for each color.
VdpPalette = $9A
;; The register of the MSX2's video chip that its register 17 has chosen.
VdpIndirect = $9B

; Ports of the MSX2's clock chip.

;; Chooses a register of the clock chip.
ClockSelect = $B4
;; Reads or writes the register of the clock chip that <ClockSelect> chose, in the low four bits.
ClockData = $B5

; Ports of the sound chip, an AY-3-8910.

;; Chooses a register of the sound chip.
PsgSelect = $A0
;; Writes the register chosen.
PsgWrite = $A1
;; Reads the register chosen.
PsgRead = $A2

; Ports of the 8255, which has the slots, the keyboard and the cassette's outputs.

;; The primary slot of each 16K page, two bits each, page 0's the lowest.
SlotSelect = $A8
;; The keys of the row chosen, 0 for each that is down.
KeyboardColumns = $A9
;; The keyboard's row in bits 0 to 3, and four outputs, which <PpiControl> sets one by one: <MOTOR_BIT>,
;; <CASSETTE_BIT>, <CAPS_LIGHT_BIT> and <SOUND_BIT>.
KeyboardRow = $AA
;; The 8255's control register. A byte with bit 7 clear sets one bit of <KeyboardRow>: the bit's number is in bits 1 to
;; 3 and its new value in bit 0.
PpiControl = $AB

; Ports of the MSX2 and after.

;; The light pen's interface. Bit 4 of what it reads is 0 when the pen asked for the interrupt.
LightPenStatus = $BA
;; Resets the light pen's interrupt: bit 3 is the interface's own reset, and 5 the pen's.
LightPenControl = $BB
;; The 16K segment of the memory mapper in page 0. The ports of pages 1 to 3 follow it.
MapperPage0 = $FC
;; The mapper's segment in page 1.
MapperPage1 = $FD
;; The mapper's segment in page 2.
MapperPage2 = $FE
;; The mapper's segment in page 3.
MapperPage3 = $FF
;; Whether the computer had started before a reset. The bits read back as they were written, or turned over: an MSX2+'s
;; `Bios::ReadResetStatus` and `Bios::WriteResetStatus` hide which.
ResetStatus = $F4
;; The video chip's mode, for a cartridge that shows a picture of its own over the screen's: written along with the
;; chip's registers in an MSX2+.
VdpModeMirror = $F3

; Ports of the turbo R.

;; The PCM sound's level, when written. Read, bits 0 and 1 count at 15.75 kHz.
PcmLevel = $A4
;; The PCM sound's control: bit 0 for the buffer, 1 for the sound of the whole machine, 2 for the filter's input, 3 for
;; the microphone, 4 to hold the sample. Bit 7 reads whether the level is below the sample's.
PcmControl = $A5
;; The PAUSE key, 1 in bit 0 while it has the machine paused. Written, bit 0 is its light, bit 1 lets it stop the Z80,
;; and bit 7 is the R800's light.
PauseControl = $A7
;; Chooses the register of the system chip, the S1990, that <SystemData> reads and writes.
SystemSelect = $E4
;; The S1990's register.
SystemData = $E5

; Ports of the printer.

;; The printer's strobe in bit 0 when written, and its busy line in bit 1 when read.
PrinterStrobe = $90
;; The character for the printer.
PrinterData = $91

; The 8255.

;; The 8255's mode: ports A and C are outputs and port B an input.
PPI_SETUP = $82
;; The bit of <KeyboardRow> that stops the cassette's motor.
MOTOR_BIT = 4
;; The bit of <KeyboardRow> that goes to the tape.
CASSETTE_BIT = 5
;; The bit of <KeyboardRow> that turns the CAPS LOCK light off.
CAPS_LIGHT_BIT = 6
;; The bit of <KeyboardRow> that is mixed with the sound, for the keys' click.
SOUND_BIT = 7

; Registers of the sound chip.

;; Which voices have a tone and noise, 0 for yes, and the direction of the two ports.
PSG_MIXER = 7
;; Voice A's volume; the other voices' follow.
PSG_VOLUME_A = 8
;; The envelope's period, in this register and the next.
PSG_ENVELOPE_PERIOD = 11
;; The envelope's shape.
PSG_ENVELOPE_SHAPE = 13
;; Port A: the chosen joystick plug's lines in bits 0 to 5, the keyboard's layout in bit 6, and the tape's signal in bit
;; 7.
PSG_PORT_A = 14
;; Port B: the outputs to the joystick plugs, and the plug port A reads in bit 6.
PSG_PORT_B = 15

; The screen.

;; The pixels in a line of the graphic screens.
SCREEN_WIDTH = 256
;; The lines of the graphic screens.
SCREEN_HEIGHT = 192
;; How far screen 2's color table is from its pattern table.
COLOR_TABLE_OFFSET = $2000

; The character codes that do something on the screen or in the editor.

;; Starts a graphic character: the next byte is its code, 0 to 31, plus $40.
CHAR_GRAPHIC_HEADER = $01
;; CTRL+B: goes to the word before.
CHAR_CTRL_B = $02
;; CTRL+C: gives the line up, as CTRL+STOP does.
CHAR_CTRL_C = $03
;; CTRL+E: erases the rest of the line.
CHAR_CTRL_E = $05
;; CTRL+F: goes to the next word.
CHAR_CTRL_F = $06
;; Beeps.
CHAR_BELL = $07
;; Moves the cursor back, and deletes in the editor.
CHAR_BACKSPACE = $08
;; Goes to the next column of 8.
CHAR_TAB = $09
;; Goes down a line.
CHAR_LINE_FEED = $0A
;; Goes to the top left.
CHAR_HOME = $0B
;; Clears the screen.
CHAR_CLEAR_SCREEN = $0C
;; Goes to the first column, and ends a line in the editor.
CHAR_RETURN = $0D
;; CTRL+N: goes to the line's end.
CHAR_CTRL_N = $0E
;; The INS key: starts or ends inserting.
CHAR_INSERT = $12
;; CTRL+U: erases the line.
CHAR_CTRL_U = $15
;; The SELECT key.
CHAR_SELECT = $18
;; Starts an escape sequence.
CHAR_ESCAPE = $1B
;; The cursor key to the right.
CHAR_RIGHT = $1C
;; The cursor key to the left.
CHAR_LEFT = $1D
;; The cursor key up.
CHAR_UP = $1E
;; The cursor key down.
CHAR_DOWN = $1F
;; The DEL key: deletes a character.
CHAR_RUBOUT = $7F

; What <EscapeState> says of the next character.

;; It follows `x`, which resets something.
ESCAPE_RESET = 1
;; It follows `y`, which sets something.
ESCAPE_SET = 2
;; It is the column of `Y`.
ESCAPE_COLUMN = 3
;; It is the row of `Y`.
ESCAPE_ROW = 4
;; It follows the escape itself.
ESCAPE_STARTED = $FF

; The keyboard.

;; The keyboard's rows, of eight keys each.
KEY_ROWS = 11
;; The first key whose code is in <PlainKeyCodes>: a key's number is eight times its row, plus its column.
FIRST_PLAIN_KEY = $30
;; The F1 key's number.
FIRST_FUNCTION_KEY = $35

;; The outputs that choose Y on a touch pad; 0 chooses X.
PAD_CHANNEL_Y = %1010

; The state of a trap, in <Trap::STATE>.

;; `ON`: the program traps the event.
TRAP_ON = %001
;; `STOP`: it is only noted for now.
TRAP_STOPPED = %010
;; It has happened.
TRAP_HAPPENED = %100

;; What BASIC does about an event.
.struct Trap
    ;; <TRAP_ON>, <TRAP_STOPPED> and <TRAP_HAPPENED>.
    STATE .byte
    ;; The address of the line `GOSUB` goes to, 0 for none.
    LINE .word
.endstruct

;; A queue: a buffer of a power of 2 bytes, used as a ring. One place always stays free.
.struct Queue
    ;; Where the last byte put is.
    PUT .byte
    ;; Where the last byte taken was.
    GET .byte
    ;; Not 0 if a byte was put back, which then is that byte's place in <QueueReturned>, from 1.
    PUT_BACK .byte
    ;; The buffer's size less 1.
    MASK .byte
    ;; The buffer.
    BUFFER .word
.endstruct

;; What `PLAY` and the interrupt know of a voice.
.struct Voice
    ;; The ticks left of the note.
    ;; Also: METREX (MSXTDB)
    TICKS .word
    ;; The characters left of the string.
    ;; Also: VCXLEN (MSXTDB)
    STRING_LENGTH .byte
    ;; Where the string goes on.
    ;; Also: VCXPTR (MSXTDB)
    STRING .word
    ;; Where the strings `X` left are on the stack.
    ;; Also: VCXSTP (MSXTDB)
    STACK .word
    ;; The bytes in <PACKET>.
    ;; Also: QLENGX (MSXTDB)
    PACKET_LENGTH .byte
    ;; What goes into the voice's queue next.
    ;; Also: NTICSX (MSXTDB)
    PACKET .res 7
    ;; The octave, 1 to 8.
    ;; Also: OCTAVX (MSXTDB)
    OCTAVE .byte
    ;; The notes' length, 1 for a whole one to 64.
    ;; Also: NOTELX (MSXTDB)
    NOTE_LENGTH .byte
    ;; The quarter notes in a minute.
    ;; Also: TEMPOX (MSXTDB)
    TEMPO .byte
    ;; The volume, or the envelope's shape with bit 4 set. Bit 6 is set when <ENVELOPE_PERIOD> goes with the next note.
    ;; Also: VOLUMX (MSXTDB)
    VOLUME .byte
    ;; The envelope's period.
    ;; Also: ENVLPX (MSXTDB)
    ENVELOPE_PERIOD .word
    ;; Room for the strings `X` left.
    ;; Also: MCLSTX (MSXTDB)
    STRINGS .res 16
.endstruct
.assert .sizeof(Voice) = 37, "A Voice has 37 bytes."

; A page of a slot, in <SlotAttributes>.

;; The page has a cartridge with statements for CALL.
SLOT_HAS_STATEMENTS = %00100000
;; The page has a cartridge with devices.
SLOT_HAS_DEVICES = %01000000
;; The page has a cartridge with a BASIC program.
SLOT_HAS_PROGRAM = %10000000

; The codes of the devices, in a file's block; those below 252 are cartridges'.

;; The device `GRP:`, the graphics screen.
DEVICE_GRAPHICS = $FC
;; The device `CRT:`, the text screen.
DEVICE_SCREEN = $FD
;; The device `LPT:`, the printer.
DEVICE_PRINTER = $FE
;; The device `CAS:`, the cassette recorder.
DEVICE_CASSETTE = $FF

; Which way <PaintStatement> looks from a span.

;; Down.
PAINT_DOWN = $40
;; Up.
PAINT_UP = $C0

; What <DrawFlags> asks of the next command.

;; Go back to the start: the command N.
DRAW_RETURN = $40
;; Move without drawing: the command B.
DRAW_BLANK = $80

;; The bytes a file takes: its block of 9 bytes and its buffer of 256, and 2 for its address in the table of files.
FILE_SPACE = 9 + 256 + 2

; A file's block. Its first byte is the mode it is open in, or 0.

;; The device's code.
FILE_DEVICE = 4
;; The place in the buffer.
FILE_POSITION = 6
;; Flags of a file on a disk.
FILE_FLAGS = 7
;; The buffer.
FILE_BUFFER = 9

; What a file is open for.

;; Input.
FILE_INPUT = 1
;; Output.
FILE_OUTPUT = 2
;; Random access.
FILE_RANDOM = 4
;; Output after what the file has.
FILE_APPEND = 8
;; Output of the program as it is in memory.
FILE_TOKENS = $80

; What <CallDevice> does.

;; Open the file.
CALL_OPEN = 0
;; Close the file.
CALL_CLOSE = 2
;; Read or write a record.
CALL_RECORD = 4
;; Write a character.
CALL_OUTPUT = 6
;; Read a character.
CALL_INPUT = 8
;; Give `LOC`.
CALL_LOC = 10
;; Give `LOF`.
CALL_LOF = 12
;; Give `EOF`.
CALL_EOF = 14
;; Give `FPOS`.
CALL_FPOS = 16
;; Take a character back.
CALL_PUT_BACK = 18

; The byte that starts a file on a cassette, ten times.

;; A program, from `CSAVE`.
TAPE_PROGRAM = $D3
;; Memory, from `BSAVE`.
TAPE_BINARY = $D0
;; Text, from `SAVE` or `OPEN`.
TAPE_TEXT = $EA

;; The character that ends a file of text.
CHAR_END_OF_FILE = $1A

; A voice's control block, <VoiceA>, <VoiceB> or <VoiceC>.

;; The characters left in its string.
VOICE_STRING = 2
;; Where <PlayStatement> keeps its stack, before <VOICE_STACK_END>.
VOICE_STACK = 5
;; The length of the packet that goes to its queue, and the packet.
VOICE_PACKET = 7
;; The octave, 1 to 8.
VOICE_OCTAVE = 15
;; The length of a note, 1 to 64.
VOICE_LENGTH = 16
;; The tempo, 32 to 255.
VOICE_TEMPO = 17
;; The volume, 0 to 15, or 16 and an envelope's shape. Bit 6 is set when an envelope starts.
VOICE_VOLUME = 18
;; The envelope's period.
VOICE_ENVELOPE = 19
;; The last byte of the stack kept.
VOICE_STACK_END = 36

; The keyboard of the Japanese ROMs.

;; The first of the keys between the digits and the letters.
FIRST_SIGN_KEY = 10

; The slots of a turbo R.

;; The slot of the extension ROM, 3-1, as <Bios::ReadSlot> takes it.
EXTENSION_SLOT = $87

; Traps, by their place in <KeyTraps>.

;; The STOP key's.
TRAP_STOP = 10
;; The sprites'.
TRAP_SPRITE = 11
;; The first of the 5 triggers'.
TRAP_TRIGGER = 12
;; The interval's.
TRAP_INTERVAL = 17

;; The bytes of the hooks, from <HookInterrupt>.
HOOK_BYTES = 112 * 5
;; The bytes of <WorkAreaDefaults>.
WORK_AREA_DEFAULTS = 144

; Devices of the extended BIOS, in D for <HookExtended>.

;; The kanji driver. Its function 0, in E, asks for the kanji mode with 0 in A, and 0 for the answer means characters of
;; one byte.
EXTENDED_KANJI = 17

; How often the interrupt reads the keyboard, and has a key held down come again: counts of interrupts, and of readings.

.if MODEL = MODEL_NMS8250
;; The interrupts from one reading of the keyboard to the next.
KEY_SCAN_PERIOD = 1
;; The readings until a key held down first comes again.
KEY_REPEAT_START = 32
;; The readings from one time to the next.
KEY_REPEAT = 2
;; The readings until a key held down comes again, after CTRL+STOP was read outside the interrupt.
FIRST_KEY_REPEAT = 20
.elseif MODEL > MODEL_NMS8250
;; The interrupts from one reading of the keyboard to the next.
KEY_SCAN_PERIOD = 2
;; The readings until a key held down first comes again.
KEY_REPEAT_START = 20
;; The readings from one time to the next.
KEY_REPEAT = 1
;; The same as <KEY_REPEAT_START>, after CTRL+STOP was read outside the interrupt.
FIRST_KEY_REPEAT = 20
.else
;; The interrupts from one reading of the keyboard to the next.
KEY_SCAN_PERIOD = 3
;; The readings until a key held down first comes again.
KEY_REPEAT_START = 13
;; The readings from one time to the next.
KEY_REPEAT = 1
;; The same as <KEY_REPEAT_START>, after CTRL+STOP was read outside the interrupt.
FIRST_KEY_REPEAT = 13
.endif
