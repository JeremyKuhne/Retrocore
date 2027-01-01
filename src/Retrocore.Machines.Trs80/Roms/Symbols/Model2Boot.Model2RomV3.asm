; rom: $0000-$07FF sha256=95e326c1ddb703177b1cff3dde696b800cd14a01f1027505de60e1a2cff0fe71
; rom: $0000-$07FF sha256=2d0ca46374211c25751ff57bf01fcaaacb7044982b1e50e075bd60d4a6159b8e
; data: $02D3-$07FF
;; The names of the TRS-80 Model II's boot ROM, version 3, $0000-$07FF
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
HARD_DISK_LOAD = $C7

HARD_DISK_LOAD_1 = $CD

HARD_DISK_LOAD_2 = $DA

;; The hard disk was not ready: error HT.
HARD_DISK_TIMEOUT = $010D

;; Names a hard disk error by the first bit set in the WD1010's error register: HC bit 6 (a CRC error), HI bit 5,
;; HN bit 4 (the sector not found), HA bit 2 (an aborted command), H0 bit 1 (track 0 not found), HM bit 0 (no
;; data mark), and HD otherwise.
;; In:    A = the error register
HARD_DISK_ERROR = $0111

HARD_DISK_ERROR_1 = $012B

;; Shows the hard disk error H and E, and waits for ESC or BREAK to boot from the floppy.
SHOW_HARD_DISK_ERROR = $0137

SHOW_HARD_DISK_ERROR_1 = $014D

;; Boots from floppy drive 0: asks for a disk until the drive is ready, clears the screen and restores the drive
;; to track 0. A failure there is error DC, D0 when the drive is not ready, or SC on a CRC error.
FLOPPY_BOOT = $0152

FLOPPY_BOOT_1 = $0167

FLOPPY_BOOT_2 = $0180

FLOPPY_BOOT_3 = $0197

;; Reads track 0's sectors to BOOT_LOAD, each up to TRIES times.
LOAD_TRACK = $01AF

LOAD_TRACK_1 = $01BB

LOAD_TRACK_2 = $01CF

LOAD_TRACK_3 = $01D9

LOAD_TRACK_4 = $01DD

LOAD_TRACK_5 = $01F3

;; Checks for BOOT and DIAG in the loaded track, then calls the disk's diagnostics and runs its boot code. A disk
;; without them is error RS.
CHECK_SIGNATURES = $01FA

;; The errors, each with its two letters in D and E. Floppy disk errors restore and deselect the drive first.
ERROR_DC = $021A

ERROR_D0 = $021F

ERROR_SC = $0224

ERROR_CK = $0229

ERROR_Z8 = $022E

ERROR_MF = $0233

ERROR_TK = $0238

ERROR_LD = $023D

ERROR_RS = $0242

;; Restores the floppy drive (before version 5) and deselects it.
FLOPPY_ERROR = $0245

;; Shows BOOT ERROR and the error's letters, and halts. It means to run what loaded on ESC or BREAK, but compares
;; the keyboard's status rather than the key, so never does.
;; In:    D, E = the letters
SHOW_ERROR = $0259

STOP = $027D

;; Waits about 5 loops, or BC loops from DELAY.
;; Out:   BC = 0
SHORT_DELAY = $027F

DELAY = $0282

;; Stops any floppy disk controller command and clears its data and status.
;; Out:   A = the status
;; Keeps: BC
RESET_FDC = $0288

;; Compares B bytes at DE and HL. In version 1, a difference is error RS.
;; Out:   zero = set when they match
COMPARE = $029A

;; Reads a key, if one is ready.
;; Out:   zero = set when it is ESC or BREAK
CHECK_BREAK = $02A2

;; Waits for the hard disk controller to finish a command.
;; Out:   zero = set when it succeeded, else A = the error register, or the status with bit 3 set when it timed
;;        out
;; Keeps: BC
HARD_DISK_WAIT = $02B1

HARD_DISK_WAIT_1 = $02B5

HARD_DISK_WAIT_2 = $02BF

HARD_DISK_WAIT_3 = $02CC

;; The sector that ends a hard disk's boot code starts with this.
END_BOOT_TEXT = $02D3

BOOT_ERROR_TEXT = $02E1

INSERT_TEXT = $02ED

DIAG_TEXT = $02FE

;; The 6845's registers R0-R15: 80 of 99 characters a line, 24 of 26 rows of 10 lines, and the cursor at $03E9.
CRTC_TABLE = $0302

ROM_END = $0319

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

