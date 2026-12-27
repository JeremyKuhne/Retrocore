; retrocore: style=strict

;; The constants of 128 BASIC and its editor.

; Reports.

;; The reports that 128 BASIC adds. They go on from those of <ErrorCode>.
.enum EditorError
    MERGE = $1C         ;; a `MERGE error`
    WRONG_FILE_TYPE     ;; b `Wrong file type`
    CODE_ERROR          ;; c `CODE error`
    TOO_MANY_BRACKETS   ;; d `Too many brackets`
    FILE_EXISTS         ;; e `File already exists`
    INVALID_NAME        ;; f `Invalid name`
    NO_FILE_NOT_USED    ;; g `File does not exist`: nothing gives it
    NO_FILE             ;; h `File does not exist`
    INVALID_DEVICE      ;; i `Invalid device`
    INVALID_BAUD_RATE   ;; j `Invalid baud rate`
    INVALID_NOTE        ;; k `Invalid note name`
    NUMBER_TOO_BIG      ;; l `Number too big`
    NOTE_OUT_OF_RANGE   ;; m `Note out of range`
    OUT_OF_RANGE        ;; n `Out of range`
    TOO_MANY_TIED_NOTES ;; o `Too many tied notes`
.endenum

;; The end of a text for `PrintUntilEnd`.
TEXT_END = $FF

.if MODEL = MODEL_PLUS3

;; The reports that +3 BASIC adds to those. `RaiseDiskError` makes the first ones from the errors of +3DOS.
.enum DiskError
    TOO_MANY_STRINGS = $2B  ;; `Bad filename`, for a PLAY with more than eight strings
    BAD_NAME                ;; `Bad filename`, +3DOS's error 20
    BAD_PARAMETERS          ;; `Bad parameters`
    NO_DRIVE                ;; `Drive not found`
    NO_FILE                 ;; `File not found`
    FILE_EXISTS             ;; `File already exists`
    END_OF_FILE             ;; `End of file found`
    DISK_FULL               ;; `Disk full`
    DIRECTORY_FULL          ;; `Directory full`
    READ_ONLY_FILE          ;; `File is read only`
    NOT_OPEN                ;; `File not open`
    FILE_IN_USE             ;; `File already in use`
    OTHER_DRIVE             ;; `No rename between drives`
    MISSING_EXTENT          ;; `Missing extent`
    UNCACHED                ;; `Uncached`
    FILE_TOO_BIG            ;; `File too big`
    NOT_BOOTABLE            ;; `Disk is not bootable`
    DRIVE_IN_USE            ;; `Drive in use`, +3DOS's error 36
    NOT_READY               ;; `Drive not ready`, +3DOS's error 0
    WRITE_PROTECTED         ;; `Disk is write protected`
    SEEK_FAIL               ;; `Seek fail`
    CRC_ERROR               ;; `CRC data error`
    NO_DATA                 ;; `No data`
    NO_ADDRESS_MARK         ;; `Missing address mark`
    UNKNOWN_FORMAT          ;; `Unrecognised disk format`
    UNKNOWN_ERROR           ;; `Unknown disk error`
    DISK_CHANGED            ;; `Disk has been changed`
    UNSUITABLE_MEDIA        ;; `Unsuitable media`, +3DOS's error 9
    BAD_ATTRIBUTE           ;; `Invalid attribute`
    TAPE_COPY               ;; `Cannot copy to/from tape`
    WILD_DESTINATION        ;; `Destination cannot be wild`
    NEEDS_DRIVE             ;; `Destination must be drive`
    NO_DRIVE_B              ;; `Drive B: is not present`
    NO_FORMAT               ;; `+2A does not support format`
    NEEDS_A_OR_B            ;; `Drive must be A: or B:`
    BAD_DRIVE               ;; `Invalid drive`
    CODE_LENGTH             ;; `Code length error`
    FROM_DOS = $FF          ;; for `RaiseDiskError`: the error that A has from +3DOS
.endenum

.endif

; Addresses in the 48 BASIC ROM that this one doesn't call through <CallBasic>.

;; `Report`, which shows the report for <ErrorNumber>.
BASIC_REPORT = $1303
;; The texts of the reports, `0 OK` first.
BASIC_REPORTS = $1391
;; The comma and the space in a report.
BASIC_REPORT_COMMA = $1536
;; Where an error in an INPUT goes.
BASIC_EDITOR_ERROR = $107F
;; Prints a character on the screen: channels K and S.
BASIC_PRINT = $09F4
;; Reads a character from the keyboard: channel K.
BASIC_READ_KEY = $10A8
;; Puts a character in the workspace: channel R.
BASIC_INSERT = $0F81
;; Reports `Invalid I/O device`.
BASIC_INVALID_DEVICE = $15C4
.if MODEL = MODEL_PLUS3
;; Prints a character on the printer: channel P. It is `PrinterChannelOutput`.
BASIC_PRINTER_OUTPUT = $3A05
;; Reads a character from the RS232 port: channel P. It is `PrinterChannelInput`.
BASIC_PRINTER_INPUT = $3A00
;; Where ROM 1 comes back to after those two. It is `CallSyntaxRom::Back`.
BASIC_PRINTER_DONE = $3A1B
;; The kinds of files on a tape, as messages. It is `TapeFileTypes`.
BASIC_TAPE_FILE_TYPES = $09C0
;; SAVE's message. It is `TapeMessages`.
BASIC_TAPE_MESSAGES = $09A1
;; Where `Start48BasicCode` runs.
BASIC_48_START = $6000
.endif
;; The words of BASIC, from `RND` on.
BASIC_WORDS = $0096
;; The dots of the characters from the space on.
BASIC_FONT = $3D00

; Memory.

;; Where the bank register puts a page.
PAGED_MEMORY = $C000
;; How long a page is.
PAGE_SIZE = $4000
;; The page with the editor's variables, the second screen, and the end of the 128's RAM disk or the variables of +3DOS.
EDITOR_PAGE = 7
;; How much room is kept between the calculator's stack and the machine's.
ROOM_LEFT = 130
;; The number of the first of the words that this ROM has itself, as `FindWord` counts them.
FIRST_OWN_WORD = $F9
;; The first character code that needs page 0 at $C000: the user's graphics.
FIRST_USER_CHARACTER = $90

.if MODEL != MODEL_PLUS3

; The RAM disk.

;; An entry of the RAM disk's directory. A place on the disk is an address, with the page's number in `DiskPages` after
;; it.
.struct DiskEntry
    NAME .res 10            ;; the file's name
    START .res 3            ;; where it starts
    LENGTH .res 3           ;; how long it is
    END .res 3              ;; where it ends
    FLAGS .byte             ;; <IS_OPEN>
.endstruct
;; Bit 0 of <DiskEntry::FLAGS>. The file is being written.
IS_OPEN = 0

;; The first nine bytes of a file on the RAM disk, as a tape's header has them after the name.
.struct FileHeader
    TYPE .byte              ;; what it is, as in a tape's header
    LENGTH .word            ;; how many bytes come after this
    START .word             ;; where they were in the memory
    PROGRAM_LENGTH .word    ;; how long the program is without its variables
    LINE .word              ;; the line that it starts at
.endstruct

;; The number in `DiskPages` of the page with the directory: page 7.
DISK_DIRECTORY = 4
;; The number of the page for no disk: page 0.
DISK_NONE = 5
;; The directory's first entry. The others are below it.
FIRST_DISK_ENTRY = $EC00 - .sizeof(DiskEntry)
;; How big the disk is: four pages, and page 7 up to the first entry.
DISK_SIZE = 4*PAGE_SIZE + FIRST_DISK_ENTRY - PAGED_MEMORY
;; How many bytes of a file go through <PartBuffer> at a time.
PART_BUFFER_SIZE = 32
;; The entry that `CopyToPage7` and `CopyFromPage7` make for their place in page 7. It isn't in the directory.
CopyEntry = $5B6A

.endif

; The RS232 port, in <SoundRegister::PORT>.

;; Tells the other machine to wait, for 1: the port's CTS line.
SERIAL_WAIT = $04
;; The port's output, 0 for a start bit.
SERIAL_OUT = $08
;; The other machine isn't ready, for 1: the port's DTR line.
SERIAL_NOT_READY = $40
;; The port's input.
SERIAL_IN = $80

.if MODEL != MODEL_PLUS3
;; The rate that FORMAT gives.
FormatRate = $5B71
;; While COPY prints the screen: the column.
PrintedColumn = $5B71
;; While COPY prints the screen: the line.
PrintedLine = $5B72
.else
;; The rate that FORMAT gives, until <BitTime> gets its real value.
FormatRate = BitTime
.endif
;; The printer's line feed.
LINE_FEED = 10
;; The printer's ESC, for a command.
ESCAPE = 27

; PLAY.

;; <PlayArea::TEMPO> at the start: 120 crotchets a minute.
START_TEMPO = 2842
;; A rest, in place of a note.
REST = $80
;; How many channels the sound chip has.
SOUND_CHANNELS = 3
;; How many strings PLAY takes.
MAX_STRINGS = 8
;; How deep the brackets of a string can go.
MAX_BRACKETS = 4
;; How many notes can be tied.
MAX_LENGTHS = 10
;; The lowest note that the sound chip can play.
FIRST_NOTE = 21
;; <PlayChannel::MIDI_CHANNEL> without one.
NO_MIDI = $FF
;; MIDI's code for the start of a note, with the channel in the low four bits.
MIDI_NOTE_ON = $90
;; MIDI's code for the end of a note.
MIDI_NOTE_OFF = $80
;; The lines of <SoundRegister::PORT> that are 0 for MIDI's 0: bit 2, by which MIDI goes out, and the keypad's, which
;; stays 0 for a 1 too.
MIDI_LINES = %101
;; The bit that a small letter has and a capital doesn't.
CASE_BIT = 5

;; What PLAY needs for all of its strings, in the workspace.
.struct PlayArea
    CHANNELS .res 16        ;; the addresses of the eight <PlayChannel>s
    SILENT .byte            ;; a bit for each channel that has ended or isn't there
    LENGTHS .res 16         ;; where each channel's note has its length, in <PlayChannel::LENGTHS>
    CHANNEL_BIT .byte       ;; the bit of the channel that is at work
    BITS_LEFT .byte         ;; <PlayArea::SILENT>, which is shifted as the channels go by
    POINTER .word           ;; the place in <PlayArea::CHANNELS>
    SHORTEST .word          ;; the time to the next note
    TEMPO .word             ;; how long a 96th of a whole note is, in loops of 26 T-states
    ENVELOPE .byte          ;; the envelope's shape
    STARTED .byte           ;; a bit for each channel that starts a note
    TEMPO_PROGRAM .res 13   ;; the copy of `TempoProgram`
    .res 4
.endstruct

;; What PLAY needs for one string.
.struct PlayChannel
    NOTE .byte              ;; the last note, as MIDI numbers them
    MIDI_CHANNEL .byte      ;; the MIDI channel, from 0, or <NO_MIDI>
    NUMBER .byte            ;; the string's number, from 0
    OCTAVE .byte            ;; the octave's first note
    VOLUME .byte            ;; the volume, or <USES_ENVELOPE>
    LENGTH_VALUE .byte      ;; the note's length, as the string has it: 1 to 9
    TEXT .word              ;; the place in the string
    TEXT_END .word          ;; the string's end
    REPEATS .byte           ;; <ALWAYS>
    OPEN_DEPTH .byte        ;; how many open brackets there are
    OPENS .res 10           ;; the places after them, and the string's start first
    CLOSE_DEPTH .byte       ;; the number of the last place in <PlayChannel::CLOSES>, from 0, or $FF for none
    CLOSES .res 10          ;; the places after them
    TIED .byte              ;; how many tied notes there are
    LENGTHS .res 20         ;; their lengths
    .res 1
.endstruct
;; Bit 0 of <PlayChannel::REPEATS>. The string goes on from its start for ever.
ALWAYS = 0
;; Bit 4 of <PlayChannel::VOLUME>. The envelope gives the volume.
USES_ENVELOPE = 4

; The editor.

;; Bit 6 of <ScreenFlags>, for the editor: the lower screen has a message, which the next statement leaves there.
KEEP_LOWER = 6

;; A row of the screen, as the editor keeps it.
.struct TextRow
    TEXT .res 32            ;; the characters, 0 for none
    FLAGS .byte             ;; <FIRST_ROW>, <GOES_ON>, <LAST_ROW> and <HAS_LINE>
    LINE .word              ;; the line's number, high byte first
.endstruct
;; Bit 0 of <TextRow::FLAGS>. The row is its line's first.
FIRST_ROW = 0
;; Bit 1 of <TextRow::FLAGS>. The row is full, and the line goes on in the next.
GOES_ON = 1
;; Bit 3 of <TextRow::FLAGS>. The row is its line's last.
LAST_ROW = 3
;; Bit 4 of <TextRow::FLAGS>. <TextRow::LINE> has the number of a line of the program.
HAS_LINE = 4

;; The part of the screen that the editor has.
.struct EditWindow
    .res 1
    TOP .byte               ;; its first line
    .res 4
    CURSOR_COLORS .byte     ;; the cursor's ink and paper
    COLORS_UNDER .byte      ;; the colors of the character that the cursor is on
.endstruct

;; The editor's colors for the cursor: white on blue.
CURSOR_COLORS = BLUE*8 | WHITE
;; The cursor's colors at an error: white on red.
ERROR_CURSOR_COLORS = RED*8 | WHITE
;; The colors of a menu's items: black on bright white.
MENU_COLORS = BRIGHT_BIT | WHITE*8
;; The colors of the item that is marked: black on bright cyan.
MARKED_COLORS = BRIGHT_BIT | CYAN*8
;; The colors of the tape tester's line: black on bright blue.
TESTER_COLORS = BRIGHT_BIT | BLUE*8
;; The colors of its mark: black on bright cyan.
TESTER_MARK = BRIGHT_BIT | CYAN*8

;; The pitch of a key's click, as <Basic48::Beep> takes it.
KEY_PITCH = $0C80
;; The pitch of the sound for a line that is right.
ENTERED_PITCH = $0300

;; `EditorMode` for 128 BASIC.
BASIC_MODE = 0
;; `EditorMode` for the calculator.
CALCULATOR_MODE = 4
;; `EditorMode` for the tape loader.
TAPE_LOADER_MODE = $FF
;; `EditorMode` between the tape loader's choice in the menu and its start.
TAPE_ITEM_MODE = 7

;; The number to look for the program's last line: 9999.
LAST_LINE_NUMBER = 9999
;; What `MakeRows` takes for a character when there is no line: the row stays empty.
NO_TEXT = 1

;; `ReadingFrom` for the rows above the screen.
FROM_ABOVE = 1
;; `ReadingFrom` for the rows on the screen.
FROM_SCREEN = 2
;; `ReadingFrom` for the rows below the screen.
FROM_BELOW = 4
;; `ReadingFrom` at the line's end.
FROM_END = 8
;; Bit 7 of `ReadingFrom`. The cursor is still to come.
BEFORE_CURSOR = 7

;; `EnterState` outside of a word.
STATE_TEXT = 0
;; `EnterState` in what may be a word.
STATE_WORD = 1
;; `EnterState` in quotes.
STATE_QUOTES = 2
;; `EnterState` after REM.
STATE_REM = 4

;; Bit of `ReadAndClassify`'s answer for a character that can't be in a word: not a letter, `#`, `$`.
ENDS_WORD = 1
;; Its bit for a space, which may be between two words that are one token. The letters, `#` and `$` have it too, so it
;; is of use only with <ENDS_WORD>.
IS_SPACE = 2
;; Its bit for a letter.
IS_LETTER = 4

;; A bit of `SpaceFlags`. A word was the last thing written.
AFTER_WORD = 1
;; A bit of `SpaceFlags`. A space has been read, but not written.
SPACE_WAITS = 2

; The keyboard and the tape.

;; The keyboard's row with ENTER, as the high byte of <UlaPort>.
ENTER_ROW = $BF
;; The keyboard's row with the digits from 1 to 5.
DIGITS_1_TO_5_ROW = $F7
;; The tape's input, in what <UlaPort> reads.
EAR_BIT = $40

;; An entry of a table for `FindKeyRoutine`.
;; Parameters: key = the key or another number; routine = what to do for it
.macro KeyRoutine key, routine
    .byte key
    .word routine
.endmacro
