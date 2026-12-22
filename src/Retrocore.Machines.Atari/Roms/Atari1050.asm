;; ATARI 1050 DISK DRIVE FIRMWARE ($F000-$FFFF), REVISIONS H, J, K AND L
;;
;; The 4K ROM of the 1050's own computer: a 6507 at 1 MHz with no interrupts, a 6532 RIOT (its 128 bytes of RAM, its
;; timer and its two ports), 128 bytes of 6810 RAM and a WD2793 floppy controller. It answers the computer's SIO command
;; frames for its drive number: Read ('R'), Put ('P'), Write with verify ('W'), Status ('S'), Format ('!') and Format
;; enhanced ('"'), on single-sided disks of 40 tracks of 128-byte sectors: 18 a track in single density (FM), numbered
;; from 1 to 720, or 26 in enhanced density (MFM), from 1 to 1,040. Two commands more, $23 and $24, are for the factory:
;; they seek and step the head, time the disk and burn the drive in (COMMAND_DIAGNOSE).
;;
;; The firmware does by hand what most drives leave to their controller:
;;
;; - The serial bus: it shifts each bit in and out through the RIOT's port B at 19,200 baud, some 52 cycles a bit.
;; - The head: the RIOT's port B drives the stepper's four phases, one at a time, two of them to a track. The
;;   controller's track 0 line is a light sensor, which its status shows, so the drive steps out until the sensor's
;;   light is cut off.
;; - The index: the WD2793's index input is the RIOT's interrupt, so the timer, not the disk's index hole, tells the
;;   controller when to give up on a sector and when to start and end writing a track.
;; - The density: when a disk goes in (the controller's READY is the switch its lever closes), the drive reads an ID
;;   field of track 0, in enhanced density and then, if it can't, takes the disk to be single density (FIND_DENSITY).
;; - The controller's data bus is true, unlike the 810's, and the disks are the 810's, so the firmware complements each
;;   byte of a sector's data as it reads or writes it.
;;
;; The 6507 sees neither A8 nor A11 here, so the stack's page 1 is page 0, the 256 bytes of both RAMs. BUFFER, a sector,
;; is the 6810's; the rest is the RIOT's, with the stack coming down from $FF. The work bytes share addresses.
;;
;; VERSION selects the build: VERSION_L (the default), VERSION_K, VERSION_J or VERSION_H. What changed:
;;
;; - J from H: one instruction, which makes a received bit a cycle longer (RECEIVE_BYTE).
;; - K from J: RECEIVE_BYTE is another cycle longer a bit and samples the first 6 cycles later; the sum of the ROM
;;   is tested, where the test before couldn't fail; the drive no longer starts the motor to read or write a sector
;;   with no disk in; the burn-in has pauses with the motor off (COOL_DOWN), and no longer looks for a missing or
;;   protected disk itself, as its format does; a sector that isn't found on its second try is counted once, not
;;   again and again until it's found or the count is full (LOG_ERROR); and Diagnose Result's last three bytes start
;;   with the revision (REVISION).
;; - L from K: the controller reads and writes sectors whatever side their ID fields give (FDC_READ_SECTOR), where the
;;   others want side 0.
;;
;; Maintained by hand; each build assembles byte-identically to its ROM.

.cpu Mos6502

VERSION_H = 8                       ;; revision H, the earliest known
VERSION_J = 10                      ;; revision J
VERSION_K = 11                      ;; revision K
VERSION_L = 12                      ;; revision L, the latest

.ifndef VERSION
VERSION = VERSION_L
.endif
.assert VERSION = VERSION_H || VERSION >= VERSION_J && VERSION <= VERSION_L, "VERSION is VERSION_H, _J, _K or _L."

; The 6810's 128 bytes, at $0000-$007F.

BUFFER = $0000                      ;; a sector's 128 bytes, received, read, written or sent

DIAGNOSE_WHICH = BUFFER             ;; Diagnose's data frame: which test (DIAGNOSE_...)
DIAGNOSE_VALUE = BUFFER+$01         ;; Diagnose's data frame: the test's value, a word for the burn-in's passes
DIAGNOSE_HEADER = BUFFER+$03        ;; Diagnose's data frame: ten bytes for the burn-in's log

SPEED_COUNT = BUFFER                ;; Diagnose Result's data frame: the count, low byte then high byte
ID_FIELD = BUFFER+$7A               ;; the ID field READ_ID read: track, side, sector, length and CRC
SPEED_REVISION = BUFFER+$7D         ;; DISK_SPEED's data frame: the ROM's three bytes at REVISION

; A sector's data field for a format, last byte first. It runs over into FRAME_DEVICE to FRAME_AUX2.

BUFFER_AFTER_CRC = BUFFER+$01       ;; the byte after the data field's CRC
BUFFER_CRC = BUFFER+$02             ;; FORMAT_CRC, for the data field's CRC
BUFFER_FILL = BUFFER+$03            ;; the 128 bytes of data
BUFFER_DATA_MARK = BUFFER+$83       ;; the data field's mark

; The RIOT's 128 bytes, at $0080-$00FF. The stack starts at $01FF, which is $00FF.

FRAME_DEVICE = $80                  ;; the command frame's device: '1' to '4' for drives 1 to 4
FRAME_COMMAND = $81                 ;; the command frame's command
FRAME_AUX1 = $82                    ;; the command frame's first auxiliary byte: the sector's low byte
FRAME_AUX2 = $83                    ;; the command frame's second auxiliary byte: the sector's high byte
FRAME_SIZE = 5                      ;; the bytes in a command frame, its checksum included

; A sector's ID field for a format, last byte first, from FORMAT_ID-5: the CRC, length, sector, side, track and mark.

FORMAT_SECTOR = $87                 ;; the ID field's sector
FORMAT_TRACK = $89                  ;; the ID field's track
FORMAT_ID = $8A                     ;; the ID field's mark, the first of its bytes to go

IDLE_COUNT = $8B                    ;; IDLE's count of its turns with the motor on and no command, a word
TARGET_TRACK = $8D                  ;; the track to work on, for SEEK
TARGET_SECTOR = $8E                 ;; the sector to work on, on its track
CONTROLLER_STATUS = $8F             ;; the WD2793's status after the last command, for a Status command
DRIVE_STATUS = $90                  ;; the drive's status, for a Status command (STATUS_...)
RESULT = $91                        ;; how a frame, a command or a part of one went (RESULT_...)
COUNT = $92                         ;; the bytes left in a frame, or the tries left
STEP_DIRECTION = $93                ;; which way STEP goes: IN or OUT
SPEED_TEST = $94                    ;; the test Diagnose Result runs: 0 for DISK_SPEED, or SPEED_TEST_SPIN_UP
DIVISOR = $95                       ;; SUBTRACT_TRACK's work
ERROR_FLAG = $96                    ;; LOG_ERROR's error (ERROR_...)
MISMATCH_REPEATS = $97              ;; not 0 if a sector that didn't compare differed again, read again
COMMAND_INDEX = $98                 ;; the command's place in COMMANDS
LOG_POINTER = $98                   ;; READ_LOG's pointer to a sector's record in BUFFER, a word
COMMAND_VECTOR = $99                ;; RUN_COMMAND's jump
SAVED_ORDER = $9A                   ;; Y, in LOG_ERROR
LAST_READY = $9B                    ;; the controller's READY when FOLLOW_READY last saw it change, in bit 7
BURN_IN_PATTERN = $9C               ;; the burn-in's pattern: 0 for PATTERN1, $FF for PATTERN2
PASSES = $9D                        ;; the burn-in's passes left, a word
STEP_PHASE = $9F                    ;; the stepper's phase that's on, by its place in PHASES
NOT_FOUND_ONCE = $A0                ;; not 0 once LOG_ERROR has seen a sector not found
TRY_AGAIN = $A1                     ;; not 0 when LOG_ERROR's caller should try the sector again
WRITING = $A2                       ;; $FF while a burn-in writes a track, 0 while it reads one
MISMATCH_INDEX = $A3                ;; where in BUFFER a sector last didn't compare
ERROR_COUNTER = $A4                 ;; LOG_ERROR's place in the record
STATUS_BLOCK = $A5                  ;; Status's data frame, 4 bytes
BURN_IN_HEADER = $A5                ;; the ten bytes of DIAGNOSE_HEADER, while a burn-in starts
STEPS_TAKEN = $AF                   ;; the steps STEP_PHASES has taken, up to STEPS_LIMIT
STEPS_LEFT = $B0                    ;; SEEK_BY's half tracks left

SEND_BITS = $B1                     ;; SEND_BYTE's byte, shifted out from bit 0
CHECKSUM = $B1                      ;; RECEIVE_FRAME's sum
SECTOR_NUMBER = $B1                 ;; FIND_SECTOR's number, less the tracks so far, a word
DELAY_TENTHS = $B1                  ;; LONG_DELAY's tenths of a second left
FIRST_TRACK = $B1                   ;; the first track of a burn-in's pair
SINGLE_DENSITY = $B1                ;; CHECK_TRACKS's density: V after a BIT is set for single
SAVED_A = $B2                       ;; A, in SEND_BYTE
DELAY_QUARTERS = $B2                ;; LONG_DELAY's quarters of a tenth left
SECOND_TRACK = $B2                  ;; the second track of a burn-in's pair
ORDER_INDEX = $B2                   ;; CHECK_TRACKS's place in FORMAT_ORDER
SAVED_X = $B3                       ;; X, in SEND_BYTE and RECEIVE_BYTE
PAIRS_LEFT = $B3                    ;; the pairs of tracks a burn-in has left
TRACKS_LEFT = $B3                   ;; the tracks a burn-in has left
.if VERSION = VERSION_J
IDLE_BYTE = $B6                     ;; a byte nothing reads, which RECEIVE_BYTE shifts to spend 5 cycles
.endif

; The 6532's registers, at $0280-$029F.

RIOT_PORTA = $0280                  ;; port A (PA_...)
RIOT_DDRA = $0281                   ;; port A's directions: 1 for an output
RIOT_PORTB = $0282                  ;; port B (PB_...)
RIOT_DDRB = $0283                   ;; port B's directions: 1 for an output
RIOT_TIMER_IRQ_OFF = $0296          ;; read: the timer, clearing its interrupt and turning it off
RIOT_TIMER_64 = $0296               ;; written: starts the timer counting every 64 cycles, with no interrupt
RIOT_TIMER_1024 = $0297             ;; written: starts the timer counting every 1,024 cycles, with no interrupt
RIOT_FLAGS = $029F                  ;; read: the interrupt flags, the timer's in bit 7
RIOT_TIMER_1024_IRQ = $029F         ;; written: starts the timer counting every 1,024 cycles, with its interrupt

; Port A's lines.

PA_DRQ = $80                        ;; input: the WD2793's DRQ, 1 when it has a byte or wants one (N after a BIT)
PA_IRQ = $40                        ;; input: the RIOT's interrupt, 0 once the timer has run out (V after a BIT)
PA_SINGLE_DENSITY = $20             ;; output: 1 for single density (FM), 0 for enhanced (MFM)
PA_PRECOMPENSATE = $10              ;; output: 1 for write precompensation
PA_MOTOR_OFF = $08                  ;; output: 0 runs the spindle motor
PA_DRIVE = $03                      ;; inputs: the drive-number switches, the place of the number in DRIVE_NUMBERS
PA_OUTPUTS = PA_SINGLE_DENSITY|PA_PRECOMPENSATE|PA_MOTOR_OFF|$04 ;; port A's outputs, and PA2, which goes nowhere

; Port B's lines.

PB_COMMAND = $80                    ;; input: the bus's command line, 1 while it's asserted (N after a BIT)
PB_DATA_IN = $40                    ;; input: the computer's serial data out, complemented (V after a BIT)
PB_PHASES = $3C                     ;; outputs: the stepper's phases 1 (PB5) to 4 (PB2), 0 for the one that's on
PB_POWER = $02                      ;; input: 0 while the computer is on
PB_DATA_OUT = $01                   ;; output: the drive's serial data to the computer
PB_OUTPUTS = PB_PHASES|PB_DATA_OUT  ;; port B's outputs

; The WD2793, at $0400-$0403.

FDC_STATUS = $0400                  ;; read: the WD2793's status
FDC_COMMAND = $0400                 ;; written: a command for the WD2793
FDC_TRACK = $0401                   ;; the WD2793's track register: the track the head is on
FDC_SECTOR = $0402                  ;; the WD2793's sector register
FDC_DATA = $0403                    ;; the WD2793's data register

; The WD2793's commands.

FDC_STEP_IN = $48                   ;; Step In, at 6 ms, not updating the track; its step line goes nowhere, so a timer
.if VERSION = VERSION_L
FDC_READ_SECTOR = $88               ;; Read Sector, from either side
FDC_WRITE_SECTOR = $A8              ;; Write Sector, from either side, with a normal data mark
.else
FDC_READ_SECTOR = $82               ;; Read Sector, from side 0
FDC_WRITE_SECTOR = $A2              ;; Write Sector, from side 0, with a normal data mark
.endif
FDC_READ_ADDRESS = $C0              ;; Read Address: the next ID field's six bytes
FDC_FORCE_INTERRUPT = $D0           ;; Force Interrupt, with no interrupt: ends the command in progress
FDC_WRITE_TRACK = $F0               ;; Write Track, from one index pulse to the next

; The WD2793's status, after a command that reads or writes unless it says otherwise.

FDC_NOT_READY = $80                 ;; the diskette enable switch is open: no disk
FDC_PROTECTED = $40                 ;; the disk is protected (V after a BIT)
FDC_DELETED_MARK = $20              ;; a read sector's data mark was a deleted one
FDC_NOT_FOUND = $10                 ;; no ID field was the sector's, or none came
FDC_CRC_ERROR = $08                 ;; a field's CRC was wrong
FDC_LOST_DATA = $04                 ;; a byte came or went too late
FDC_NOT_TRACK0 = $04                ;; after Force Interrupt or a step: the track 0 line, set while the head is off it
FDC_BUSY = $01                      ;; a command is in progress

; The bytes of a format, as Write Track takes them. The gaps, marks and sectors of single density are in FM.

FORMAT_GAP = $4E                    ;; enhanced density: a gap byte
FORMAT_SYNC = $00                   ;; a sync byte, and single density's gap byte
FORMAT_INDEX_SYNC = $F6             ;; enhanced density: writes a $C2 with a clock missing, before the index mark
FORMAT_ID_SYNC = $F5                ;; enhanced density: writes a $A1 before a field's mark, starting the CRC
FORMAT_INDEX_MARK = $FC             ;; the index mark
FORMAT_CRC = $F7                    ;; writes the field's two CRC bytes
FDC_ID_MARK = $FE                   ;; an ID field's mark
FDC_DATA_MARK = $FB                 ;; a data field's mark

; The drive's status (DRIVE_STATUS), as a Status command returns it.

STATUS_BAD_COMMAND = $01            ;; a command frame was refused since the last command
STATUS_BAD_DATA = $02               ;; a data frame was refused since the last command
STATUS_FAILED = $04                 ;; the last command failed
STATUS_WRITE_PROTECTED = $08        ;; the disk is protected
STATUS_MOTOR_ON = $10               ;; the motor is running
STATUS_NEVER_SET = $60              ;; bits the drive only clears
STATUS_ENHANCED = $80               ;; the disk is in enhanced density
STATUS_SIZE = 4                     ;; the bytes in the status block

; RESULT, tested with BIT for its two high bits.

RESULT_GOOD = $00                   ;; the operation succeeded
RESULT_DATA_FOLLOWS = $01           ;; the command frame is good, and a data frame follows it
RESULT_REFUSED = $40                ;; the frame, or the command in it, is no good (V after a BIT)
RESULT_FAILED = $80                 ;; the operation failed, or the frame is for another drive (N after a BIT)

; The bus.

SIO_ACK = 'A'                       ;; the acknowledgement of a frame
SIO_NAK = 'N'                       ;; the refusal of a frame
SIO_COMPLETE = 'C'                  ;; the command succeeded
SIO_ERROR = 'E'                     ;; the command failed

; The disk.

TRACKS = 40                         ;; tracks on a disk
SECTORS = 18                        ;; sectors on a track in single density
SECTORS_ENHANCED = 26               ;; sectors on a track in enhanced density
SECTOR_SIZE = 128                   ;; bytes in a sector
LAST_SECTOR = TRACKS*SECTORS        ;; the highest sector number in single density, 720
LAST_SECTOR_ENHANCED = TRACKS*SECTORS_ENHANCED ;; the highest sector number in enhanced density, 1,040
FORMAT_TIMEOUT = $E0                ;; the timeout the OS gives a format, in its units of about a second: 224

; The head.

IN = 1                              ;; STEP_DIRECTION's value for steps toward track 39
OUT = $FF                           ;; STEP_DIRECTION's value for steps toward track 0
PHASE_COUNT = 4                     ;; the stepper's phases
TRACK0_PHASE = 3                    ;; the phase that holds the head on track 0 and every second track from it
STEPS_LIMIT = 120                   ;; the half-track step of one move that ends at FAILED
PRECOMPENSATE_TRACK = 20            ;; the first track written with precompensation

; Times, in the RIOT's units of 1,024 us, and tries.

FRAME_TIME = 255                    ;; a whole frame: 261 ms
SEARCH_TIME = 230                   ;; an index pulse while the controller looks for a sector: 236 ms
DENSITY_TIME = 128                  ;; an ID field to come, in FIND_DENSITY: 131 ms
FORMAT_TIME = 210                   ;; a track's writing: 215 ms
INDEX_TIME = 1                      ;; the index pulse that starts a track's next try: 1 ms
FIRST_INDEX_TIME = 2                ;; the index pulse that starts a format's first track: 2 ms
TRIES = 2                           ;; the tries a sector gets; a format gives each track one more

; Diagnose's tests, by the first byte of its data frame.

SPEED_TEST_SPIN_UP = 1              ;; for Diagnose Result: SPIN_UP_TIME, where 0 is DISK_SPEED
DIAGNOSE_IDS = 2                    ;; DIAGNOSE_NEXT_IDS
DIAGNOSE_STEP = 3                   ;; DIAGNOSE_STEP_ONCE
DIAGNOSE_BURN_IN = 4                ;; BURN_IN
DIAGNOSE_SEEK = 5                   ;; DIAGNOSE_SEEK_TRACK
SPIN_UP_TRACK = 20                  ;; the track SPIN_UP_TIME reads

; The burn-in's patterns and its log: the sectors that hold it, their record for each sector, and track 0's header.

PATTERN1_EVEN = $6D                 ;; the first pattern's even bytes
PATTERN1_ODD = $B6                  ;; the first pattern's odd bytes
PATTERN2_EVEN = $DB                 ;; the second pattern's even bytes
PATTERN2_ODD = $66                  ;; the second pattern's odd bytes
LOG_LOW = 1                         ;; the sector with the records of sectors below LOG_HIGH_FROM
LOG_HIGH = 3                        ;; the sector with the records of the others
LOG_HIGH_FROM = 16                  ;; the first sector with its record in LOG_HIGH
FIRST_TESTED = 2                    ;; the place in FORMAT_ORDER of the first sector after the log's
LOG_MISMATCH_INDEX = 1              ;; a record's second byte: where in the sector it didn't compare
LOG_COUNTS_END = 7                  ;; a record's last byte, the last of its counts
BURN_IN_HEADER_SIZE = 10            ;; the bytes of the header the data frame gives
LOG_PASSES = 10                     ;; the header's passes done, a word
LOG_PASSES_WANTED = 12              ;; the header's passes wanted, a word

ERROR_MISMATCH = $01                ;; a sector differed, but only once; counted in the record's third byte
ERROR_CRC = $02                     ;; a sector's CRC was wrong; counted in the record's fourth byte
ERROR_READ_NOT_FOUND = $04          ;; a sector to read wasn't found; counted in the record's fifth byte
ERROR_LOST_DATA = $08               ;; a byte came too late; not counted
ERROR_MISMATCH_REPEATS = $10        ;; a sector differed twice or more; counted in the record's eighth byte
ERROR_LOG_LOST = $40                ;; a log sector wasn't found; counted in the record's sixth byte
ERROR_WRITE_NOT_FOUND = $80         ;; a sector to write wasn't found; counted in the record's seventh byte

.if VERSION >= VERSION_K
;; Pauses a burn-in with the motor off, in the builds that do.
;; See: <COOL_DOWN>
.macro PAUSE
    jsr COOL_DOWN
.endmacro
.else
;; Pauses a burn-in in later builds; nothing in this one.
.macro PAUSE
.endmacro
.endif

.org $F000

;; The stepper's phases, as port B's lines: 4, 3, 2 and 1, out from the center, the last holding the even tracks from
;; track 0.
;; See: <STEP_PHASES>
PHASES:
    .byte <(~$04), <(~$08), <(~$10), <(~$20)

;; A byte that makes the ROM's sum 0 (see RESET); in revisions H and J it doesn't.
CHECKSUM_FIX:
.if VERSION = VERSION_L
    .byte $38
.elseif VERSION = VERSION_K
    .byte $57
.else
    .byte $F6
.endif

;; The commands, in the order of COMMAND_LOW and COMMAND_HIGH: the first SECTOR_COMMANDS name a sector.
COMMANDS:
    .byte 'R', 'P', 'W', 'S', '!', '"', $23, $24
SECTOR_COMMANDS = 3                 ;; the commands of COMMANDS that name a sector
COMMANDS_SIZE = 8                   ;; the bytes in COMMANDS

;; The drive numbers, by the drive-number switches (PA_DRIVE).
DRIVE_NUMBERS:
    .byte '3', '2', '4', '1'

    .byte $FF, $00                      ; unused

;; Starts the drive on reset: tests the hardware, clears the RAM, runs the motor, finds track 0, tells the density of
;; the disk, if there is one, and goes to IDLE.
;;
;; A test that fails goes to FAILED, by way of BRK. The tests are the RIOT's ports, the WD2793's track and sector
;; registers, the time it takes for a step (still busy after 4 ms, done after 8: it takes 6 at 1 MHz), the sum of the
;; ROM and the RAM.
;; See: <FAILED>, <IDLE>
RESET:
    cld
    ldx #$FF
    txs
    lda #PA_OUTPUTS
    sta RIOT_DDRA
    lda #PA_MOTOR_OFF|PA_PRECOMPENSATE|PA_SINGLE_DENSITY
    sta RIOT_PORTA                      ; the motor off
    lda RIOT_PORTA
    and #PA_OUTPUTS
    cmp #PA_MOTOR_OFF|PA_PRECOMPENSATE|PA_SINGLE_DENSITY
    bne RESET_BAD
    lda #PB_OUTPUTS
    sta RIOT_DDRB                       ; PB0 and the phases are outputs
    lda #PB_PHASES|PB_DATA_OUT
    sta RIOT_PORTB                      ; the phases off, the line idle
    lda RIOT_PORTB
    and #PB_PHASES|PB_DATA_OUT
    cmp #PB_PHASES|PB_DATA_OUT
    bne RESET_BAD
    lda #FDC_FORCE_INTERRUPT
    sta FDC_COMMAND                     ; ends the Restore the controller starts at reset
    ldx #21
RESET_FDC_WAIT:
    dex
    bne RESET_FDC_WAIT
    lda FDC_STATUS
    and #FDC_BUSY
    bne RESET_BAD
    lda #$55
    sta FDC_TRACK
    sta FDC_SECTOR
    ldx #30                             ; the registers' time to take a byte
RESET_REGISTER_WAIT:
    dex
    bne RESET_REGISTER_WAIT
    eor FDC_TRACK
    bne RESET_BAD
    lda #$55
    eor FDC_SECTOR
    bne RESET_BAD
    lda #FDC_STEP_IN
    sta FDC_COMMAND
    ldx #40
    jsr DELAY
    lda FDC_STATUS
    and #FDC_BUSY
    beq RESET_BAD
    ldx #40                             ; 8 ms in all
    jsr DELAY
    lda FDC_STATUS
    and #FDC_BUSY
    bne RESET_BAD
    lda #>PHASES
    sta $01
    lda #$00
    sta BUFFER                          ; BUFFER points to the ROM
    clc
    tay
RESET_ROM_SUM:
    adc (BUFFER),y
    iny
    bne RESET_ROM_SUM
    inc $01
    bne RESET_ROM_SUM
.if VERSION >= VERSION_K
    ora #$00                            ; for Z: INC set it
.endif
    sta BUFFER
    beq RESET_RAM_FILL
RESET_BAD:
    brk
RESET_RAM_FILL:
    ldx #$00
RESET_RAM_FILL_BYTE:
    txa
    sta BUFFER,x
    inx
    bne RESET_RAM_FILL_BYTE
RESET_RAM_TEST:
    txa
    cmp BUFFER,x
    bne RESET_BAD
    dex
    bne RESET_RAM_TEST
    txa
RESET_RAM_CLEAR:
    sta BUFFER,x
    inx                                 ; X = 0: the whole of both RAMs, the stack's page being the same bytes
    bne RESET_RAM_CLEAR
    ldx #TRACK0_PHASE
    stx STEP_PHASE
    lda PHASES+TRACK0_PHASE             ; the phase that holds track 0
    and RIOT_PORTB
    sta RIOT_PORTB
    jsr KEEP_RUNNING
    lda #$00
    sta TARGET_TRACK
    jsr FIND_TRACK0_FROM_STOP
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    and #FDC_NOT_READY
    bne IDLE                            ; no disk
    jsr FIND_DENSITY

;; Waits for commands: follows the diskette enable switch, runs a command that arrives, and stops the motor when it has
;; run some seven seconds with none.
;; See: <FOLLOW_READY>, <POLL>, <KEEP_RUNNING>
IDLE:
    jsr FOLLOW_READY
    jsr POLL
    lda RIOT_PORTA
    and #PA_MOTOR_OFF
    bne IDLE                            ; the motor is stopped
    ldx #8
IDLE_WAIT:
    dex
    bne IDLE_WAIT
    inc IDLE_COUNT
    bne IDLE
    inc IDLE_COUNT+1
    bne IDLE
    jsr MOTOR_OFF
    jmp IDLE

;; Looks at the controller's READY, the diskette enable switch. When a disk has gone in, runs the motor and tells its
;; density; when it has come out, stops the motor.
;; Uses: A, X, Y
;; See: <FIND_DENSITY>, <MOTOR_OFF>
FOLLOW_READY:
    lda #FDC_NOT_READY
    and FDC_STATUS
    tax
    eor LAST_READY
    bne FOLLOW_READY_CHANGED
    rts
FOLLOW_READY_CHANGED:
    stx LAST_READY
    txa                                 ; N is READY's line: set for not ready
    bpl FOLLOW_READY_CLOSED
    jsr MOTOR_OFF
    jmp FOLLOW_READY_DONE
FOLLOW_READY_CLOSED:
    jsr KEEP_RUNNING
    jsr FIND_DENSITY
FOLLOW_READY_DONE:
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    rts

;; Stops the motor and turns the stepper's phases off.
;; Uses: A
;; Keeps: X, Y
MOTOR_OFF:
    lda RIOT_PORTA
    ora #PA_MOTOR_OFF
    sta RIOT_PORTA
    lda #PB_PHASES
    ora RIOT_PORTB
    sta RIOT_PORTB
    lda DRIVE_STATUS
    and #<(~STATUS_MOTOR_ON)
    sta DRIVE_STATUS
    rts

;; Runs the motor, holds the head with the phase it was left on, and waits half a second for the disk's speed.
;; Uses: A, X, Y, DELAY_TENTHS, DELAY_QUARTERS
MOTOR_ON:
    lda RIOT_PORTA
    and #<(~PA_MOTOR_OFF)
    sta RIOT_PORTA
    ldx STEP_PHASE
    lda RIOT_PORTB
    and PHASES,x
    sta RIOT_PORTB
    lda #$00
    sta IDLE_COUNT+1
    sta IDLE_COUNT
    lda DRIVE_STATUS
    ora #STATUS_MOTOR_ON
    sta DRIVE_STATUS
    ldx #5                              ; half a second
    jsr LONG_DELAY
    rts

;; Tells the disk's density: reads an ID field on track 0 in enhanced density, twice if need be, and takes the disk to
;; be single density if neither works. Leaves the controller in the disk's density, and the drive's status showing it.
;; Uses: A, X, Y
;; See: <READ_ID>
FIND_DENSITY:
    jsr FIND_TRACK0
    lda RIOT_PORTA
    and #<(~PA_SINGLE_DENSITY)
    sta RIOT_PORTA
    jsr READ_ID
    beq FIND_DENSITY_ENHANCED
    jsr READ_ID
    beq FIND_DENSITY_ENHANCED
    lda RIOT_PORTA
    eor #PA_SINGLE_DENSITY
    sta RIOT_PORTA
    lda DRIVE_STATUS
    and #<(~STATUS_ENHANCED)
    sta DRIVE_STATUS
    rts
FIND_DENSITY_ENHANCED:
    lda DRIVE_STATUS
    ora #STATUS_ENHANCED
    sta DRIVE_STATUS
    rts

;; Runs the motor if it's stopped, and starts its seven seconds again.
;; Uses: A, X, Y
;; See: <IDLE>
KEEP_RUNNING:
    lda RIOT_PORTA
    and #PA_MOTOR_OFF
    beq KEEP_RUNNING_CLEAR
    jsr MOTOR_ON
KEEP_RUNNING_CLEAR:
    lda #$00
    sta IDLE_COUNT
    sta IDLE_COUNT+1
    rts

;; Waits X times 100 us.
;; In: X = the count (0 for 256)
;; Out: X = 0, Y = 0
;; Keeps: A
DELAY:
    ldy #18
DELAY_LOOP:
    dey
    bne DELAY_LOOP
    dex
    nop
    nop
    bne DELAY
    rts

;; Waits X times 100 ms.
;; In: X = the count
;; Out: X = 0, Y = 0
;; Uses: DELAY_TENTHS, DELAY_QUARTERS
;; Keeps: A
LONG_DELAY:
    stx DELAY_TENTHS
LONG_DELAY_TENTH:
    ldy #4
    sty DELAY_QUARTERS
LONG_DELAY_QUARTER:
    ldx #250
    jsr DELAY
    dec DELAY_QUARTERS
    bne LONG_DELAY_QUARTER
    dec DELAY_TENTHS
    bne LONG_DELAY_TENTH
    rts

;; Waits 5 cycles for each of Y.
;; In: Y = the count
;; Out: Y = 0
;; Keeps: A, X
SHORT_DELAY:
    dey
    bne SHORT_DELAY
    rts

;; Finds track 0 at reset: steps in ten tracks first, in case the head is against its stop, then goes on into
;; FIND_TRACK0.
;; Uses: A, X, Y
FIND_TRACK0_FROM_STOP:
    lda #10
    jsr SEEK_BY

;; Finds track 0: steps the head out while the controller's status shows the track 0 line, then on until the phase that
;; holds track 0 is on, and sets the controller's track register to 0.
;;
;; The sensor's light is cut off at track 0, so the line is asserted (the status bit set) while the head is anywhere
;; else.
;; Out: A = 0, X = 0, Y = 0
;; Uses: STEP_DIRECTION, STEPS_TAKEN, STEPS_LEFT
;; See: <STEP>
FIND_TRACK0:
    jsr FDC_STOP
    jsr FDC_STOP
    lda #OUT
    sta STEP_DIRECTION
    lda #$00
    sta STEPS_TAKEN
    sta STEPS_LEFT
FIND_TRACK0_OUT:
    lda FDC_STATUS
    and #FDC_NOT_TRACK0
    beq FIND_TRACK0_PHASE
    jsr STEP
    jmp FIND_TRACK0_OUT
FIND_TRACK0_PHASE:
    lda STEP_PHASE
    cmp #TRACK0_PHASE
    beq FIND_TRACK0_DONE
    jsr STEP
    jmp FIND_TRACK0_PHASE
FIND_TRACK0_DONE:
    lda #$00
    sta FDC_TRACK
    sta STEPS_TAKEN
    ldx #200                            ; 20 ms to settle
    jsr DELAY
    rts

;; Steps the head half a track in STEP_DIRECTION and waits 10 ms for it. A 120th step since STEPS_TAKEN was cleared, or
;; a step with the motor stopped, goes to FAILED.
;; Out: X = 0, Y = 0
;; Uses: A
;; See: <STEP_PHASES>
STEP:
    jsr STEP_PHASES
    jsr FDC_STOP
    ldx #100                            ; 10 ms
    jmp DELAY

;; Turns the stepper's next phase on: one phase at a time holds the head, two to a track, and each pulls it half a track
;; from the last. The table's order is out, so the index goes down to step in.
;; In: STEP_DIRECTION = IN or OUT
;; Uses: A, X, Y
STEP_PHASES:
    inc STEPS_TAKEN
    lda STEPS_TAKEN
    cmp #STEPS_LIMIT
    bcs STEP_PHASES_FAILED
    lda RIOT_PORTA
    and #PA_MOTOR_OFF
    beq STEP_PHASES_NEXT
STEP_PHASES_FAILED:
    brk                                 ; to FAILED
STEP_PHASES_NEXT:
    ldx STEP_PHASE
    lda PHASES,x
    eor #$FF
    tay
    bit STEP_DIRECTION
    bpl STEP_PHASES_IN
    inx
    cpx #PHASE_COUNT
    bne STEP_PHASES_SET
    ldx #$00
    beq STEP_PHASES_SET
STEP_PHASES_IN:
    dex
    bpl STEP_PHASES_SET
    ldx #PHASE_COUNT-1
STEP_PHASES_SET:
    stx STEP_PHASE
    tya
    ora RIOT_PORTB
    and PHASES,x
    sta RIOT_PORTB                      ; the old phase off and the next on, together
    rts

;; Moves the head to TARGET_TRACK.
;;
;; The last half steps are always outward, so that play in the mechanism leaves the head in the same place from either
;; side: a seek in goes half a track too far and comes back. From track 20 in, the controller's write precompensation
;; goes on.
;; Out: zero = set if the head got there
;; Uses: A, X, Y, STEP_DIRECTION, STEPS_TAKEN, STEPS_LEFT
;; See: <STEP>
SEEK:
    jsr FDC_STOP
    lda TARGET_TRACK
    sec
    sbc FDC_TRACK
    bne SEEK_BY
    rts

;; Moves the head by a number of tracks, for SEEK and FIND_TRACK0_FROM_STOP. A distance of 60 tracks or more, which only
;; Diagnose can ask for, goes to FAILED (STEPS_LIMIT), but one of 64 or more finds track 0 again and leaves RESULT
;; failed.
;; In: A = the tracks, positive for in, with its sign in the flags
;; Out: X = 0, Y = 0
SEEK_BY:
    bmi SEEK_BY_OUT
    ldx #IN
    bpl SEEK_BY_DOUBLE
SEEK_BY_OUT:
    ldx #OUT
    eor #$FF
    clc
    adc #$01
SEEK_BY_DOUBLE:
    asl a
    bpl SEEK_BY_STEPS                   ; less than 64 tracks
    jsr FIND_TRACK0
    lda #RESULT_FAILED
    sta RESULT
    rts
SEEK_BY_STEPS:
    sta STEPS_LEFT
    stx STEP_DIRECTION
    lda #$00
    sta STEPS_TAKEN
SEEK_BY_STEP:
    jsr STEP
    dec STEPS_LEFT
    bne SEEK_BY_STEP
    bit STEP_DIRECTION
    bmi SEEK_BY_THERE                   ; the steps out are done
    lda #$FF
    sta STEPS_LEFT
    lda #$00
    sta STEPS_TAKEN
    jsr STEP                            ; half a track too far
    lda #OUT
    sta STEP_DIRECTION
    jsr STEP                            ; and back
    lda #$00
    sta STEPS_LEFT
    sta STEPS_TAKEN
SEEK_BY_THERE:
    lda TARGET_TRACK
    sta FDC_TRACK
    cmp #PRECOMPENSATE_TRACK
    bcc SEEK_BY_OUTER
    lda #PA_PRECOMPENSATE
    ora RIOT_PORTA
    bne SEEK_BY_SETTLE
SEEK_BY_OUTER:
    lda #<(~PA_PRECOMPENSATE)
    and RIOT_PORTA
SEEK_BY_SETTLE:
    sta RIOT_PORTA
    ldx #200                            ; 20 ms to settle
    jmp DELAY

;; Stops the controller's command as FDC_STOP does, twice, so that the second leaves the status of a type I command.
;; Out: A = 1, X = 0
;; Keeps: Y
;; See: <FDC_STOP>
FDC_STOP_TWICE:
    jsr FDC_STOP

;; Ends the controller's command, if one is running, and waits until it isn't busy.
;; Out: A = 1, X = 0
;; Keeps: Y
FDC_STOP:
    lda #FDC_FORCE_INTERRUPT
    sta FDC_COMMAND
    ldx #7
FDC_STOP_WAIT:
    dex
    bne FDC_STOP_WAIT
    lda #FDC_BUSY
FDC_STOP_BUSY:
    bit FDC_STATUS
    bne FDC_STOP_BUSY
    rts

;; Runs a command if the computer is on and holds the command line: receives the command frame, checks it, answers it,
;; takes the data frame that comes with some commands, and runs the command. A frame for another drive is let go by, and
;; one with a bad checksum gets no answer.
;; Uses: A, X, Y
;; See: <RECEIVE_COMMAND>, <CHECK_COMMAND>, <RUN_COMMAND>
POLL:
    lda #PB_POWER
    bit RIOT_PORTB
    bne POLL_NONE
    bmi POLL_FRAME
POLL_NONE:
    rts
POLL_FRAME:
    jsr RECEIVE_COMMAND
    bit RESULT
    bvs POLL_DONE                       ; a frame that didn't come whole gets no answer
    jsr CHECK_COMMAND
    bit RESULT
    bmi POLL_DONE                       ; for another drive
    bvc POLL_ACCEPT
    jsr SEND_NAK
    lda DRIVE_STATUS
    ora #STATUS_BAD_COMMAND
    sta DRIVE_STATUS
    bne POLL_DONE
POLL_ACCEPT:
    jsr SEND_ACK
    lda RESULT
    and #RESULT_DATA_FOLLOWS
    beq POLL_RUN
    jsr RECEIVE_DATA
    bit RESULT
    bvc POLL_ACKNOWLEDGE
    jsr SEND_NAK
    lda DRIVE_STATUS
    ora #STATUS_BAD_DATA
    sta DRIVE_STATUS
    bne POLL_DONE
POLL_ACKNOWLEDGE:
    jsr SEND_ACK
POLL_RUN:
    jsr RUN_COMMAND
    lda DRIVE_STATUS
    and #<(~(STATUS_BAD_COMMAND|STATUS_BAD_DATA))
    sta DRIVE_STATUS
POLL_DONE:
    ldx #FRAME_SIZE-1
    lda #$00
POLL_CLEAR:
    sta FRAME_DEVICE,x
    dex
    bpl POLL_CLEAR
    rts

;; Checks the command frame: its drive number against the switches, its command against COMMANDS, and, for a read or
;; write, its sector number, 1 to 720 or 1,040 as the disk's density has it.
;; Out: RESULT = RESULT_FAILED for another drive, RESULT_REFUSED for a command or sector this drive hasn't,
;;   RESULT_DATA_FOLLOWS or 0, COMMAND_INDEX = the command's place in COMMANDS
;; Uses: A, X, Y
CHECK_COMMAND:
    lda RIOT_PORTA
    and #PA_DRIVE
    tax
    lda DRIVE_NUMBERS,x
    cmp FRAME_DEVICE
    bne CHECK_COMMAND_OTHER_DRIVE
    ldx #COMMANDS_SIZE-1
    lda FRAME_COMMAND
CHECK_COMMAND_FIND:
    cmp COMMANDS,x
    beq CHECK_COMMAND_FOUND
    dex
    bpl CHECK_COMMAND_FIND
    bmi CHECK_COMMAND_REFUSE
CHECK_COMMAND_FOUND:
    stx COMMAND_INDEX
    cpx #SECTOR_COMMANDS
    bcs CHECK_COMMAND_GOOD
    lda FRAME_AUX1
    clc
    ora FRAME_AUX2
    beq CHECK_COMMAND_REFUSE            ; no sector 0
    lda RIOT_PORTA
    and #PA_SINGLE_DENSITY
    beq CHECK_COMMAND_ENHANCED
    ldx #<LAST_SECTOR
    ldy #>LAST_SECTOR
    bne CHECK_COMMAND_COMPARE
CHECK_COMMAND_ENHANCED:
    ldx #<LAST_SECTOR_ENHANCED
    ldy #>LAST_SECTOR_ENHANCED
CHECK_COMMAND_COMPARE:
    sec
    txa
    sbc FRAME_AUX1
    tya
    sbc FRAME_AUX2
    bcc CHECK_COMMAND_REFUSE
CHECK_COMMAND_GOOD:
    lda FRAME_COMMAND
    cmp COMMANDS+1
    beq CHECK_COMMAND_DATA
    cmp COMMANDS+2
    beq CHECK_COMMAND_DATA
    cmp COMMANDS+6
    beq CHECK_COMMAND_DATA
    lda #$00
    beq CHECK_COMMAND_SET
CHECK_COMMAND_DATA:
    lda #RESULT_DATA_FOLLOWS
CHECK_COMMAND_SET:
    sta RESULT
    rts
CHECK_COMMAND_OTHER_DRIVE:
    lda #RESULT_FAILED
    sta RESULT
    rts
CHECK_COMMAND_REFUSE:
    lda #RESULT_REFUSED
    sta RESULT
    rts

;; Sends ACK: the frame is taken.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_ACK:
    ldy #SIO_ACK
    jsr SEND_BYTE
    rts

;; Sends NAK: the frame is refused.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_NAK:
    ldy #SIO_NAK
    jsr SEND_BYTE
    rts

;; Sends Complete: the command succeeded.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_COMPLETE:
    ldy #SIO_COMPLETE
    jsr SEND_BYTE
    rts

;; Sends Error: the command failed.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_ERROR:
    ldy #SIO_ERROR
    jsr SEND_BYTE
    rts

.if VERSION >= VERSION_K
;; Receives a byte from the computer: waits for its start bit, then samples each bit near its middle, every 53 cycles:
;; 52.1 is 19,200 baud. When the timer runs out before the start bit comes, drops the return address and ends
;; RECEIVE_FRAME instead.
;; Out: A = the byte, Y = the byte
;; Keeps: X
;; Uses: SAVED_X
;; See: <RECEIVE_FRAME>
RECEIVE_BYTE:
    stx SAVED_X
RECEIVE_BYTE_START:
    bit RIOT_PORTA
    bvc RECEIVE_BYTE_TIMEOUT
    bit RIOT_PORTB
    bvc RECEIVE_BYTE_START
    sec
    lda #$80
    ldx #6
RECEIVE_BYTE_START_WAIT:
    dex
    bne RECEIVE_BYTE_START_WAIT
RECEIVE_BYTE_BIT:
    ldx #6
RECEIVE_BYTE_BIT_WAIT:
    dex
    bne RECEIVE_BYTE_BIT_WAIT
    nop
    nop
    nop
    bit RIOT_PORTB
    bvc RECEIVE_BYTE_ONE
    clc
    bcc RECEIVE_BYTE_SHIFT
RECEIVE_BYTE_ONE:
    sec                                 ; the line is complemented
    nop                                 ; as long as the branch
RECEIVE_BYTE_SHIFT:
    ror a
    bcc RECEIVE_BYTE_BIT
    tay
    ldx SAVED_X
    rts
RECEIVE_BYTE_TIMEOUT:
    pla                                 ; the return address
    pla
    jmp RECEIVE_FRAME_BAD
.endif

;; Receives the command frame into FRAME_DEVICE to FRAME_AUX2, and waits for the command line to go up.
;; Out: RESULT = 0, or RESULT_REFUSED for a frame that didn't come whole
;; Uses: A, X, Y, COUNT, CHECKSUM
RECEIVE_COMMAND:
    lda #FRAME_SIZE-1
    sta COUNT
    ldx #<FRAME_DEVICE
    jsr RECEIVE_FRAME
RECEIVE_COMMAND_LINE:
    bit RIOT_PORTB
    bmi RECEIVE_COMMAND_LINE
    rts

;; Receives a data frame into BUFFER, and waits 0.9 ms before it can be answered.
;; Out: RESULT = 0, or RESULT_REFUSED for a frame that didn't come whole
;; Uses: A, X, Y, COUNT, CHECKSUM
RECEIVE_DATA:
    lda #SECTOR_SIZE
    sta COUNT
    ldx #<BUFFER
    jsr RECEIVE_FRAME
    ldx #9
    jsr DELAY
    rts

;; Receives COUNT bytes and their checksum, the sum of the bytes with each carry added back, all within 261 ms.
;; In: X = where the bytes go, in page 0, COUNT = how many
;; Out: RESULT = 0, or RESULT_REFUSED for a bad checksum or a frame that didn't come whole
;; Uses: A, Y, COUNT, CHECKSUM
RECEIVE_FRAME:
    lda #FRAME_TIME
    jsr START_TIMER
    lda #0
    sta CHECKSUM
RECEIVE_FRAME_BYTE:
    jsr RECEIVE_BYTE
    sty BUFFER,x
    clc
    lda CHECKSUM
    adc BUFFER,x
    adc #$00
    sta CHECKSUM
    inx
    dec COUNT
    bne RECEIVE_FRAME_BYTE
    jsr RECEIVE_BYTE
    sty BUFFER,x
    lda CHECKSUM
    eor BUFFER,x
    beq RECEIVE_FRAME_END
RECEIVE_FRAME_BAD:
    lda #RESULT_REFUSED
RECEIVE_FRAME_END:
    sta RESULT
    lda RIOT_TIMER_IRQ_OFF
    rts

.if VERSION < VERSION_K
;; Receives a byte from the computer: waits for its start bit, then samples each bit near its middle, every 52 cycles in
;; revision J and 51 in H: 52.1 is 19,200 baud. When the timer runs out before the start bit comes, drops the return
;; address and ends RECEIVE_FRAME instead.
;; Out: A = the byte, Y = the byte
;; Keeps: X
;; Uses: SAVED_X
;; See: <RECEIVE_FRAME>
RECEIVE_BYTE:
    stx SAVED_X
RECEIVE_BYTE_START:
    bit RIOT_PORTA
    bvc RECEIVE_BYTE_TIMEOUT
    bit RIOT_PORTB
    bvc RECEIVE_BYTE_START
    sec
    lda #$80
    ldx #5
RECEIVE_BYTE_START_WAIT:
    dex
    bne RECEIVE_BYTE_START_WAIT
RECEIVE_BYTE_BIT:
    ldx #6
RECEIVE_BYTE_BIT_WAIT:
    dex
    bne RECEIVE_BYTE_BIT_WAIT
.if VERSION = VERSION_J
    lsr IDLE_BYTE                       ; only to take 5 cycles
.else
    nop
    nop
.endif
    bit RIOT_PORTB
    bvc RECEIVE_BYTE_ONE
    clc
    bcc RECEIVE_BYTE_SHIFT
RECEIVE_BYTE_ONE:
    sec                                 ; the line is complemented
    nop                                 ; as long as the branch
RECEIVE_BYTE_SHIFT:
    ror a
    bcc RECEIVE_BYTE_BIT
    tay
    ldx SAVED_X
    rts
RECEIVE_BYTE_TIMEOUT:
    pla                                 ; the return address
    pla
    jmp RECEIVE_FRAME_BAD
.endif

;; Sends COUNT bytes and their checksum to the computer.
;; In: X = where the bytes are, in page 0, COUNT = how many
;; Uses: A, X, Y, COUNT
;; See: <SEND_BYTE>
SEND_BYTES:
    lda #0
SEND_BYTES_LOOP:
    clc
    ldy BUFFER,x
    adc BUFFER,x
    adc #$00
    jsr SEND_BYTE
    inx
    dec COUNT
    bne SEND_BYTES_LOOP
    tay
    jsr SEND_BYTE
    rts

;; Sends BUFFER's 128 bytes as a data frame.
;; Uses: A, X, Y, COUNT
;; See: <SEND_BYTES>
SEND_BUFFER:
    lda #SECTOR_SIZE
    sta COUNT
    ldx #<BUFFER
    jmp SEND_BYTES

; retrocore: ignore=keeps:X -- the INC and DEC of SAVED_X cancel, and LDX loads it back
;; Sends a byte to the computer: a start bit and the 8 bits from bit 0, 51 or 52 cycles each (52.1 is 19,200 baud),
;; and a stop bit, which lasts until the next byte, at least the 41 cycles left here.
;; In: Y = the byte
;; Keeps: A, X
;; Uses: Y, SEND_BITS, SAVED_A, SAVED_X
SEND_BYTE:
    sty SEND_BITS
    sta SAVED_A
    stx SAVED_X
    ldy #8
    lda #<(~PB_DATA_OUT)
    and RIOT_PORTB
    sta RIOT_PORTB                      ; the start bit
    inc SAVED_X                         ; only to take 5 cycles
SEND_BYTE_BIT:
    ror SEND_BITS
    bcc SEND_BYTE_ZERO
    lda #PB_DATA_OUT
    ora RIOT_PORTB
    bne SEND_BYTE_WAIT
SEND_BYTE_ZERO:
    lda #<(~PB_DATA_OUT)
    and RIOT_PORTB
    nop                                 ; as long as the branch
SEND_BYTE_WAIT:
    ldx #5
SEND_BYTE_WAIT_LOOP:
    dex
    bne SEND_BYTE_WAIT_LOOP
    sta RIOT_PORTB
    dey
    bne SEND_BYTE_BIT
    ldx #6
SEND_BYTE_LAST:
    dex
    bne SEND_BYTE_LAST
    nop
    dec SAVED_X                         ; only to take 5 cycles
    lda #PB_DATA_OUT
    ora RIOT_PORTB
    sta RIOT_PORTB
    ldx #5
SEND_BYTE_STOP:
    dex
    bne SEND_BYTE_STOP
    ldx SAVED_X
    ldy SEND_BITS
    lda SAVED_A
    rts

;; Jumps to the command's routine, COMMAND_INDEX in COMMAND_LOW and COMMAND_HIGH.
RUN_COMMAND:
    ldx COMMAND_INDEX
    lda COMMAND_LOW,x
    sta COMMAND_VECTOR
    lda COMMAND_HIGH,x
    sta COMMAND_VECTOR+1
    jmp (COMMAND_VECTOR)

;; Finds a sector's track and its number on the track.
;; In: FRAME_AUX1, FRAME_AUX2 = the sector, from 1
;; Out: TARGET_TRACK = the track, TARGET_SECTOR = the sector on it, from 1
;; Uses: A, Y, SECTOR_NUMBER, DIVISOR
FIND_SECTOR:
    ldy FRAME_AUX1
    sty SECTOR_NUMBER
    ldy FRAME_AUX2
    sty SECTOR_NUMBER+1
    ldy #$00
    sty TARGET_TRACK
    sty TARGET_SECTOR
    iny
    jsr SUBTRACT_TRACK
    lda #PA_SINGLE_DENSITY
    and RIOT_PORTA
    bne FIND_SECTOR_SINGLE
    ldy #SECTORS_ENHANCED
    bne FIND_SECTOR_TRACK
FIND_SECTOR_SINGLE:
    ldy #SECTORS
FIND_SECTOR_TRACK:
    jsr SUBTRACT_TRACK
    bcc FIND_SECTOR_FOUND
    inc TARGET_TRACK
    bcs FIND_SECTOR_TRACK
FIND_SECTOR_FOUND:
    inc TARGET_SECTOR
    rts

;; Takes Y from SECTOR_NUMBER, for FIND_SECTOR.
;; In: Y = the number to take
;; Out: TARGET_SECTOR = SECTOR_NUMBER's low byte before, carry = clear if Y was more than SECTOR_NUMBER
;; Uses: A, SECTOR_NUMBER, DIVISOR
;; Keeps: X, Y
SUBTRACT_TRACK:
    sty DIVISOR
    sec
    lda SECTOR_NUMBER
    sta TARGET_SECTOR
    sbc DIVISOR
    sta SECTOR_NUMBER
    lda SECTOR_NUMBER+1
    sbc #$00
    sta SECTOR_NUMBER+1
    rts

;; Read ('R'): reads a sector and sends Complete, or Error if it couldn't be read, and then BUFFER either way.
;; See: <READ_TARGET>, <FINISH>
COMMAND_READ_SECTOR:
    jsr READ_TARGET
    jsr FINISH
    jmp SEND_BUFFER

;; Reads the command's sector into BUFFER, in two tries. Between them it finds track 0 again if the sector wasn't found,
;; and otherwise moves the head half a track out and back, to settle it anew.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y
;; See: <READ_SECTOR>
READ_TARGET:
    jsr START_DISK_COMMAND
    bit FDC_STATUS
    bpl READ_TARGET_TRY
    rts
READ_TARGET_TRY:
    jsr SEEK
    beq READ_TARGET_READ
    rts
READ_TARGET_READ:
    lda TARGET_SECTOR
    sta FDC_SECTOR
    jsr READ_SECTOR
    bne READ_TARGET_FAILED
    lda #RESULT_GOOD
    sta RESULT
    rts
READ_TARGET_FAILED:
    dec COUNT
    beq READ_TARGET_END
    lda FDC_STATUS
    and #FDC_NOT_FOUND
    beq READ_TARGET_NUDGE
    jsr FIND_TRACK0
    jmp READ_TARGET_TRY
READ_TARGET_NUDGE:
    lda #1
    cmp COUNT
    bne READ_TARGET_TRY
    lda #$00
    sta STEPS_TAKEN
    lda #OUT
    sta STEPS_LEFT
    sta STEP_DIRECTION
    jsr STEP
    lda #IN
    sta STEP_DIRECTION
    jsr STEP
    ldx #200                            ; 20 ms to settle
    jsr DELAY
    jmp READ_TARGET_TRY
READ_TARGET_END:
    rts

;; Gets ready for a command that reads or writes a sector: takes it to have failed until it hasn't, finds its track and
;; sector, and runs the motor (in revisions K and L, only with a disk in).
;; Out: RESULT = RESULT_FAILED, COUNT = TRIES
;; Uses: A, X, Y
;; See: <FIND_SECTOR>, <KEEP_RUNNING>
START_DISK_COMMAND:
    lda #RESULT_FAILED
    sta RESULT
    lda #TRIES
    sta COUNT
    jsr FIND_SECTOR
.if VERSION >= VERSION_K
    bit FDC_STATUS
    bmi START_DISK_COMMAND_END          ; no disk
.endif
    jsr KEEP_RUNNING
START_DISK_COMMAND_END:
    rts

;; Ends a command: keeps the controller's status for a Status command, sets or clears STATUS_FAILED, and sends Complete
;; or Error.
;; In: RESULT = the command's result
;; Uses: A, X, Y
FINISH:
    ldx #2
    jsr DELAY                           ; 0.2 ms
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    bit RESULT
    bmi FINISH_FAILED
    lda DRIVE_STATUS
    and #<(~(STATUS_FAILED|STATUS_NEVER_SET))
    sta DRIVE_STATUS
    jsr SEND_COMPLETE
    rts
FINISH_FAILED:
    lda DRIVE_STATUS
    ora #STATUS_FAILED
    sta DRIVE_STATUS
    jsr SEND_ERROR
    rts

;; Reads the sector the controller is set up for into BUFFER, complementing each byte. The timer gives the controller an
;; index pulse every 236 ms: after five the controller stops looking for the sector. It starts again if a byte was lost.
;; Out: zero = set if the sector read well
;; Uses: A, X
READ_SECTOR:
    ldx #$00
    lda #SEARCH_TIME
    jsr START_TIMER
    lda #FDC_READ_SECTOR
    sta FDC_COMMAND
READ_SECTOR_BYTE:
    bit RIOT_PORTA
    bvc READ_SECTOR_INDEX
    bpl READ_SECTOR_BYTE
    lda FDC_DATA
    eor #$FF
    sta BUFFER,x
    lda RIOT_TIMER_IRQ_OFF              ; clears the index pulse
    inx
    bpl READ_SECTOR_BYTE
    lda #FDC_BUSY
READ_SECTOR_END:
    bit FDC_STATUS
    bne READ_SECTOR_END
    lda FDC_STATUS
    and #FDC_LOST_DATA|FDC_CRC_ERROR|FDC_DELETED_MARK
    rts
READ_SECTOR_INDEX:
    lda FDC_STATUS
    and #FDC_BUSY
    beq READ_SECTOR_ENDED
    lda #SEARCH_TIME
    jsr START_TIMER
    bne READ_SECTOR_BYTE                ; always
READ_SECTOR_ENDED:
    lda RIOT_TIMER_IRQ_OFF
    lda FDC_STATUS
    and #FDC_LOST_DATA
    bne READ_SECTOR
    lda #1                              ; not zero: failed
    rts

;; Reads the next ID field into ID_FIELD, six bytes: the track, side, sector, length and CRC. Gives up after 131 ms.
;; Out: zero = set if one read well
;; Uses: A, X
READ_ID:
    ldx #<ID_FIELD
    lda #DENSITY_TIME
    jsr START_TIMER
    lda #FDC_READ_ADDRESS
    sta FDC_COMMAND
READ_ID_BYTE:
    bit RIOT_PORTA
    bvc READ_ID_NONE
    bpl READ_ID_BYTE
    lda FDC_DATA
    sta BUFFER,x
    lda RIOT_TIMER_IRQ_OFF              ; clears the index pulse
    inx
    bpl READ_ID_BYTE
    lda #FDC_BUSY
READ_ID_END:
    bit FDC_STATUS
    bne READ_ID_END
    lda FDC_STATUS
    and #FDC_LOST_DATA|FDC_CRC_ERROR
    rts
READ_ID_NONE:
    jsr FDC_STOP_TWICE
    lda #1                              ; not zero: failed
    rts

;; Starts the RIOT's timer, clearing its interrupt, the controller's index pulse: A times 1,024 us until the next.
;; In: A = the time
;; Keeps: A, X, Y
START_TIMER:
    sta RIOT_TIMER_64
    sta RIOT_TIMER_1024_IRQ
    rts

;; Put ('P'): writes a sector without checking it.
;; See: <WRITE_TARGET>, <FINISH>
COMMAND_PUT_SECTOR:
    jsr WRITE_TARGET
    jsr FINISH
    rts

;; Writes BUFFER to the command's sector.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y
;; See: <WRITE_TRIES>
WRITE_TARGET:
    jsr START_DISK_COMMAND
    bit FDC_STATUS
    bpl WRITE_TRIES
    rts

;; Writes BUFFER to TARGET_SECTOR on TARGET_TRACK, in COUNT tries, finding track 0 again between them.
;; In: RESULT = RESULT_FAILED
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT
;; See: <WRITE_SECTOR>
WRITE_TRIES:
    jsr SEEK
    beq WRITE_TRIES_WRITE
    rts
WRITE_TRIES_WRITE:
    lda TARGET_SECTOR
    sta FDC_SECTOR
    jsr WRITE_SECTOR
    bne WRITE_TRIES_FAILED
    lda #RESULT_GOOD
    sta RESULT
    rts
WRITE_TRIES_FAILED:
    dec COUNT
    beq WRITE_TRIES_END
    jsr FIND_TRACK0
    jmp WRITE_TRIES
WRITE_TRIES_END:
    rts

;; Writes BUFFER, each byte complemented, to the sector the controller is set up for, as READ_SECTOR reads one.
;; Out: zero = set if the sector was written
;; Uses: A, X
;; See: <READ_SECTOR>
WRITE_SECTOR:
    ldx #$00
    lda #SEARCH_TIME
    jsr START_TIMER
    lda #FDC_WRITE_SECTOR
    sta FDC_COMMAND
WRITE_SECTOR_BYTE:
    lda BUFFER,x
    eor #$FF
WRITE_SECTOR_WAIT:
    bit RIOT_PORTA
    bvc WRITE_SECTOR_INDEX
    bpl WRITE_SECTOR_WAIT
    sta FDC_DATA
    lda RIOT_TIMER_IRQ_OFF              ; clears the index pulse
    inx
    bpl WRITE_SECTOR_BYTE
    lda #FDC_BUSY
WRITE_SECTOR_END:
    bit FDC_STATUS
    bne WRITE_SECTOR_END
    lda FDC_STATUS
    and #FDC_LOST_DATA|FDC_CRC_ERROR
    rts
WRITE_SECTOR_INDEX:
    lda FDC_STATUS
    and #FDC_BUSY
    beq WRITE_SECTOR_ENDED
    lda #SEARCH_TIME
    jsr START_TIMER
    bne WRITE_SECTOR_BYTE               ; always
WRITE_SECTOR_ENDED:
    lda RIOT_TIMER_IRQ_OFF
    lda FDC_STATUS
    and #FDC_LOST_DATA
    bne WRITE_SECTOR
    lda FDC_STATUS
    rts

;; Write ('W'): writes a sector and reads it back to check it.
;; See: <WRITE_TARGET>, <CHECK_SECTOR>, <FINISH>
COMMAND_WRITE_SECTOR:
    jsr WRITE_TARGET
    bit RESULT
    bmi COMMAND_WRITE_SECTOR_DONE
    lda #TRIES
    sta COUNT
    jsr CHECK_SECTOR
COMMAND_WRITE_SECTOR_DONE:
    jsr FINISH
    rts

;; Checks the sector just written against BUFFER, in COUNT tries.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, COUNT
;; See: <COMPARE_SECTOR>
CHECK_SECTOR:
    lda #RESULT_FAILED
    sta RESULT
    jsr COMPARE_SECTOR
    bne CHECK_SECTOR_FAILED
    lda #RESULT_GOOD
    sta RESULT
    rts
CHECK_SECTOR_FAILED:
    dec COUNT
    bne CHECK_SECTOR
    rts

;; Reads the sector the controller is set up for, as READ_SECTOR does, comparing it with BUFFER. Stops at the first byte
;; that differs.
;; Out: zero = set if the sector read well and is BUFFER's, MISMATCH_INDEX = where it differed, if it did
;; Uses: A, X
;; See: <READ_SECTOR>
COMPARE_SECTOR:
    ldx #$00
    lda #SEARCH_TIME
    jsr START_TIMER
    lda #FDC_READ_SECTOR
    sta FDC_COMMAND
COMPARE_SECTOR_BYTE:
    bit RIOT_PORTA
    bvc COMPARE_SECTOR_INDEX
    bpl COMPARE_SECTOR_BYTE
    lda FDC_DATA
    eor #$FF
    cmp BUFFER,x
    bne COMPARE_SECTOR_DIFFERS
    lda RIOT_TIMER_IRQ_OFF              ; clears the index pulse
    inx
    bpl COMPARE_SECTOR_BYTE
    lda #FDC_BUSY
COMPARE_SECTOR_END:
    bit FDC_STATUS
    bne COMPARE_SECTOR_END
    lda FDC_STATUS
    and #FDC_LOST_DATA|FDC_CRC_ERROR|FDC_DELETED_MARK
    rts
COMPARE_SECTOR_INDEX:
    lda FDC_STATUS
    and #FDC_BUSY
    beq COMPARE_SECTOR_ENDED
    lda #SEARCH_TIME
    jsr START_TIMER
    bne COMPARE_SECTOR_BYTE             ; always
COMPARE_SECTOR_DIFFERS:
    lda RIOT_TIMER_IRQ_OFF              ; clears the index pulse
    stx MISMATCH_INDEX
    jsr FDC_STOP
    lda FDC_DATA
COMPARE_SECTOR_ENDED:
    lda RIOT_TIMER_IRQ_OFF
    lda FDC_STATUS
    and #FDC_LOST_DATA
    bne COMPARE_SECTOR
    lda #1                              ; not zero: failed
    rts

;; Status ('S'): sends the status block, four bytes: the drive's status, the controller's last, complemented, the time a
;; format may take, and 0.
;; See: <SEND_BYTES>
COMMAND_SEND_STATUS:
    jsr FDC_STOP_TWICE
    lda RIOT_PORTA
    and #PA_SINGLE_DENSITY
    beq COMMAND_SEND_STATUS_ENHANCED
    lda #<(~(STATUS_NEVER_SET|STATUS_ENHANCED))
    and DRIVE_STATUS
    jmp COMMAND_SEND_STATUS_PROTECTED
COMMAND_SEND_STATUS_ENHANCED:
    lda #STATUS_ENHANCED
    ora DRIVE_STATUS
COMMAND_SEND_STATUS_PROTECTED:
    bit FDC_STATUS
    bvc COMMAND_SEND_STATUS_UNPROTECTED
    ora #STATUS_WRITE_PROTECTED
    bne COMMAND_SEND_STATUS_SEND
COMMAND_SEND_STATUS_UNPROTECTED:
    and #<(~STATUS_WRITE_PROTECTED)
COMMAND_SEND_STATUS_SEND:
    ldx #0
    sta STATUS_BLOCK,x
    inx
    lda CONTROLLER_STATUS
    eor #$FF
    sta STATUS_BLOCK,x
    inx
    lda #FORMAT_TIMEOUT
    sta STATUS_BLOCK,x
    inx
    lda #0
    sta STATUS_BLOCK,x
    sta RESULT
    jsr SEND_COMPLETE
    ldx #STATUS_SIZE
    stx COUNT
    ldx #<STATUS_BLOCK
    jsr SEND_BYTES
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    rts

;; Format ('!'): formats the disk in single density, 18 sectors a track.
;; See: <FORMAT_SINGLE>, <FORMAT_REPLY>
COMMAND_FORMAT_SINGLE:
    jsr FORMAT_SINGLE

;; Ends a format: reads every sector back, if the tracks were written, then sends Complete or Error and a list of bad
;; sectors: $FFFF, its end, with none. This drive names none: a failure's list starts with sector 0.
;; In: RESULT = the format's result
;; See: <CHECK_TRACKS>
FORMAT_REPLY:
    bit RESULT
    bmi FORMAT_REPLY_ANSWER
    jsr CHECK_TRACKS
FORMAT_REPLY_ANSWER:
    lda RIOT_TIMER_IRQ_OFF
    jsr FINISH
    lda #$FF
    ldx #$00
FORMAT_REPLY_LIST:
    sta BUFFER,x
    inx
    bpl FORMAT_REPLY_LIST               ; 128 bytes
    bit RESULT
    bpl FORMAT_REPLY_SEND
    lda #$00
    sta BUFFER
    sta BUFFER+1
FORMAT_REPLY_SEND:
    jmp SEND_BUFFER

;; Writes the 40 tracks in single density.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRACK_SINGLE>
FORMAT_SINGLE:
    jsr START_FORMAT
    lda #$00
    sta BUFFER_AFTER_CRC
    lda RIOT_PORTA
    ora #PA_SINGLE_DENSITY
    sta RIOT_PORTA
FORMAT_SINGLE_TRACK:
    bit FDC_STATUS
    bmi FORMAT_SINGLE_FAILED
    bvs FORMAT_SINGLE_FAILED
    bpl FORMAT_SINGLE_WRITE
FORMAT_SINGLE_FAILED:
    lda #RESULT_FAILED
    sta RESULT
    rts
FORMAT_SINGLE_WRITE:
    jsr SEEK
    lda #TRIES
    sta COUNT
    jsr WRITE_TRACK_SINGLE
    ldx #FORMAT_TIME
    stx RIOT_TIMER_1024_IRQ
    bit RESULT
    bpl FORMAT_SINGLE_NEXT
    rts
FORMAT_SINGLE_NEXT:
    inc TARGET_TRACK
    inc FORMAT_TRACK
    lda #TRACKS
    cmp TARGET_TRACK
    bne FORMAT_SINGLE_TRACK
    rts

;; Formats the track under the head in single density (FM): the odd sectors, then the even ones, each an ID field and
;; 128 bytes that read as $00.
;;
;; The timer gives the controller the index pulse that starts the track, and the next, 215 ms on, ends it: a little more
;; than a turn of the disk at 288 rpm, 208 ms, so the last gap closes over the first. If the controller ends the command
;; sooner, or a byte comes late, tries again, COUNT times.
;; In: FORMAT_ID = the last of the ID field's bytes in reverse, BUFFER_AFTER_CRC = the first of the data field's in
;;   reverse
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, FORMAT_SECTOR
WRITE_TRACK_SINGLE:
    ldy #$00
    lda FORMAT_ORDER,y
    sta FORMAT_SECTOR
    lda #FDC_WRITE_TRACK
    sta FDC_COMMAND
    lda #FORMAT_TIME
WRITE_TRACK_SINGLE_FIRST:
    bit RIOT_PORTA
    bpl WRITE_TRACK_SINGLE_FIRST
    sty FDC_DATA                        ; the first byte, before the index pulse
WRITE_TRACK_SINGLE_SECOND:
    bit RIOT_PORTA
    bpl WRITE_TRACK_SINGLE_SECOND
    sty FDC_DATA                        ; the second: the track has started
    sta RIOT_TIMER_1024_IRQ
    lda #FORMAT_SYNC
    ldx #172
WRITE_TRACK_SINGLE_START_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_START_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_SINGLE_START_GAP
    lda #FORMAT_INDEX_MARK
WRITE_TRACK_SINGLE_INDEX_MARK:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_INDEX_MARK
    sta FDC_DATA
    lda #FORMAT_SYNC
    ldx #16
WRITE_TRACK_SINGLE_INDEX_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_INDEX_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_SINGLE_INDEX_GAP
    beq WRITE_TRACK_SINGLE_SECTOR       ; always
WRITE_TRACK_SINGLE_TRY_AGAIN:
    jmp WRITE_TRACK_SINGLE_RETRY
WRITE_TRACK_SINGLE_SECTOR:
    lda #FORMAT_SYNC
    ldx #6
WRITE_TRACK_SINGLE_SYNC:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_SYNC
    sta FDC_DATA
    dex
    bne WRITE_TRACK_SINGLE_SYNC
    ldx #5
WRITE_TRACK_SINGLE_ID:
    lda FORMAT_ID-5,x
WRITE_TRACK_SINGLE_ID_WAIT:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_ID_WAIT
    sta FDC_DATA
    dex
    bpl WRITE_TRACK_SINGLE_ID
    lda #FORMAT_SYNC
    ldx #17
WRITE_TRACK_SINGLE_ID_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_ID_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_SINGLE_ID_GAP
    ldx #<BUFFER_DATA_MARK
WRITE_TRACK_SINGLE_DATA:
    lda BUFFER_AFTER_CRC-1,x
WRITE_TRACK_SINGLE_DATA_WAIT:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_DATA_WAIT
    sta FDC_DATA
    dex
    bne WRITE_TRACK_SINGLE_DATA
    iny
    cpy #SECTORS/2                      ; past sector 17
    bne WRITE_TRACK_SINGLE_MORE
    ldy #SECTORS_ENHANCED/2
WRITE_TRACK_SINGLE_MORE:
    cpy #SECTORS_ENHANCED/2+SECTORS/2
    beq WRITE_TRACK_SINGLE_END          ; sector 18 was the last
    lda FORMAT_ORDER,y
    sta FORMAT_SECTOR
    lda #FORMAT_SYNC
    ldx #11
WRITE_TRACK_SINGLE_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_SINGLE_TRY_AGAIN
    bpl WRITE_TRACK_SINGLE_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_SINGLE_GAP
    jmp WRITE_TRACK_SINGLE_SECTOR
WRITE_TRACK_SINGLE_END:
    lda #FDC_BUSY
    ldx #FORMAT_SYNC
WRITE_TRACK_SINGLE_FILL:
    and FDC_STATUS
    beq WRITE_TRACK_SINGLE_ENDED
    bit RIOT_PORTA
    bpl WRITE_TRACK_SINGLE_FILL
    stx FDC_DATA                        ; zeros until the next index pulse
    jmp WRITE_TRACK_SINGLE_FILL
WRITE_TRACK_SINGLE_ENDED:
    lda FDC_STATUS
    and #FDC_LOST_DATA
    bne WRITE_TRACK_SINGLE_RETRY
    lda #RESULT_GOOD
WRITE_TRACK_SINGLE_RESULT:
    sta RESULT
    lda RIOT_TIMER_IRQ_OFF
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    rts
WRITE_TRACK_SINGLE_RETRY:
    jsr FDC_STOP
    dec COUNT
    bmi WRITE_TRACK_SINGLE_FAILED
    lda #INDEX_TIME
    sta RIOT_TIMER_1024_IRQ
    jmp WRITE_TRACK_SINGLE
WRITE_TRACK_SINGLE_FAILED:
    lda #RESULT_FAILED
    jmp WRITE_TRACK_SINGLE_RESULT

;; Format enhanced ($22): formats the disk in enhanced density, 26 sectors a track.
;; See: <FORMAT_ENHANCED>, <FORMAT_REPLY>
COMMAND_FORMAT_ENHANCED:
    jsr FORMAT_ENHANCED
    jmp FORMAT_REPLY

;; Writes the 40 tracks in enhanced density.
;; Out: RESULT = 0, or RESULT_FAILED, negative = set if it failed
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRACK_ENHANCED>
FORMAT_ENHANCED:
    jsr START_FORMAT
    lda #$00
    sta BUFFER_AFTER_CRC
    lda RIOT_PORTA
    and #<(~PA_SINGLE_DENSITY)
    sta RIOT_PORTA
FORMAT_ENHANCED_TRACK:
    bit FDC_STATUS
    bmi FORMAT_ENHANCED_FAILED
    bvs FORMAT_ENHANCED_FAILED
    bpl FORMAT_ENHANCED_WRITE
FORMAT_ENHANCED_FAILED:
    lda #RESULT_FAILED
    sta RESULT
    rts
FORMAT_ENHANCED_WRITE:
    jsr SEEK
    lda #TRIES
    sta COUNT
    jsr WRITE_TRACK_ENHANCED
    ldx #FORMAT_TIME
    stx RIOT_TIMER_1024_IRQ
    bit RESULT
    bpl FORMAT_ENHANCED_NEXT
    rts
FORMAT_ENHANCED_NEXT:
    inc TARGET_TRACK
    inc FORMAT_TRACK
    lda #TRACKS
    cmp TARGET_TRACK
    bne FORMAT_ENHANCED_TRACK
    rts

;; Formats the track under the head in enhanced density (MFM), as WRITE_TRACK_SINGLE does in single.
;; In: FORMAT_ID = the last of the ID field's bytes in reverse, BUFFER_AFTER_CRC = the first of the data field's in
;;   reverse
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, FORMAT_SECTOR
;; See: <WRITE_TRACK_SINGLE>
WRITE_TRACK_ENHANCED:
    ldy #$00
    lda FORMAT_ORDER,y
    sta FORMAT_SECTOR
    ldx #FORMAT_GAP
    lda #FDC_WRITE_TRACK
    sta FDC_COMMAND
WRITE_TRACK_ENHANCED_FIRST:
    bit RIOT_PORTA
    bpl WRITE_TRACK_ENHANCED_FIRST
    stx FDC_DATA
    txa
    ldx #FORMAT_TIME
WRITE_TRACK_ENHANCED_SECOND:
    bit RIOT_PORTA
    bpl WRITE_TRACK_ENHANCED_SECOND
    sta FDC_DATA
    stx RIOT_TIMER_1024_IRQ
    ldx #144
WRITE_TRACK_ENHANCED_START_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_START_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_START_GAP  ; 144 bytes, and then 256
WRITE_TRACK_ENHANCED_START_GAP2:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_START_GAP2
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_START_GAP2
    lda #FORMAT_SYNC
    ldx #12
WRITE_TRACK_ENHANCED_INDEX_SYNC:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_INDEX_SYNC
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_INDEX_SYNC
    lda #FORMAT_INDEX_SYNC
    ldx #3
WRITE_TRACK_ENHANCED_INDEX_SYNC2:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_INDEX_SYNC2
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_INDEX_SYNC2
    lda #FORMAT_INDEX_MARK
WRITE_TRACK_ENHANCED_INDEX_MARK:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_INDEX_MARK
    sta FDC_DATA
    lda #FORMAT_GAP
    ldx #50
WRITE_TRACK_ENHANCED_INDEX_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_INDEX_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_INDEX_GAP
    beq WRITE_TRACK_ENHANCED_SECTOR     ; always
WRITE_TRACK_ENHANCED_TRY_AGAIN:
    jmp WRITE_TRACK_ENHANCED_RETRY
WRITE_TRACK_ENHANCED_SECTOR:
    lda #FORMAT_SYNC
    ldx #12
WRITE_TRACK_ENHANCED_SYNC:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_SYNC
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_SYNC
    lda #FORMAT_ID_SYNC
    ldx #3
WRITE_TRACK_ENHANCED_ID_SYNC:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_ID_SYNC
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_ID_SYNC
    ldx #5
WRITE_TRACK_ENHANCED_ID:
    lda FORMAT_ID-5,x
WRITE_TRACK_ENHANCED_ID_WAIT:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_ID_WAIT
    sta FDC_DATA
    dex
    bpl WRITE_TRACK_ENHANCED_ID
    lda #FORMAT_GAP
    ldx #22
WRITE_TRACK_ENHANCED_ID_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_ID_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_ID_GAP
    lda #FORMAT_SYNC
    ldx #12
WRITE_TRACK_ENHANCED_DATA_SYNC:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_DATA_SYNC
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_DATA_SYNC
    lda #FORMAT_ID_SYNC
    ldx #3
WRITE_TRACK_ENHANCED_DATA_SYNC2:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_DATA_SYNC2
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_DATA_SYNC2
    ldx #<BUFFER_DATA_MARK
WRITE_TRACK_ENHANCED_DATA:
    lda BUFFER_AFTER_CRC-1,x
WRITE_TRACK_ENHANCED_DATA_WAIT:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_TRY_AGAIN
    bpl WRITE_TRACK_ENHANCED_DATA_WAIT
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_DATA
    iny
    lda FORMAT_ORDER,y
    bmi WRITE_TRACK_ENHANCED_END        ; past sector 26
    sta FORMAT_SECTOR
    lda #FORMAT_SYNC
    ldx #17
WRITE_TRACK_ENHANCED_GAP:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_RETRY
    bpl WRITE_TRACK_ENHANCED_GAP
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_GAP
    lda #FORMAT_GAP
    ldx #32
WRITE_TRACK_ENHANCED_GAP2:
    bit RIOT_PORTA
    bvc WRITE_TRACK_ENHANCED_RETRY
    bpl WRITE_TRACK_ENHANCED_GAP2
    sta FDC_DATA
    dex
    bne WRITE_TRACK_ENHANCED_GAP2
    jmp WRITE_TRACK_ENHANCED_SECTOR
WRITE_TRACK_ENHANCED_END:
    ldx #FORMAT_GAP
    lda #FDC_BUSY
WRITE_TRACK_ENHANCED_FILL:
    and FDC_STATUS
    beq WRITE_TRACK_ENHANCED_ENDED
    bit RIOT_PORTA
    bpl WRITE_TRACK_ENHANCED_FILL
    stx FDC_DATA                        ; a gap until the next index pulse
    jmp WRITE_TRACK_ENHANCED_FILL
WRITE_TRACK_ENHANCED_ENDED:
    lda FDC_STATUS
    and #FDC_LOST_DATA
    bne WRITE_TRACK_ENHANCED_RETRY
    lda #RESULT_GOOD
WRITE_TRACK_ENHANCED_RESULT:
    sta RESULT
    lda RIOT_TIMER_IRQ_OFF
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    rts
WRITE_TRACK_ENHANCED_RETRY:
    jsr FDC_STOP
    dec COUNT
    bmi WRITE_TRACK_ENHANCED_FAILED
    lda #INDEX_TIME
    sta RIOT_TIMER_1024_IRQ
    jmp WRITE_TRACK_ENHANCED
WRITE_TRACK_ENHANCED_FAILED:
    lda #RESULT_FAILED
    jmp WRITE_TRACK_ENHANCED_RESULT

;; The order a format writes a track's sectors in: the odd ones, then the even ones, ended by a byte over 127. Single
;; density leaves out those past 18, the last four of each half.
FORMAT_ORDER:
    .byte 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25
    .byte 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26
    .byte $FF

;; Gets ready to write the tracks: runs the motor, finds track 0, lays out the bytes of a sector's ID and data fields,
;; last first, and starts the timer for the first index pulse.
;; Uses: A, X, Y
START_FORMAT:
    jsr MOTOR_ON
    jsr FIND_TRACK0
    lda #$00
    sta TARGET_TRACK
    ldx #$00
    lda #$FF
START_FORMAT_FILL:
    sta BUFFER_FILL,x
    inx
    bpl START_FORMAT_FILL
    lda #FDC_DATA_MARK
    sta BUFFER_DATA_MARK
    lda #FORMAT_CRC                     ; written after the data's 128 bytes
    sta BUFFER_CRC
    sta FORMAT_ID-5
    lda #$00
    ldx #4
START_FORMAT_ID:
    sta FORMAT_ID-5,x
    dex
    bne START_FORMAT_ID
    lda #FDC_ID_MARK
    sta FORMAT_ID
    lda #FIRST_INDEX_TIME
    sta RIOT_TIMER_1024_IRQ
    rts

;; Reads back every sector of the disk after a format, from track 39 to track 0, each in two tries.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, ORDER_INDEX, SINGLE_DENSITY
;; See: <READ_SECTOR>
CHECK_TRACKS:
    lda #TRACKS-1
    sta TARGET_TRACK
    lda RIOT_PORTA
    and #PA_SINGLE_DENSITY
    asl a
    sta SINGLE_DENSITY
CHECK_TRACKS_TRACK:
    lda #$00
    sta ORDER_INDEX
    sta RESULT
    lda #TRIES
    sta COUNT
    jsr SEEK
CHECK_TRACKS_SECTOR:
    ldy ORDER_INDEX
    bit SINGLE_DENSITY
    bvc CHECK_TRACKS_READ
    cpy #SECTORS/2
    bne CHECK_TRACKS_LAST
    ldy #SECTORS_ENHANCED/2
    sty ORDER_INDEX
CHECK_TRACKS_LAST:
    cpy #SECTORS_ENHANCED/2+SECTORS/2
    beq CHECK_TRACKS_NEXT_TRACK         ; past sector 18
CHECK_TRACKS_READ:
    lda FORMAT_ORDER,y
    bmi CHECK_TRACKS_NEXT_TRACK
    sta TARGET_SECTOR
    sta FDC_SECTOR
    jsr READ_SECTOR
    bne CHECK_TRACKS_TRY
    inc ORDER_INDEX
    bpl CHECK_TRACKS_SECTOR             ; always
CHECK_TRACKS_TRY:
    dec COUNT
    beq CHECK_TRACKS_FAILED
    jsr READ_SECTOR
    bne CHECK_TRACKS_TRY
    lda #TRIES
    sta COUNT
    inc ORDER_INDEX
    bpl CHECK_TRACKS_SECTOR             ; always
CHECK_TRACKS_FAILED:
    lda #RESULT_FAILED
CHECK_TRACKS_RESULT:
    sta RESULT
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    rts
CHECK_TRACKS_NEXT_TRACK:
    dec TARGET_TRACK
    bpl CHECK_TRACKS_TRACK
    lda #RESULT_GOOD
    beq CHECK_TRACKS_RESULT             ; always

.if VERSION >= VERSION_K
;; Stops the motor for 35 seconds, between a burn-in's parts, and runs it again.
;; Uses: A, X, Y
COOL_DOWN:
    jsr MOTOR_OFF
    ldx #240                            ; 24 seconds
    jsr LONG_DELAY
    ldx #110                            ; 11 more
    jsr LONG_DELAY
    jsr KEEP_RUNNING
    rts
.endif

;; Diagnose ($23): runs the test the command's data frame names in its first byte (DIAGNOSE_WHICH), or, for 0, 1 and $82
;; to $FF, keeps it for the next Diagnose Result command to run.
;; See: <FINISH>, <BURN_IN>, <COMMAND_DIAGNOSE_RESULT>
COMMAND_DIAGNOSE:
    jsr KEEP_RUNNING
    lda DIAGNOSE_WHICH
    cmp #DIAGNOSE_IDS
    bne COMMAND_DIAGNOSE_OTHERS
    jsr FIND_TRACK0
    lda #$00
    sta TARGET_TRACK
    lda DIAGNOSE_VALUE
    sta TARGET_SECTOR
    jsr DIAGNOSE_NEXT_IDS
    bcs COMMAND_DIAGNOSE_FAILED
    bcc COMMAND_DIAGNOSE_GOOD
COMMAND_DIAGNOSE_OTHERS:
    bmi COMMAND_DIAGNOSE_KEEP
    cmp #DIAGNOSE_STEP
    bne COMMAND_DIAGNOSE_BURN_IN
    jsr DIAGNOSE_STEP_ONCE
    jmp COMMAND_DIAGNOSE_GOOD
COMMAND_DIAGNOSE_BURN_IN:
    cmp #DIAGNOSE_BURN_IN
    bne COMMAND_DIAGNOSE_SEEK
    jsr COMMAND_DIAGNOSE_GOOD
    jmp BURN_IN
COMMAND_DIAGNOSE_SEEK:
    cmp #DIAGNOSE_SEEK
    bne COMMAND_DIAGNOSE_FAILED
    jsr DIAGNOSE_SEEK_TRACK
    bcc COMMAND_DIAGNOSE_GOOD
COMMAND_DIAGNOSE_FAILED:
    lda RESULT
    ora #RESULT_FAILED
    bne COMMAND_DIAGNOSE_END            ; always
COMMAND_DIAGNOSE_KEEP:
    sta SPEED_TEST
COMMAND_DIAGNOSE_GOOD:
    lda RESULT
    and #<(~RESULT_FAILED)
COMMAND_DIAGNOSE_END:
    sta RESULT
    jmp FINISH                          ; returns from the command

;; Burn-in: formats the disk in enhanced density and then writes, reads and compares it with two patterns, over and
;; over, for the number of passes the data frame gives, keeping a count of each sector's errors on the disk itself
;; (LOG_ERROR). It has answered Complete already, and never talks to the computer again until it's done; then it goes
;; back to IDLE. If the disk can't be formatted, it goes to FAILED_BLINK.
;;
;; Each pass writes and reads the tracks from outside in and from inside out, then from both ends by turns in to the
;; middle: long seeks as well as short.
;; In: DIAGNOSE_VALUE = the passes, low byte first (256 too many run if that is 0), DIAGNOSE_HEADER = ten bytes to keep
;;   in the log
;; See: <START_LOG>, <WRITE_TRACK_TEST>, <READ_TRACK_TEST>
BURN_IN:
.if VERSION < VERSION_K
    bit FDC_STATUS
    bmi FAILED_BLINK                    ; no disk
    bvs FAILED_BLINK                    ; a protected one
.endif
    lda DIAGNOSE_VALUE
    sta PASSES
    lda DIAGNOSE_VALUE+1
    sta PASSES+1
    ldx #BURN_IN_HEADER_SIZE-1
BURN_IN_COPY:
    lda DIAGNOSE_HEADER,x
    sta BURN_IN_HEADER,x
    dex
    bpl BURN_IN_COPY
    jsr FORMAT_ENHANCED
    bmi FAILED_BLINK
    jsr CHECK_TRACKS
    bit RESULT
    bmi FAILED_BLINK
    jsr START_LOG
BURN_IN_PASS:
    jsr PATTERN1
    jsr WRITE_TRACKS_IN
    PAUSE
    jsr READ_TRACKS_OUT
    PAUSE
    jsr PATTERN2
    jsr WRITE_TRACKS_OUT
    PAUSE
    jsr READ_TRACKS_IN
    PAUSE
    jsr PATTERN1
    jsr WRITE_PAIRS_IN
    PAUSE
    jsr READ_PAIRS_FROM_0
    PAUSE
    jsr PATTERN2
    jsr WRITE_PAIRS_FROM_0
    PAUSE
    jsr READ_PAIRS_IN
    PAUSE
    lda #$00
    sta TARGET_TRACK
    jsr SEEK
    lda #LOG_LOW
    sta TARGET_SECTOR
    sta FDC_SECTOR
    jsr READ_LOG
    inc BUFFER+LOG_PASSES
    bne BURN_IN_LOG_PASS
    inc BUFFER+LOG_PASSES+1
BURN_IN_LOG_PASS:
    jsr WRITE_AND_CHECK
    dec PASSES
    bne BURN_IN_PASS
    lda PASSES+1
    beq BURN_IN_END
    dec PASSES+1
    jmp BURN_IN_PASS

;; Ends a burn-in: resets the stack, finds track 0 and goes back to IDLE.
BURN_IN_END:
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    ldx #$FF
    txs
    jsr FIND_TRACK0
    jmp IDLE

;; Turns the motor on and off every two seconds, for good: the light on the front follows it.
FAILED_BLINK:
    lda #PA_MOTOR_OFF
    eor RIOT_PORTA
    sta RIOT_PORTA
    ldx #20                             ; two seconds
    jsr LONG_DELAY
    jmp FAILED_BLINK

;; Reads the tracks in pairs from both ends, 39 and 0 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
READ_PAIRS_IN:
    lda #TRACKS-1
    sta FIRST_TRACK
    lda #$00
    sta SECOND_TRACK
    lda #TRACKS/2
    sta PAIRS_LEFT
READ_PAIRS_IN_LOOP:
    jsr READ_PAIR
    inc SECOND_TRACK
    dec FIRST_TRACK
    dec PAIRS_LEFT
    bne READ_PAIRS_IN_LOOP
    rts

;; Reads the tracks in pairs from both ends, 0 and 39 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
READ_PAIRS_FROM_0:
    lda #$00
    sta FIRST_TRACK
    lda #TRACKS-1
    sta SECOND_TRACK
    lda #TRACKS/2
    sta PAIRS_LEFT
READ_PAIRS_FROM_0_LOOP:
    jsr READ_PAIR
    inc FIRST_TRACK
    dec SECOND_TRACK
    dec PAIRS_LEFT
    bne READ_PAIRS_FROM_0_LOOP
    rts

;; Writes the tracks in pairs from both ends, 39 and 0 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
WRITE_PAIRS_IN:
    lda #TRACKS-1
    sta FIRST_TRACK
    lda #$00
    sta SECOND_TRACK
    lda #TRACKS/2
    sta PAIRS_LEFT
WRITE_PAIRS_IN_LOOP:
    jsr WRITE_PAIR
    inc SECOND_TRACK
    dec FIRST_TRACK
    dec PAIRS_LEFT
    bne WRITE_PAIRS_IN_LOOP
    rts

;; Writes the tracks in pairs from both ends, 0 and 39 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
WRITE_PAIRS_FROM_0:
    lda #$00
    sta FIRST_TRACK
    lda #TRACKS-1
    sta SECOND_TRACK
    lda #TRACKS/2
    sta PAIRS_LEFT
WRITE_PAIRS_FROM_0_LOOP:
    jsr WRITE_PAIR
    inc FIRST_TRACK
    dec SECOND_TRACK
    dec PAIRS_LEFT
    bne WRITE_PAIRS_FROM_0_LOOP
    rts

;; Diagnose's seek: moves the head to the track the data frame gives.
;; Out: carry = set for a track from 40 to 167, clear for the others: 168 to 255 are less than 40 as signed bytes
;; Uses: A, X, Y
DIAGNOSE_SEEK_TRACK:
    lda DIAGNOSE_VALUE
    cmp #TRACKS
    bpl DIAGNOSE_SEEK_TRACK_BAD
    sta TARGET_TRACK
    jsr SEEK
    clc
    rts
DIAGNOSE_SEEK_TRACK_BAD:
    sec
    rts

;; Reads FIRST_TRACK and then SECOND_TRACK.
;; Uses: A, X, Y
;; See: <READ_TRACK_TEST>
READ_PAIR:
    lda FIRST_TRACK
    sta TARGET_TRACK
    jsr READ_TRACK_TEST
    lda SECOND_TRACK
    sta TARGET_TRACK
    jsr READ_TRACK_TEST
    rts

;; Writes FIRST_TRACK and then SECOND_TRACK.
;; Uses: A, X, Y
;; See: <WRITE_TRACK_TEST>
WRITE_PAIR:
    lda FIRST_TRACK
    sta TARGET_TRACK
    jsr WRITE_TRACK_TEST
    lda SECOND_TRACK
    sta TARGET_TRACK
    jsr WRITE_TRACK_TEST
    rts

;; Diagnose's step: steps the head half a track in the direction the data frame gives, IN or OUT.
;; Uses: A, X, Y
DIAGNOSE_STEP_ONCE:
    lda DIAGNOSE_VALUE
    sta STEP_DIRECTION
    jsr STEP_PHASES_NEXT
    rts

;; Clears the burn-in's log, sectors 1 and 3 of every track, and writes its header in sector 1 of track 0: the ten bytes
;; the data frame gave, the passes done, and the passes wanted.
;; See: <LOG_ERROR>
START_LOG:
    lda #$00
    sta TARGET_TRACK
    lda #$00
    tay
    jsr FILL_BUFFER
START_LOG_TRACK:
    lda #LOG_LOW
    sta TARGET_SECTOR
    jsr WRITE_AND_CHECK
    bmi READ_LOG_GIVE_UP
    lda #LOG_HIGH
    sta TARGET_SECTOR
    jsr WRITE_AND_CHECK
    bmi READ_LOG_GIVE_UP
    inc TARGET_TRACK
    lda TARGET_TRACK
    cmp #TRACKS
    bne START_LOG_TRACK
    lda #$00
    sta TARGET_TRACK
    ldx #BURN_IN_HEADER_SIZE-1
START_LOG_HEADER:
    lda BURN_IN_HEADER,x
    sta BUFFER,x
    dex
    bpl START_LOG_HEADER
    lda PASSES
    sta BUFFER+LOG_PASSES_WANTED
    lda PASSES+1
    sta BUFFER+LOG_PASSES_WANTED+1
    lda #LOG_LOW
    sta TARGET_SECTOR
    jsr WRITE_AND_CHECK
    bmi READ_LOG_GIVE_UP
    rts

;; Fills BUFFER with the pattern in use, after the log used it.
;; Uses: A, X, Y
FILL_PATTERN:
    lda BURN_IN_PATTERN
    bne FILL_PATTERN_SECOND
    jmp PATTERN1
FILL_PATTERN_SECOND:
    jmp PATTERN2

;; Reads the log sector that has the current sector's record into BUFFER: sector 1 for sectors 1 to 15, sector 3 for 16
;; to 26, each with 8 bytes a sector. If it doesn't read, tries once more; if it isn't found while a sector that wasn't
;; found is being logged, finds track 0 first, and the error becomes ERROR_LOG_LOST. If it still doesn't read, the
;; burn-in ends.
;; In: FDC_SECTOR = the sector
;; Out: LOG_POINTER = the record in BUFFER, TARGET_SECTOR = the log's sector
;; Uses: A, X, Y, COUNT
READ_LOG:
    lda FDC_SECTOR
    cmp #LOG_HIGH_FROM
    bpl READ_LOG_HIGH                   ; sector 16 or later
    ldy #LOG_LOW
    jmp READ_LOG_SECTOR
READ_LOG_HIGH:
    sec
    sbc #LOG_HIGH_FROM
    ldy #LOG_HIGH
READ_LOG_SECTOR:
    sty FDC_SECTOR
    sty TARGET_SECTOR
    asl a                               ; 8 bytes for each sector
    asl a
    asl a
    adc #$00
    sta LOG_POINTER
    lda #$00
    sta LOG_POINTER+1
    lda #TRIES
    sta COUNT
READ_LOG_READ:
    jsr READ_SECTOR
    beq READ_LOG_END
    dec COUNT
    beq READ_LOG_GIVE_UP
    lda FDC_STATUS
    and #FDC_LOST_DATA|FDC_CRC_ERROR
    beq READ_LOG_FIND
    jmp READ_LOG_READ
READ_LOG_GIVE_UP:
    jmp BURN_IN_END
READ_LOG_FIND:
    lda CONTROLLER_STATUS
    and #FDC_NOT_FOUND
    beq READ_LOG_READ
    jsr FIND_TRACK0
    jsr SEEK
    jsr READ_SECTOR
    bne READ_LOG_GIVE_UP
    lda #ERROR_LOG_LOST
    sta ERROR_FLAG
    lda #$FF
    sta TRY_AGAIN
READ_LOG_END:
    rts

;; Fills BUFFER with the first pattern, $6D and $B6 by turns, which reads $6DB6... : single gaps between ones, and
;; double.
;; Uses: A, X, Y, BURN_IN_PATTERN
PATTERN1:
    lda #$00
    sta BURN_IN_PATTERN
    lda #PATTERN1_EVEN
    ldy #PATTERN1_ODD
    jmp FILL_BUFFER

;; Fills BUFFER with the second pattern, $DB and $66 by turns.
;; Uses: A, X, Y, BURN_IN_PATTERN
PATTERN2:
    lda #$FF
    sta BURN_IN_PATTERN
    lda #PATTERN2_EVEN
    ldy #PATTERN2_ODD

;; Fills BUFFER with two bytes by turns.
;; In: A = the first, Y = the second
;; Out: X = 128
;; Keeps: A, Y
FILL_BUFFER:
    ldx #$00
FILL_BUFFER_LOOP:
    sta BUFFER,x
    inx
    sty BUFFER,x
    inx
    bpl FILL_BUFFER_LOOP
    rts

;; Counts an error of a burn-in in the current sector's record: its kind's bit in the record's first byte (ERROR_...),
;; and one more in that kind's count, for all but lost data. A count that passes 127 goes to FAILED.
;;
;; A sector that isn't found is written again, if it was being read, and tried once more before it counts; when that
;; write fails, it counts at once, though before revision K the sector is tried again all the same.
;; In: WRITING = $FF for a write, 0 for a read, Y = the caller's place in FORMAT_ORDER, NOT_FOUND_ONCE = 0 for the
;;   sector's first error
;; Out: TRY_AGAIN = $FF for the caller to try the sector again, or 0
;; Uses: A, X
;; Keeps: Y
;; See: <READ_LOG>
LOG_ERROR:
    lda FDC_STATUS
    sta CONTROLLER_STATUS
    sty SAVED_ORDER
    lda CONTROLLER_STATUS
    and #FDC_NOT_FOUND
    beq LOG_ERROR_FOUND
    lda NOT_FOUND_ONCE
    beq LOG_ERROR_FIRST
    lda WRITING
    beq LOG_ERROR_NOT_FOUND_READ
    lda #ERROR_WRITE_NOT_FOUND
    bne LOG_ERROR_NOT_FOUND             ; always
LOG_ERROR_NOT_FOUND_READ:
    lda #ERROR_READ_NOT_FOUND
LOG_ERROR_NOT_FOUND:
.if VERSION >= VERSION_K
    jmp LOG_ERROR_RECORD
.else
    jmp LOG_ERROR_FLAG                  ; TRY_AGAIN stays as the first error set it
.endif
LOG_ERROR_FIRST:
    lda #$FF
    sta NOT_FOUND_ONCE
    sta TRY_AGAIN
    lda WRITING
    bne LOG_ERROR_AGAIN
    jsr WRITE_SECTOR
    bne LOG_ERROR_NOT_FOUND_READ
LOG_ERROR_AGAIN:
    jmp LOG_ERROR_END
LOG_ERROR_FOUND:
    lda CONTROLLER_STATUS
    and #FDC_CRC_ERROR
    beq LOG_ERROR_NOT_CRC
    lda #ERROR_CRC
    bne LOG_ERROR_RECORD                ; always
LOG_ERROR_NOT_CRC:
    lda CONTROLLER_STATUS
    and #FDC_LOST_DATA
    beq LOG_ERROR_MISMATCH
    lda #ERROR_LOST_DATA
    bne LOG_ERROR_RECORD                ; always
LOG_ERROR_MISMATCH:
    lda MISMATCH_REPEATS
    beq LOG_ERROR_MISMATCH_ONCE
    lda #ERROR_MISMATCH_REPEATS
    bne LOG_ERROR_RECORD                ; always
LOG_ERROR_MISMATCH_ONCE:
    lda #ERROR_MISMATCH
LOG_ERROR_RECORD:
    ldy #$00
    sty TRY_AGAIN
.if VERSION < VERSION_K
LOG_ERROR_FLAG:
.endif
    sta ERROR_FLAG
    jsr READ_LOG
    lda ERROR_FLAG
    ldy #0
    ora (LOG_POINTER),y
    sta (LOG_POINTER),y
    lda ERROR_FLAG
    cmp #ERROR_LOST_DATA
    beq LOG_ERROR_WRITE
    ldy #LOG_COUNTS_END
    cmp #ERROR_MISMATCH_REPEATS
    beq LOG_ERROR_INDEX
    dey
    cmp #ERROR_WRITE_NOT_FOUND
    beq LOG_ERROR_COUNT
    dey
    cmp #ERROR_LOG_LOST
    beq LOG_ERROR_COUNT
    dey
    cmp #ERROR_READ_NOT_FOUND
    beq LOG_ERROR_COUNT
    dey
    cmp #ERROR_CRC
    beq LOG_ERROR_COUNT
    dey
LOG_ERROR_INDEX:
    sty ERROR_COUNTER
    ldy #LOG_MISMATCH_INDEX
    lda MISMATCH_INDEX
    sta (LOG_POINTER),y
    ldy ERROR_COUNTER
LOG_ERROR_COUNT:
    lda (LOG_POINTER),y
    clc
    adc #1
    sta (LOG_POINTER),y
    bpl LOG_ERROR_WRITE
    brk                                 ; to FAILED
LOG_ERROR_WRITE:
    jsr WRITE_AND_CHECK
    bpl LOG_ERROR_END
    jmp BURN_IN_END
LOG_ERROR_END:
    jsr FILL_PATTERN
    ldy SAVED_ORDER
    rts

;; Writes BUFFER to TARGET_SECTOR on TARGET_TRACK and checks it, two tries for each.
;; Out: RESULT = 0 or RESULT_FAILED, negative = set if it failed
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRIES>, <CHECK_SECTOR>
WRITE_AND_CHECK:
    lda #RESULT_FAILED
    sta RESULT
    lda #TRIES
    sta COUNT
    jsr WRITE_TRIES
    bit RESULT
    bmi WRITE_AND_CHECK_END
    lda #RESULT_FAILED
    sta RESULT
    lda #TRIES
    sta COUNT
    jsr CHECK_SECTOR
    bit RESULT
WRITE_AND_CHECK_END:
    rts

;; Waits for sector 1 to pass, steps in to the next track and reads the first ID field that comes, which should be of a
;; sector numbered no higher than TARGET_SECTOR: how long a seek of one track takes.
;; Out: carry = set if the ID field didn't read, or came too late
;; Uses: A, X, Y
CHECK_NEXT_ID:
    jsr WAIT_FOR_SECTOR1
    bcs CHECK_NEXT_ID_BAD
    inc TARGET_TRACK
    jsr SEEK
    lda #FDC_READ_ADDRESS
    sta FDC_COMMAND
    lda #FORMAT_TIME
    jsr START_TIMER
    ldx #<ID_FIELD
CHECK_NEXT_ID_BYTE:
    bit RIOT_PORTA
    bvc CHECK_NEXT_ID_BAD
    bpl CHECK_NEXT_ID_BYTE
    lda FDC_DATA
    sta BUFFER,x
    inx
    bpl CHECK_NEXT_ID_BYTE
    lda RIOT_TIMER_IRQ_OFF
    lda #FDC_BUSY
CHECK_NEXT_ID_END:
    bit FDC_STATUS
    bne CHECK_NEXT_ID_END
    lda FDC_STATUS
    bne CHECK_NEXT_ID_BAD
    lda ID_FIELD+2
    cmp TARGET_SECTOR
    beq CHECK_NEXT_ID_GOOD
    bmi CHECK_NEXT_ID_GOOD
CHECK_NEXT_ID_BAD:
    sec
    rts
CHECK_NEXT_ID_GOOD:
    clc
    rts

;; Diagnose's seek time test: CHECK_NEXT_ID on every track from track 0 in.
;; In: TARGET_SECTOR = the highest number of a sector that may come first
;; Out: carry = set if a track failed
;; Uses: A, X, Y
DIAGNOSE_NEXT_IDS:
    jsr CHECK_NEXT_ID
    bcs DIAGNOSE_NEXT_IDS_END
    lda TARGET_TRACK
    cmp #TRACKS-1
    bne DIAGNOSE_NEXT_IDS
    clc
DIAGNOSE_NEXT_IDS_END:
    rts

;; Reads every track from track 0 in.
;; Uses: A, X, Y, TRACKS_LEFT
;; See: <READ_TRACK_TEST>
READ_TRACKS_IN:
    lda #$00
    sta TARGET_TRACK
    lda #TRACKS
    sta TRACKS_LEFT
READ_TRACKS_IN_LOOP:
    jsr READ_TRACK_TEST
    inc TARGET_TRACK
    dec TRACKS_LEFT
    bne READ_TRACKS_IN_LOOP
    rts

;; Reads every track from track 39 out.
;; Uses: A, X, Y
;; See: <READ_TRACK_TEST>
READ_TRACKS_OUT:
    lda #TRACKS-1
    sta TARGET_TRACK
READ_TRACKS_OUT_LOOP:
    jsr READ_TRACK_TEST
    dec TARGET_TRACK
    bpl READ_TRACKS_OUT_LOOP
    rts

;; Writes every track from track 0 in.
;; Uses: A, X, Y, TRACKS_LEFT
;; See: <WRITE_TRACK_TEST>
WRITE_TRACKS_IN:
    lda #$00
    sta TARGET_TRACK
    lda #TRACKS
    sta TRACKS_LEFT
WRITE_TRACKS_IN_LOOP:
    jsr WRITE_TRACK_TEST
    inc TARGET_TRACK
    dec TRACKS_LEFT
    bne WRITE_TRACKS_IN_LOOP
    rts

;; Writes every track from track 39 out.
;; Uses: A, X, Y
;; See: <WRITE_TRACK_TEST>
WRITE_TRACKS_OUT:
    lda #TRACKS-1
    sta TARGET_TRACK
WRITE_TRACKS_OUT_LOOP:
    jsr WRITE_TRACK_TEST
    dec TARGET_TRACK
    bpl WRITE_TRACKS_OUT_LOOP
    rts

;; Reads TARGET_TRACK's sectors, but for the log's two, and compares them with BUFFER, logging the errors. A sector that
;; differs with no error the controller saw is read up to five times more, to tell an error of the read from one on the
;; disk.
;; Uses: A, X, Y, COUNT
;; See: <COMPARE_SECTOR>, <LOG_ERROR>
READ_TRACK_TEST:
    jsr SEEK
    lda #0
    sta WRITING
    ldy #FIRST_TESTED                   ; after sectors 1 and 3, the log's
READ_TRACK_TEST_NEXT:
    lda #$00
    sta NOT_FOUND_ONCE
READ_TRACK_TEST_SECTOR:
    lda FORMAT_ORDER,y
    bmi READ_TRACK_TEST_END
    iny
    sta FDC_SECTOR
    jsr COMPARE_SECTOR
    beq READ_TRACK_TEST_NEXT
    lda FDC_STATUS
    and #FDC_LOST_DATA|FDC_CRC_ERROR|FDC_NOT_FOUND
    bne READ_TRACK_TEST_LOG
    lda #6
    sta COUNT
READ_TRACK_TEST_AGAIN:
    dec COUNT
    beq READ_TRACK_TEST_ONCE
    jsr COMPARE_SECTOR
    beq READ_TRACK_TEST_AGAIN
    lda FDC_STATUS
    and #FDC_LOST_DATA|FDC_CRC_ERROR|FDC_NOT_FOUND
    bne READ_TRACK_TEST_AGAIN
    lda #$FF
    sta MISMATCH_REPEATS
    jmp READ_TRACK_TEST_LOG
READ_TRACK_TEST_ONCE:
    lda #$00
    sta MISMATCH_REPEATS
READ_TRACK_TEST_LOG:
    jsr LOG_ERROR
    lda TRY_AGAIN
    beq READ_TRACK_TEST_NEXT
    dey
    jmp READ_TRACK_TEST_SECTOR
READ_TRACK_TEST_END:
    rts

;; Writes BUFFER to TARGET_TRACK's sectors, but for the log's two, logging the errors, then reads them
;; (READ_TRACK_TEST).
;; Uses: A, X, Y, COUNT
;; See: <WRITE_SECTOR>, <LOG_ERROR>
WRITE_TRACK_TEST:
    jsr SEEK
    lda #$FF
    sta WRITING
    ldy #FIRST_TESTED
WRITE_TRACK_TEST_NEXT:
    lda #$00
    sta NOT_FOUND_ONCE
WRITE_TRACK_TEST_SECTOR:
    lda FORMAT_ORDER,y
    bmi READ_TRACK_TEST
    iny
    sta FDC_SECTOR
    jsr WRITE_SECTOR
    beq WRITE_TRACK_TEST_NEXT
    jsr LOG_ERROR
    lda TRY_AGAIN
    beq WRITE_TRACK_TEST_NEXT
    dey
    jmp WRITE_TRACK_TEST_SECTOR

;; Diagnose Result ($24): runs the speed test the last Diagnose command named, and sends BUFFER, with the test's count
;; in its first two bytes and, after DISK_SPEED, the firmware's revision in its last three. SPIN_UP_TIME reads an ID
;; field over those.
;; See: <DISK_SPEED>, <SPIN_UP_TIME>
COMMAND_DIAGNOSE_RESULT:
    jsr KEEP_RUNNING
    lda #0
    sta SPEED_COUNT
    sta SPEED_COUNT+1
    lda REVISION
    sta SPEED_REVISION
    lda REVISION+1
    sta SPEED_REVISION+1
    lda REVISION+2
    sta SPEED_REVISION+2
    lda SPEED_TEST
    beq DISK_SPEED
    cmp #SPEED_TEST_SPIN_UP
    bne DIAGNOSE_FAILED
    jmp SPIN_UP_TIME

;; Ends Diagnose Result with Error.
;; See: <DIAGNOSE_ANSWER>
DIAGNOSE_FAILED:
    lda RESULT
    ora #RESULT_FAILED
    sta RESULT
    bne DIAGNOSE_ANSWER

;; Ends Diagnose Result with Complete.
;; See: <DIAGNOSE_ANSWER>
DIAGNOSE_GOOD:
    lda RESULT
    and #<(~RESULT_FAILED)
    sta RESULT

;; Stops the controller and sends Complete or Error, and BUFFER.
;; In: RESULT = the test's result
DIAGNOSE_ANSWER:
    lda #FDC_FORCE_INTERRUPT
    sta FDC_COMMAND
    jsr FINISH
    jmp SEND_BUFFER

;; Times a turn of the disk, from one passing of sector 1 to the next, in units of 100 us: about 2,083 at 288 rpm.
;; Out: SPEED_COUNT = the count
;; See: <WAIT_FOR_SECTOR1>, <TIME_SECTOR1>
DISK_SPEED:
    jsr WAIT_FOR_SECTOR1
    bcs DIAGNOSE_FAILED
    jsr TIME_SECTOR1
    bcs DIAGNOSE_FAILED
    jmp DIAGNOSE_GOOD

;; Times the motor's start: stops it for five seconds, starts it, and counts periods of a little over 1,024 us until
;; an ID field of track 20, where it moved the head, reads well. After 65,536 the test fails.
;; Out: SPEED_COUNT = the count
;; See: <DIAGNOSE_ANSWER>
SPIN_UP_TIME:
    lda #SPIN_UP_TRACK
    sta TARGET_TRACK
    jsr SEEK
    jsr MOTOR_OFF
    ldx #50                             ; five seconds
    jsr LONG_DELAY
    lda RIOT_PORTA
    and #<(~PA_MOTOR_OFF)
    sta RIOT_PORTA
    lda #FDC_READ_ADDRESS
    sta FDC_COMMAND
    ldx #<ID_FIELD
SPIN_UP_TIME_TICK:
    lda #1
    sta RIOT_TIMER_1024
SPIN_UP_TIME_WAIT:
    bit RIOT_PORTA
    bmi SPIN_UP_TIME_TAKE
    bit RIOT_FLAGS
    bpl SPIN_UP_TIME_WAIT
    inc SPEED_COUNT
    bne SPIN_UP_TIME_TICK
    inc SPEED_COUNT+1
    bne SPIN_UP_TIME_TICK
    lda RIOT_TIMER_IRQ_OFF
    jmp DIAGNOSE_FAILED
SPIN_UP_TIME_BYTE:
    bit RIOT_PORTA
    bpl SPIN_UP_TIME_BYTE
SPIN_UP_TIME_TAKE:
    lda FDC_DATA
    sta BUFFER,x
    inx
    bpl SPIN_UP_TIME_BYTE
    lda #FDC_BUSY
SPIN_UP_TIME_END:
    bit FDC_STATUS
    bne SPIN_UP_TIME_END
    lda ID_FIELD
    cmp #SPIN_UP_TRACK
    beq SPIN_UP_TIME_ID
SPIN_UP_TIME_AGAIN:
    lda #FDC_READ_ADDRESS
    sta FDC_COMMAND
    ldx #<ID_FIELD
    bne SPIN_UP_TIME_WAIT
SPIN_UP_TIME_ID:
    lda FDC_STATUS
    bne SPIN_UP_TIME_AGAIN
SPIN_UP_TIME_LAST_TICK:
    bit RIOT_FLAGS
    bpl SPIN_UP_TIME_LAST_TICK
    lda RIOT_TIMER_IRQ_OFF
    jmp DIAGNOSE_GOOD

;; Waits for sector 1's data to come round.
;; Out: carry = set if it didn't in 236 ms
;; Uses: A, X
WAIT_FOR_SECTOR1:
    lda #1
    sta FDC_SECTOR
    lda FDC_DATA
    lda #FDC_READ_SECTOR
    sta FDC_COMMAND
    lda #SEARCH_TIME
    jsr START_TIMER
WAIT_FOR_SECTOR1_WAIT:
    bit RIOT_PORTA
    bvc WAIT_FOR_SECTOR1_NONE
    bpl WAIT_FOR_SECTOR1_WAIT
    lda RIOT_TIMER_IRQ_OFF
    lda FDC_DATA
    jsr FDC_STOP
    lda FDC_DATA
    clc
    rts
WAIT_FOR_SECTOR1_NONE:
    sec
    rts

;; Counts units of 100 us until sector 1's data comes round.
;; Out: SPEED_COUNT = the count, carry = set if 65,536 passed
;; Uses: A, Y
TIME_SECTOR1:
    lda #1
    sta FDC_SECTOR
    lda #FDC_READ_SECTOR
    sta FDC_COMMAND
    ldy #1
    jsr SHORT_DELAY
TIME_SECTOR1_LOOP:
    bit RIOT_PORTA
    bmi TIME_SECTOR1_FOUND
    ldy #13
    jsr SHORT_DELAY
    nop
    nop
    nop
    nop
    inc SPEED_COUNT
    bne TIME_SECTOR1_LOOP
    inc SPEED_COUNT+1
    bne TIME_SECTOR1_LOOP
    sec
    rts
TIME_SECTOR1_FOUND:
    clc
    rts

;; Stops the controller and turns the stepper's phases off, then blinks the motor (FAILED_BLINK) until the drive is
;; switched off: where BRK goes, from a test at reset that fails, a head that doesn't find track 0 and an error count
;; that's full.
FAILED:
    jsr FDC_STOP
    lda #PB_PHASES
    ora RIOT_PORTB
    sta RIOT_PORTB
    jmp FAILED_BLINK

    .res $FFE0-*, $AA

;; The commands' routines, low bytes, in the order of COMMANDS.
COMMAND_LOW:
    .byte <COMMAND_READ_SECTOR, <COMMAND_PUT_SECTOR, <COMMAND_WRITE_SECTOR, <COMMAND_SEND_STATUS
    .byte <COMMAND_FORMAT_SINGLE, <COMMAND_FORMAT_ENHANCED, <COMMAND_DIAGNOSE, <COMMAND_DIAGNOSE_RESULT

;; The commands' routines, high bytes, in the order of COMMANDS.
COMMAND_HIGH:
    .byte >COMMAND_READ_SECTOR, >COMMAND_PUT_SECTOR, >COMMAND_WRITE_SECTOR, >COMMAND_SEND_STATUS
    .byte >COMMAND_FORMAT_SINGLE, >COMMAND_FORMAT_ENHANCED, >COMMAND_DIAGNOSE, >COMMAND_DIAGNOSE_RESULT

.if VERSION >= VERSION_K
    .res $FFF9-*, $AA
.else
    .res $FFF8-*, $AA
.endif

;; The firmware's revision, as Diagnose Result sends it after DISK_SPEED, three bytes: its letter and the NMI vector's
;; two, which the 6507 doesn't have. Revisions H and J start a byte early, at a byte of the filling.
REVISION:
.if VERSION < VERSION_K
    .byte $AA
.endif
.if VERSION = VERSION_L
    .byte 'L'
.elseif VERSION = VERSION_K
    .byte 'K'
.elseif VERSION = VERSION_J
    .byte 'J'
.else
    .byte 'H'
.endif
    .byte $04, $1A

; The 6507's vectors. It has no interrupts, so only a BRK takes the last.

    .word RESET                         ; reset
    .word FAILED                        ; IRQ and BRK
