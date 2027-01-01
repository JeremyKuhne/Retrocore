; rom: $0000-$07FF sha256=6f211d269f490c50dedf0733b8531c272af10e3f6d88a0f7d0ea6cc8924293a8
; data: $01B7-$07FF
;; The names of the TRS-80 Model II's boot ROM, version 1, $0000-$07FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Power-up and reset: maps video RAM in.
RESET = $00

;; Fills the screen with inverse spaces, which shows white once the display starts.
TEST_SCREEN = $08

;; Writes the 6845's registers from CRTC_TABLE, R15 first.
SET_CRTC = $15

SET_CRTC_1 = $1B

;; Checks that the ROM's bytes before CHECKSUM_BYTE add up to its complement.
CHECKSUM = $25

CHECKSUM_1 = $2C

;; Passes $AA through the registers and checks that it comes out unchanged.
TEST_CPU = $3E

;; Checks that each byte of RAM from TEST_RAM_START up holds its complement, leaving it as it was.
TEST_RAM = $57

TEST_RAM_1 = $5A

;; Waits a while for the drives, reading and dropping any keys.
SETTLE = $69

SETTLE_1 = $6B

SETTLE_2 = $73

;; Boots from floppy drive 0: asks for a disk until the drive is ready, clears the screen and restores the drive
;; to track 0. A failure there is error DC, D0 when the drive is not ready, or SC on a CRC error.
FLOPPY_BOOT = $7C

FLOPPY_BOOT_1 = $8C

FLOPPY_BOOT_3 = $A9

;; Load the error's two letters and show it.
ERROR_DC = $C7

ERROR_MF = $CC

ERROR_D0 = $D1

ERROR_TK = $D6

ERROR_SC = $DB

ERROR_LD = $E0

;; Shows BOOT ERROR and the error's letters. ESC runs what loaded; otherwise the drive is restored and deselected
;; and the Z80 halts.
;; In:    HL = the letters
SHOW_ERROR = $E3

SHOW_ERROR_1 = $0107

;; Names a failed read: TK when the sector was not found, SC on a CRC error, else LD (lost data).
;; In:    A = the controller's status
LOAD_ERROR = $011E

;; Reads track 0's sectors to BOOT_LOAD, each up to TRIES times.
LOAD_TRACK = $0128

LOAD_TRACK_1 = $0134

LOAD_TRACK_2 = $0148

LOAD_TRACK_3 = $0152

LOAD_TRACK_4 = $0157

LOAD_TRACK_5 = $0165

;; Checks for BOOT and DIAG in the loaded track, then calls the disk's diagnostics and runs its boot code. A disk
;; without them is error RS.
CHECK_SIGNATURES = $016C

;; Waits about 5 loops, or BC loops from DELAY.
;; Out:   BC = 0
SHORT_DELAY = $0188

DELAY = $018B

;; Stops any floppy disk controller command and clears its data and status.
;; Out:   A = the status
;; Keeps: BC
RESET_FDC = $0191

;; Compares B bytes at DE and HL. In version 1, a difference is error RS.
;; Out:   zero = set when they match
COMPARE = $01A8

ERROR_RS = $01B1

BOOT_ERROR_TEXT = $01B7

;; The errors' letters.
CODE_DC = $01C2

CODE_TK = $01C4

CODE_D0 = $01C6

CODE_SC = $01C8

CODE_LD = $01CA

CODE_Z8 = $01CC

CODE_MF = $01CE

CODE_CK = $01D0

CODE_RS = $01D2

INSERT_TEXT = $01D4

DIAG_TEXT = $01E6

;; The 6845's registers R0-R15: 80 of 99 characters a line, 24 of 26 rows of 10 lines, and the cursor at $03E9.
CRTC_TABLE = $01EA

CHECKSUM_BYTE = $01FF

BOOT_LOAD = $0E00

BOOT_SIGNATURE = $1000

TEST_RAM_START = $1000

BOOT_ENTRY = $1004

DIAG_SIGNATURE = $1400

DIAG_ENTRY = $1404

BOOT_STACK = $2000

INITIAL_STACK = $2800

TEST_RAM_END = $8000

VIDEO = $F800

MESSAGE_SCREEN = $FB8E

