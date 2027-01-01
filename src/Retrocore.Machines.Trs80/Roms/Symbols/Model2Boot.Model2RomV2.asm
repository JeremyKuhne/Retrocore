; rom: $0000-$07FF sha256=3fbfcc68e8de9cf9e84663a33661fae9969190c139b954548256a5c01a9662fb
; data: $02B9-$07FF
;; The names of the TRS-80 Model II's boot ROM, version 2, $0000-$07FF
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

;; Checks that the ROM's bytes add up to zero.
CHECKSUM = $25

CHECKSUM_1 = $2C

;; Passes $AA through the registers and checks that it comes out unchanged.
TEST_CPU = $39

;; Checks that each byte of RAM from TEST_RAM_START up holds its complement, leaving it as it was.
TEST_RAM = $5B

TEST_RAM_1 = $63

;; Waits a while for the drives, reading and dropping any keys.
SETTLE = $71

SETTLE_1 = $73

SETTLE_2 = $7B

;; Boots from the hard disk, when there is one, waiting for it to be ready. ESC or BREAK boots from the floppy.
HARD_DISK_BOOT = $84

HARD_DISK_BOOT_1 = $98

;; Restores drive 0, from cylinder 5 in version 3. A failure is error H0.
HARD_DISK_RESTORE = $AC

;; Reads the hard disk's sectors from sector 1 into RAM from $0000 up, until one starts with END_BOOT_TEXT, and
;; jumps to that one.
HARD_DISK_LOAD = $B9

HARD_DISK_LOAD_1 = $BF

HARD_DISK_LOAD_2 = $CC

HARD_DISK_LOAD_3 = $DE

;; The hard disk was not ready: error HT.
HARD_DISK_TIMEOUT = $0100

;; Names a hard disk error by the first bit set in the WD1010's error register: HC bit 6 (a CRC error), HI bit 5,
;; HN bit 4 (the sector not found), HA bit 2 (an aborted command), H0 bit 1 (track 0 not found), HM bit 0 (no
;; data mark), and HD otherwise.
;; In:    A = the error register
HARD_DISK_ERROR = $0104

HARD_DISK_ERROR_1 = $011E

;; Shows the hard disk error H and E, and waits for ESC or BREAK to boot from the floppy.
SHOW_HARD_DISK_ERROR = $012A

SHOW_HARD_DISK_ERROR_1 = $0140

;; Boots from floppy drive 0: asks for a disk until the drive is ready, clears the screen and restores the drive
;; to track 0. A failure there is error DC, D0 when the drive is not ready, or SC on a CRC error.
FLOPPY_BOOT = $0145

FLOPPY_BOOT_1 = $015A

FLOPPY_BOOT_3 = $0177

;; Reads track 0's sectors to BOOT_LOAD, each up to TRIES times.
LOAD_TRACK = $018F

LOAD_TRACK_1 = $019B

LOAD_TRACK_2 = $01AF

LOAD_TRACK_3 = $01B9

LOAD_TRACK_4 = $01BD

LOAD_TRACK_5 = $01D3

;; Checks for BOOT and DIAG in the loaded track, then calls the disk's diagnostics and runs its boot code. A disk
;; without them is error RS.
CHECK_SIGNATURES = $01DA

;; The errors, each with its two letters in D and E. Floppy disk errors restore and deselect the drive first.
ERROR_DC = $01FA

ERROR_D0 = $01FF

ERROR_SC = $0204

ERROR_CK = $0209

ERROR_Z8 = $020E

ERROR_MF = $0213

ERROR_TK = $0218

ERROR_LD = $021D

ERROR_RS = $0222

;; Restores the floppy drive (before version 5) and deselects it.
FLOPPY_ERROR = $0225

;; Shows BOOT ERROR and the error's letters, and halts. It means to run what loaded on ESC or BREAK, but compares
;; the keyboard's status rather than the key, so never does.
;; In:    D, E = the letters
SHOW_ERROR = $0239

STOP = $025D

;; Waits about 5 loops, or BC loops from DELAY.
;; Out:   BC = 0
SHORT_DELAY = $025F

DELAY = $0262

;; Stops any floppy disk controller command and clears its data and status.
;; Out:   A = the status
;; Keeps: BC
RESET_FDC = $0268

;; Compares B bytes at DE and HL. In version 1, a difference is error RS.
;; Out:   zero = set when they match
COMPARE = $027F

;; Reads a key, if one is ready.
;; Out:   zero = set when it is ESC or BREAK
CHECK_BREAK = $0287

;; Waits for the hard disk controller to finish a command.
;; Out:   zero = set when it succeeded, else A = the error register, or the status with bit 3 set when it timed
;;        out
;; Keeps: BC
HARD_DISK_WAIT = $0296

HARD_DISK_WAIT_1 = $029A

HARD_DISK_WAIT_2 = $02A4

HARD_DISK_WAIT_3 = $02B2

;; The sector that ends a hard disk's boot code starts with this.
END_BOOT_TEXT = $02B9

BOOT_ERROR_TEXT = $02C7

INSERT_TEXT = $02D3

DIAG_TEXT = $02E4

;; The 6845's registers R0-R15: 80 of 99 characters a line, 24 of 26 rows of 10 lines, and the cursor at $03E9.
CRTC_TABLE = $02E8

ROM_END = $02FF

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

