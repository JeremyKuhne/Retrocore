; retrocore: style=strict

;; The constants of the Interface 1's ROM.

; Ports.

;; The tape of the Microdrive that is on: a byte to read or write, for which the Z80 waits.
TapePort = $E7
;; The lines of the Microdrives, the network and the serial port. When written: from <COMMS_DATA> to `CONTROL_`. When
;; read: <WRITE_ENABLED>, <SYNC>, <GAP> and <DTR>.
ControlPort = $EF
;; The serial port's data, bit 7 when read, and the network's wire, bit 0. What bit 0 is when written, <COMMS_DATA>
;; decides.
LinePort = $F7

;; The bit of <ControlPort> for the line that chooses the Microdrives, and for what <LinePort> writes: 1 is for the
;; serial port, 0 for the network.
COMMS_DATA = %1
;; The bit of <ControlPort> that shifts the Microdrives' line, when it goes to 0.
COMMS_CLOCK = %10
;; <ControlPort> at rest: the tape is read, erasing is off, and nothing may send.
CONTROL_IDLE = %11101110
;; <ControlPort> to send through the serial port.
CONTROL_SERIAL = CONTROL_IDLE | COMMS_DATA
;; <ControlPort> to receive through the serial port: with CTS on.
CONTROL_CTS = %11111110
;; <ControlPort> for the network: the Z80 waits until its wire is active when it reads <LinePort>.
CONTROL_NET_WAIT = %11001110
;; <ControlPort> to erase the tape.
CONTROL_ERASE = %11100110
;; <ControlPort> to write on the tape.
CONTROL_WRITE = %11100010
;; The bit of <ControlPort> that is 0 while the cartridge is protected against writing, or there is none.
WRITE_ENABLED = %1
;; The bit of <ControlPort> that is 0 after a preamble's end, when the bytes can be read.
SYNC = %10
;; The bit of <ControlPort> that is 1 in a gap of the tape.
GAP = %100
;; The bit of <ControlPort> that is 1 while the other end of the serial port takes characters.
DTR = %1000

; The system variables and the channels.

;; The bytes of the interface's system variables.
INTERFACE_VARIABLES_SIZE = $3A
;; The bytes of the channels that the Spectrum's ROM makes, without the `$80` after them.
STANDARD_CHANNELS_SIZE = $14
;; The bit of a channel's letter for one that lasts for a statement.
TEMPORARY = %10000000
;; The number of the bit <TEMPORARY>.
TEMPORARY_BIT = 7
;; <Baud> for 9600 baud, the rate at the start.
BAUD_9600 = $0C
;; The line feed that follows an ENTER on the serial port.
LINE_FEED = $0A
;; The columns between the places that PRINT's comma goes to on the serial port.
TAB_WIDTH = 8

; The Microdrives.

;; The bytes in a drive's map: a bit for each of the 256 numbers a sector can have, 1 if it isn't free.
MAP_SIZE = 32
;; The bytes before a block: ten 0s and two `$FF`s.
PREAMBLE_SIZE = 12
;; The bytes in a header, and in a record before its data, without their checksums.
DESCRIPTOR_SIZE = 14
;; The bytes of data in a record.
RECORD_SIZE = 512
;; The bytes to write for a header, which are a few more than it has.
HEADER_BLOCK_SIZE = 30
;; The bytes to write for a record, with its preamble and checksums.
RECORD_BLOCK_SIZE = PREAMBLE_SIZE + DESCRIPTOR_SIZE + 1 + RECORD_SIZE + 4
;; The characters in the name of a file or a cartridge.
FILE_NAME_LENGTH = 10
;; The names that CAT shows at most.
MAXIMUM_NAMES = 50
;; The bytes at the start of a saved file, from <FileType> on.
FILE_HEADER_SIZE = 9
;; The byte that FORMAT fills a sector with.
FORMAT_BYTE = $FC
;; The bytes that FORMAT writes after a sector's data. It reads all but the last two.
FORMAT_TAIL_SIZE = 102
.if VERSION = VERSION_1
;; How many sectors the hook codes for a sector look at, before they give up.
SECTORS_TO_LOOK_AT = $F0
.else
;; How many sectors the hook codes for a sector look at, before they give up.
SECTORS_TO_LOOK_AT = $FF
.endif

; The network.

;; The bytes of a packet before its data.
NETWORK_HEADER_SIZE = 8

; The hook codes and the errors.

;; The first <HookCode>. Any code after `RST $08` that is less is an <ErrorCode>.
FIRST_HOOK_CODE = $1B

;; What a program has after a `RST $08` to call this ROM. <HookRoutines> has their routines.
.enum HookCode
    READ_KEY = FIRST_HOOK_CODE  ;; waits for a key
    PRINT_TO_SCREEN             ;; prints a character on the upper screen
    RECEIVE_SERIAL_BYTE         ;; receives a byte from the serial port
    SEND_SERIAL_BYTE            ;; sends a byte through the serial port
    PRINT_TO_PRINTER            ;; prints a character on the printer
    TEST_KEYS                   ;; tells whether a key is down
    SET_MOTOR                   ;; starts a drive's motor, or stops all
    OPEN_FILE                   ;; opens a file
    CLOSE_FILE                  ;; closes a file
    ERASE_FILE                  ;; erases a file
    READ_NEXT_RECORD            ;; reads a file's next record
    WRITE_BUFFER                ;; writes a record to a free sector
    READ_CHOSEN_RECORD          ;; reads a file's record by its number
    READ_CHOSEN_SECTOR          ;; reads a sector by its number
    READ_NEXT_SECTOR            ;; reads the next sector
    WRITE_CHOSEN_SECTOR         ;; writes a sector by its number
    MAKE_MICRODRIVE_CHANNEL     ;; makes a channel of a drive. The first version opens a file instead
    REMOVE_MICRODRIVE_CHANNEL   ;; removes a drive's channel
    MAKE_NETWORK_CHANNEL        ;; makes a network channel
    CLOSE_NETWORK               ;; closes a network channel
    GET_PACKET                  ;; receives a packet
    SEND_PACKET                 ;; sends a packet
    MAKE_VARIABLES              ;; makes the interface's system variables
    CALL_SHADOW_ROM             ;; calls a routine of this ROM, by <HookAddress>
    READ_NEXT_DESCRIPTOR        ;; reads what the next sector has, without its data. Not in the first version
    OPEN_SERIAL_BYTES           ;; makes a `b` channel. Not in the first version
.endenum

;; The errors of this ROM. The byte after a `RST $20` is one of these.
.enum Interface1Error
    PROGRAM_FINISHED = $FF  ;; Program finished
    NONSENSE = 0            ;; Nonsense in BASIC
    INVALID_STREAM          ;; Invalid stream number
    INVALID_DEVICE          ;; Invalid device expression
    INVALID_NAME            ;; Invalid name
    INVALID_DRIVE           ;; Invalid drive number
    INVALID_STATION         ;; Invalid station number
    MISSING_NAME            ;; Missing name
    MISSING_STATION         ;; Missing station number
    MISSING_DRIVE           ;; Missing drive number
    MISSING_BAUD_RATE       ;; Missing baud rate
    HEADER_MISMATCH         ;; Header mismatch error, which nothing reports
    STREAM_OPEN             ;; Stream already open
    WRITING_READ_FILE       ;; Writing to a 'read' file
    READING_WRITE_FILE      ;; Reading a 'write' file
    WRITE_PROTECTED         ;; Drive 'write' protected
    MICRODRIVE_FULL         ;; Microdrive full
    NO_MICRODRIVE           ;; Microdrive not present
    FILE_NOT_FOUND          ;; File not found
    HOOK_CODE               ;; Hook code error
    CODE_ERROR              ;; CODE error
    MERGE_ERROR             ;; MERGE error
    VERIFICATION            ;; Verification has failed
    WRONG_FILE_TYPE         ;; Wrong file type
.endenum
