; rom: $0000-$07FF sha256=d6dd67f601a6e1b4d99f6fd729aaa9bc3f628d39b9adf25261d2ed95622b09c1
; data: $035A-$07FF
;; The names of the TRS-80 Model II's boot ROM, version 5, $0000-$07FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Power-up and reset: maps video RAM in.
RESET = $00

;; Stops the DMA controller and resets the CTC's channels, the PIO's interrupts and the SIO's channels.
RESET_DEVICES = $08

;; Fills the screen with inverse spaces, which shows white once the display starts.
TEST_SCREEN = $2C

;; Writes the 6845's registers from CRTC_TABLE, R15 first.
SET_CRTC = $39

SET_CRTC_1 = $3F

;; Passes $AA through the registers and checks that it comes out unchanged.
TEST_CPU = $49

;; Checks that each byte of RAM from TEST_RAM_START up holds its complement, leaving it as it was.
TEST_RAM = $6B

TEST_RAM_1 = $73

;; Waits a while for the drives, reading and dropping any keys.
SETTLE = $81

SETTLE_1 = $83

SETTLE_2 = $8B

;; Seeks each floppy drive, 3 down to 0, to track 5, so that the restore that boots one checks its stepping.
SEEK_FLOPPIES = $94

SEEK_FLOPPIES_1 = $99

;; Boots from the hard disk, when there is one, waiting for it to be ready. ESC or BREAK boots from the floppy.
HARD_DISK_BOOT = $B8

HARD_DISK_BOOT_1 = $D7

HARD_DISK_BOOT_2 = $E3

;; Restores each ready hard disk, 3 down to 0, and seeks it to cylinder 5, then restores drive 0.
HARD_DISK_RESTORE = $EE

HARD_DISK_RESTORE_1 = $F1

HARD_DISK_RESTORE_2 = $010F

;; Restores drive 0, trying 30 times. A failure is error H0.
HARD_DISK_RESTORE_0 = $0115

HARD_DISK_RESTORE_0_1 = $0121

;; Reads the hard disk's sectors from sector 1 into RAM from $0000 up, until one starts with END_BOOT_TEXT, and
;; jumps to that one.
HARD_DISK_LOAD = $0137

HARD_DISK_LOAD_1 = $0142

HARD_DISK_LOAD_2 = $014F

;; The hard disk was not ready: error HT.
HARD_DISK_TIMEOUT = $0182

;; Names a hard disk error by the first bit set in the WD1010's error register: HC bit 6 (a CRC error), HI bit 5,
;; HN bit 4 (the sector not found), HA bit 2 (an aborted command), H0 bit 1 (track 0 not found), HM bit 0 (no
;; data mark), and HD otherwise.
;; In:    A = the error register
HARD_DISK_ERROR = $0186

HARD_DISK_ERROR_1 = $01A0

;; Shows the hard disk error H and E, and waits for ESC or BREAK to boot from the floppy.
SHOW_HARD_DISK_ERROR = $01AC

SHOW_HARD_DISK_ERROR_1 = $01C2

;; Boots from floppy drive 0: asks for a disk until the drive is ready, clears the screen and restores the drive
;; to track 0. A failure there is error DC, D0 when the drive is not ready, or SC on a CRC error.
FLOPPY_BOOT = $01C7

FLOPPY_BOOT_1 = $01DC

FLOPPY_BOOT_3 = $01F9

FLOPPY_BOOT_4 = $0205

;; Reads track 0's sectors to BOOT_LOAD, each up to TRIES times.
LOAD_TRACK = $0217

LOAD_TRACK_1 = $0223

LOAD_TRACK_2 = $0237

LOAD_TRACK_3 = $0241

LOAD_TRACK_4 = $0245

LOAD_TRACK_5 = $025B

;; Checks for BOOT and DIAG in the loaded track, then calls the disk's diagnostics and runs its boot code. A disk
;; without them is error RS.
CHECK_SIGNATURES = $0262

;; The errors, each with its two letters in D and E. Floppy disk errors restore and deselect the drive first.
ERROR_DC = $0282

ERROR_D0 = $0287

ERROR_SC = $028C

ERROR_Z8 = $0291

ERROR_MF = $0296

ERROR_TK = $029B

ERROR_LD = $02A0

ERROR_RS = $02A5

;; Restores the floppy drive (before version 5) and deselects it.
FLOPPY_ERROR = $02A8

;; Shows BOOT ERROR and the error's letters, and halts. It means to run what loaded on ESC or BREAK, but compares
;; the keyboard's status rather than the key, so never does.
;; In:    D, E = the letters
SHOW_ERROR = $02AC

STOP = $02D0

;; Waits about 5 loops, or BC loops from DELAY.
;; Out:   BC = 0
SHORT_DELAY = $02D2

DELAY = $02D5

;; Stops any floppy disk controller command and clears its data and status.
;; Out:   A = the status
;; Keeps: BC
RESET_FDC = $02DB

;; Compares B bytes at DE and HL. In version 1, a difference is error RS.
;; Out:   zero = set when they match
COMPARE = $02ED

;; Reads a key, if one is ready.
;; Out:   zero = set when it is ESC or BREAK
CHECK_BREAK = $02F5

;; Waits for the hard disk controller to finish a command.
;; Out:   zero = set when it succeeded, else A = the error register, or the status with bit 3 set when it timed
;;        out
;; Keeps: BC
HARD_DISK_WAIT = $0304

HARD_DISK_WAIT_1 = $0308

HARD_DISK_WAIT_2 = $0312

HARD_DISK_WAIT_3 = $031F

HARD_DISK_WAIT_4 = $032F

;; Waits for the floppy disk controller to start and finish a command. When it does not finish, error DC.
;; Keeps: AF, BC
WAIT_FDC = $0333

WAIT_FDC_1 = $033A

WAIT_FDC_2 = $0344

WAIT_FDC_3 = $0347

WAIT_FDC_4 = $0354

;; The sector that ends a hard disk's boot code starts with this.
END_BOOT_TEXT = $035A

BOOT_ERROR_TEXT = $0368

INSERT_TEXT = $0374

DIAG_TEXT = $0385

;; The 6845's registers R0-R15: 80 of 99 characters a line, 24 of 26 rows of 10 lines, and the cursor at $03E9.
CRTC_TABLE = $0389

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

