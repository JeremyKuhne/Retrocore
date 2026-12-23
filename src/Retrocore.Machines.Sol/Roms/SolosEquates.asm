; retrocore: style=strict
;; The Sol's ports, SOLOS's memory and the layouts it keeps there, for Solos.asm.

; Memory.

;; The personality module's address.
Rom = $C000

;; SOLOS's memory, the Sol's 1K of system RAM after the ROM. A restart clears its first 256 bytes.
;; Also: SYSRAM (SOLSM78)
SystemRam = Rom + $800

;; Where the stack starts, growing down through what the rest leaves of the system RAM. The byte itself is never used.
;; Also: SYSTP (SOLSM78)
StackTop = SystemRam + $3FF

;; The display's 1K of RAM: 16 rows of 64 characters. A character's bit 7 shows it as the cursor.
;; Also: VDMEM (SOLSM78)
ScreenMemory = $CC00

; The display.

;; The characters in a row.
SCREEN_COLUMNS = 64

;; The rows of the screen.
SCREEN_ROWS = 16

;; The bit of a character in <ScreenMemory> that marks the cursor.
CURSOR = $80

; Pseudo ports.

;; How many pseudo ports there are: the display and keyboard, the serial port, the parallel port, and the user's.
PSEUDO_PORTS = 4

;; The serial port's pseudo port, or recorder 1: what a command uses when its number is left out.
DEFAULT_NUMBER = 1

; Hardware ports.

;; The serial port's status, when read.
;; Also: SERST (SOLSM78)
SerialStatus = $F8

;; The serial port's data.
;; Also: SDATA (SOLSM78)
SerialData = $F9

;; The keyboard's, parallel port's and tape's status, when read.
;; Also: STAPT (SOLSM78)
SystemStatus = $FA

;; The same port for the tape: its status when read, and the recorders' motors and speed when written.
;; Also: TAPPT (SOLSM78)
TapeControl = SystemStatus

;; The tape's data.
;; Also: TDATA (SOLSM78)
TapeData = $FB

;; The keyboard's data.
;; Also: KDATA (SOLSM78)
KeyboardData = $FC

;; The parallel port's data.
;; Also: PDATA (SOLSM78)
ParallelData = $FD

;; The display's scrolling, when written: bits 0 to 3 are the row of <ScreenMemory> at the top of the screen, and bits 4
;; to 7 the first row that is not blanked.
;; Also: DSTAT (SOLSM78)
DisplayControl = $FE

;; The sense switches, which SOLOS doesn't read. CUTER chooses its pseudo ports by them.
;; Also: SENSE (SOLSM78)
SenseSwitches = $FF

; The bits of SerialStatus, of which SOLOS tests only two.

;; The serial port's carrier detect line, 0 when true.
;; Also: SCD (SOLSM78)
SERIAL_CARRIER = $01

;; The serial port's data set ready line, 0 when true.
;; Also: SDSR (SOLSM78)
SERIAL_DATA_SET_READY = $02

;; A character arrived with the wrong parity.
;; Also: SPE (SOLSM78)
SERIAL_PARITY_ERROR = $04

;; A character arrived without its stop bit.
;; Also: SFE (SOLSM78)
SERIAL_FRAMING_ERROR = $08

;; A character arrived before the last one was read.
;; Also: SOE (SOLSM78)
SERIAL_OVERRUN = $10

;; The serial port's clear to send line, 0 when true.
;; Also: SCTS (SOLSM78)
SERIAL_CLEAR_TO_SEND = $20

;; A character has arrived.
;; Also: SDR (SOLSM78)
SERIAL_RECEIVED = $40

;; The port can take a character to send.
;; Also: STBE (SOLSM78)
SERIAL_SEND_READY = $80

; The bits of SystemStatus. The first three are 0 when true.

;; A key is waiting, 0 when true.
;; Also: KDR (SOLSM78)
KEY_WAITING = $01

;; The parallel port has a byte, 0 when true.
;; Also: PDR (SOLSM78)
PARALLEL_RECEIVED = $02

;; The device on the parallel port can take a byte, 0 when true.
;; Also: PXDR (SOLSM78)
PARALLEL_SEND_READY = $04

;; A byte from the tape arrived without its stop bits.
;; Also: TFE (SOLSM78)
TAPE_FRAMING_ERROR = $08

;; A byte from the tape arrived before the last one was read.
;; Also: TOE (SOLSM78)
TAPE_OVERRUN = $10

;; A byte from the tape has arrived.
;; Also: TDR (SOLSM78)
TAPE_RECEIVED = $40

;; The tape can take a byte to write.
;; Also: TTBE (SOLSM78)
TAPE_SEND_READY = $80

; What TapeControl takes when written.

;; Turns recorder 1's motor on.
;; Also: TAPE1 (SOLSM78)
TAPE_1 = $80

;; Turns recorder 2's motor on.
;; Also: TAPE2 (SOLSM78)
TAPE_2 = $40

;; Selects 300 baud rather than 1200.
SLOW_TAPE = $20

; Keys. The Sol's cursor keys send codes with bit 7 set, and the display's driver takes the same codes without it, which
; are the control characters named here.

;; The key and the display code that move the cursor down, Control-Z without bit 7.
;; Also: DOWN (SOLSM78)
KEY_DOWN = $9A

;; The key and the display code that move the cursor up, Control-W without bit 7.
;; Also: UP (SOLSM78)
KEY_UP = $97

;; The key and the display code that move the cursor left, Control-A without bit 7.
;; Also: LEFT (SOLSM78)
KEY_LEFT = $81

;; The key and the display code that move the cursor right, Control-S without bit 7.
;; Also: RIGHT (SOLSM78)
KEY_RIGHT = $93

;; The key and the display code that clear the screen, Control-K without bit 7.
;; Also: CLEAR (SOLSM78)
KEY_CLEAR = $8B

;; The key and the display code that move the cursor to the top left corner, Control-N without bit 7.
;; Also: HOME (SOLSM78)
KEY_HOME = $8E

;; The MODE SELECT key, which stops what SOLOS is doing. Without bit 7 it is Control-@, a null.
;; Also: MODE (SOLSM78)
KEY_MODE = $80

;; The display code that backs up over a character, the underline. DELETE is turned into it.
;; Also: BACKS (SOLSM78)
BACKSPACE = $5F

;; What removes a cursor key's bit 7, or a character's parity.
CHARACTER_MASK = $7F

; Layouts.

;; A tape block's header, as it is on the tape and in memory.
.struct TapeHeader
    ;; The name, padded with zeros. The User's Manual's layout calls it NAME, as the listing does a routine.
    NAME .res 5
    ;; Always 0. A program with something else here can't be run by the XEQ command.
    TERMINATOR .byte
    ;; The file's type, any value. With bit 7 set it is data, which XEQ won't run.
    ;; Also: TYPE (SOLOSUM77)
    TYPE .byte
    ;; The size of the data in bytes.
    ;; Also: SIZE (SOLOSUM77), BLKOF (SOLSM78)
    SIZE .word
    ;; Where the data is loaded, unless the caller says otherwise, and where <Tape::WriteBlock> takes it from.
    ;; Also: ADDR (SOLOSUM77)
    ADDRESS .word
    ;; Where XEQ starts the program.
    ;; Also: XEQ (SOLOSUM77)
    START .word
    ;; Not used.
    SPARE .res 3
.endstruct

;; The characters of a file's name.
NAME_LENGTH = TapeHeader::TERMINATOR

;; The bytes of a <TapeHeader>.
;; Also: HLEN (SOLSM78)
HEADER_LENGTH = .sizeof(TapeHeader)

;; What SOLOS keeps of a file open for reading or writing by the byte.
.struct FileControl
    ;; How the file is being used: 0, or one of the FILE_ values.
    ACCESS .byte
    ;; The bytes left to read in the buffer, where 0 means none.
    REMAINING .byte
    ;; Where in the buffer the next byte is, which when writing is also how many it holds.
    POSITION .byte
    ;; The address of the program's <TapeHeader> for the file.
    HEADER .word
    ;; The address of the buffer.
    BUFFER .word
.endstruct

;; <FileControl::ACCESS>: open, but neither read nor written yet.
FILE_OPEN = 1

;; <FileControl::ACCESS>: being read.
FILE_READING = $FF

;; <FileControl::ACCESS>: being written.
FILE_WRITING = $FE

; SOLOS's variables, from the start of its memory.

;; The user's input routine for pseudo port 3, or 0 for none. SET CI sets it.
;; Also: UIPRT (SOLSM78)
UserInputDriver = $C800

;; The user's output routine for pseudo port 3, or 0 for none. SET CO sets it.
;; Also: UOPRT (SOLSM78)
UserOutputDriver = $C802

;; CUTER's default pseudo ports, two bytes that SOLOS doesn't use.
;; Also: DFLTS (SOLSM78)
DefaultPorts = $C804

;; The pseudo port <CharacterIn> reads.
;; Also: IPORT (SOLSM78)
InputPort = $C806

;; The pseudo port <CharacterOut> prints on.
;; Also: OPORT (SOLSM78)
OutputPort = $C807

;; The cursor's column, 0 to 63.
;; Also: NCHAR (SOLSM78)
CursorColumn = $C808

;; The cursor's row on the screen, 0 to 15 from the top.
;; Also: LINE (SOLSM78)
CursorRow = $C809

;; The row of <ScreenMemory> at the top of the screen, 0 to 15: scrolling moves this rather than the characters.
;; Also: BOT (SOLSM78)
TopRow = $C80A

;; How long the display waits after each character, from 0, the fastest, to 255.
;; Also: SPEED (SOLSM78)
DisplaySpeed = $C80B

;; Where the display is in an escape sequence: 0 outside one, <ESCAPE_STARTED> after the ESC, and then the sequence's
;; code while it waits for its value.
;; Also: ESCFL (SOLSM78)
EscapeState = $C80C

;; <EscapeState> after an ESC.
ESCAPE_STARTED = $FF

;; The tape's speed for the commands and for files: 0 for 1200 baud, or <SLOW_TAPE>.
;; Also: TSPD (SOLSM78)
TapeSpeed = $C80D

;; Two bytes that only CUTER uses.
;; Also: INPTR (SOLSM78)
CuterInputPointer = $C80E

;; How many nulls follow each new line, for a printer that is slow to return its carriage.
;; Also: NUCNT (SOLSM78)
NullCount = $C810

;; $FF to accept tape data whose checksum is wrong. Any other value rejects it.
;; Also: IGNCR (SOLSM78)
IgnoreChecksums = $C811

; $C812-$C81B are spare. The last of them, always 0, prints as the blank before a file's name.

;; The <TapeHeader> last read from a tape, or the one the commands write.
;; Also: THEAD (SOLSM78)
FileHeader = $C81C

;; The type in <FileHeader>.
;; Also: HTYPE (SOLSM78)
FileType = FileHeader + TapeHeader::TYPE

;; The size in <FileHeader>.
;; Also: BLOCK (SOLSM78)
FileSize = FileHeader + TapeHeader::SIZE

;; The load address in <FileHeader>.
;; Also: LOADR (SOLSM78)
FileAddress = FileHeader + TapeHeader::ADDRESS

;; The start address in <FileHeader>.
;; Also: XEQAD (SOLSM78)
FileStart = FileHeader + TapeHeader::START

;; The spare bytes in <FileHeader>.
;; Also: HSPR (SOLSM78)
FileSpare = FileHeader + TapeHeader::SPARE

;; The <TapeHeader> with the name that GET and XEQ look for.
;; Also: DHEAD (SOLSM78)
WantedHeader = FileHeader + HEADER_LENGTH
.assert WantedHeader = $C82C, "A tape header is 16 bytes."

;; The bytes in an entry of a command table: two letters and an address.
COMMAND_SIZE = 4

;; How many commands of the user's fit in <CustomCommands>.
CUSTOM_COMMAND_COUNT = 6

;; The user's own commands, which the CUST command adds, in the form of <Commands::Table>.
;;
;; There is no byte for the table's end after a sixth command: the byte there is <TapeUnit>.
;; Also: CUTAB (SOLSM78)
CustomCommands = WantedHeader + HEADER_LENGTH

;; The recorder in use. The tape commands keep its motor here, <TAPE_1> or <TAPE_2>, and files keep 0 for file 1 or 1
;; for file 2.
;; Also: FNUMF (SOLSM78)
TapeUnit = CustomCommands + CUSTOM_COMMAND_COUNT * COMMAND_SIZE
.assert TapeUnit = $C854, "Six commands fit."

;; File 1's <FileControl>.
;; Also: FCBAS (SOLSM78)
File1Control = TapeUnit + 1

;; File 2's <FileControl>.
;; Also: FCBA2 (SOLSM78)
File2Control = File1Control + .sizeof(FileControl)

;; File 1's buffer of 256 bytes, and then file 2's.
;; Also: FBUF1 (SOLSM78)
FileBuffers = File2Control + .sizeof(FileControl)
.assert FileBuffers = $C863, "Two file control blocks fit."

;; Where the memory SOLOS doesn't use starts, after 81 bytes that only CUTER uses. The stack comes down toward it.
;; Also: USARE (SOLSM78)
UserArea = FileBuffers + 2 * 256 + 81
.assert UserArea = $CAB4, "The user area is where the listing has it."
