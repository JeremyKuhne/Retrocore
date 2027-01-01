; rom: $0000-$0FFF sha256=6c1e5d5ccd280ee01d9f852b60ddec07e719a45699a6220eabd50df9999632c6
; data: $0007-$0007
; data: $000E-$000F
; data: $0016-$0017
; data: $001E-$001F
; data: $0026-$0027
; data: $002E-$002F
; data: $0036-$0037
; data: $003C-$003D
; data: $0063-$0065
; data: $006C-$0073
; data: $007A-$007A
; data: $007F-$0091
; data: $009C-$00C0
; data: $0273-$083D
; data: $0CC4-$0CF1
; data: $0ED2-$0FFF
; equate: IMAGE_SIGNATURE_ADDRESS
;; The names of the TRS-80 Model 4P's boot ROM, $0000-$0FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Power-up and reset. The four bytes after DI are FDIV, the initials of Frank Durda IV, run as harmless loads.
RESET = $00

;; The restarts, each a jump through a vector in RAM at $4000-$4014. The JP after each is the vector's
;; image, which COPY_VECTORS copies there; RST $38's is a RET, as interrupts stay off.
RST_08 = $08

IMAGE_SIGNATURE_ADDRESS = $0B

;; RST $08's vector: disk I/O.
VECTOR_IMAGE = $0B

;; Turns NMIs off and selects 4 MHz with the I/O bus.
POWER_UP = $3E

;; Copies the seven vector images, eight bytes apart, to RST08_VECTOR-RST38_VECTOR, sets the stack and goes on to
;; set up the hardware.
COPY_VECTORS = $45

COPY_VECTORS_1 = $4D

COPY_VECTORS_2 = $4F

;; The NMI: through NMI_VECTOR, which ends a floppy sector read.
NMI = $66

;; The block COPY_RAM_BLOCK copies to NMI_VECTOR ($4015-$4047): the NMI's jump, the image file's name, and the routines
;; that must run with the boot ROM switched out.
RAM_BLOCK = $69

;; Runs at EXIT_RAM: switches the boot ROM out and goes to the booted program, at SECTOR_BUFFER or the address
;; BOOT_PROGRAM stores in EXIT_ADDRESS.
EXIT_BOOT = $74

;; Runs at HALT_RAM: halts, its bytes spelling fdiv.
HALT_FDIV = $7B

;; The version, shown by the V key.
VERSION_TEXT = $80

;; Runs at READ_WORD_RAM: reads the word at $000B of the RAM under the boot ROM, which tells whether a Model III ROM
;; image is there.
;; Out:   HL = the word, A = 1
READ_IMAGE_WORD = $92

RAM_BLOCK_END = $9C

;; Shown before the version.
VERSION_MSG = $9C

;; The 6845's registers R1-R15: all zero, as the Model III's display needs; the byte after them is not used.
CRTC_TABLE = $B1

;; Sets interrupt mode 1, stops the floppy disk controller and writes the 6845's registers.
SET_UP = $C1

SET_UP_1 = $CC

;; The period key held at reset runs the RAM test.
TEST_KEY = $D4

;; Clears both pages of video RAM, leaving page 0 shown.
CLEAR_PAGES = $DC

;; Copies RAM_BLOCK to NMI_VECTOR.
COPY_RAM_BLOCK = $EA

;; Clears the boot variables, scans the keyboard for keys held at reset, and restores the floppy drives.
SCAN_BOOT_KEYS = $F5

SCAN_BOOT_KEYS_1 = $0115

SCAN_BOOT_KEYS_2 = $011A

;; Acts on the key held at reset: F1 or 1 boots the hard disk, F2 or 2 the floppy disk, F3 or 3 starts the ROM
;; image, right SHIFT boots over the RS-232 port and V shows the version.
KEY_ACTION = $011D

KEY_ACTION_1 = $0129

KEY_ACTION_2 = $0130

KEY_ACTION_3 = $0135

KEY_ACTION_4 = $0137

KEY_ACTION_5 = $014A

;; Shows the message of an error code, in English, German and French, and halts.
;; In:    A = the error code
SHOW_ERROR = $0151

;; Halts in RAM, with the boot ROM switched out.
STOP = $0160

;; No key was held: boots from an ARCNET board, the hard disk or the floppy disk, whichever answers first.
AUTO_BOOT = $0163

;; Starts the Model III ROM image: the one in RAM, unless L was held, or MODEL%/III loaded from floppy drive 0.
START_IMAGE = $0175

START_IMAGE_1 = $0180

;; Sets the program's address in EXIT_ADDRESS, waits for ENTER or BREAK after a load if P was held, and goes to
;; it with the boot ROM switched out.
;; In:    HL = the program's address
BOOT_PROGRAM = $01A2

BOOT_PROGRAM_1 = $01AF

BOOT_PROGRAM_2 = $01B6

;; Boots from the hard disk. Returns only when it cannot: A = 0 when the boot sector needs the ROM image, else an
;; error code.
HARD_DISK_BOOT = $01C0

;; Boots from floppy drive 0, returning as HARD_DISK_BOOT does.
FLOPPY_BOOT = $01CA

;; Reads the boot sector of the device in A, notes its size, and runs it unless it needs the ROM image.
;; In:    A = 1 for floppy, 2 for hard disk
READ_BOOT_SECTOR = $01D0

;; Whether a Model III ROM image is in the RAM under the boot ROM: its jump table at $3000 and the word at $000B.
;; Out:   zero = set when it is
IMAGE_IN_RAM = $01EB

IMAGE_IN_RAM_1 = $01F2

;; Fills video RAM with spaces.
CLEAR_SCREEN = $0206

;; Whether the boot sector calls into the ROM area, and so needs the ROM image, unless N was held.
;; Out:   zero = set when it does
NEEDS_IMAGE = $0215

NEEDS_IMAGE_1 = $0220

NEEDS_IMAGE_2 = $0225

NEEDS_IMAGE_3 = $0228

NEEDS_IMAGE_4 = $023D

NEEDS_IMAGE_5 = $023F

;; RST $10: shows a text, ended by a zero byte, at a screen offset.
;; In:    HL = the text, DE = the offset (or a video RAM address)
;; Out:   DE = past the text, HL = at its zero byte, A = 0
SHOW_TEXT = $0249

SHOW_TEXT_1 = $024D

;; RST $18: shows a message list: words that are the addresses of texts, each shown after the one before, with
;; NEXT_LINE before a new screen offset and END_LIST at the end.
;; In:    HL = the list, zero = set when DE holds the first offset, else the list starts with it
SHOW_LIST = $0255

SHOW_LIST_1 = $0257

SHOW_LIST_2 = $025B

SHOW_LIST_3 = $025D

SHOW_LIST_4 = $0270

;; The message lists of the error codes 0-12.
ERROR_LISTS = $0273

;; Each error's message, in English, German and French on rows 0, 3 and 6 (errors 11 and 12 in English only).
MSG_ERROR0 = $028D

MSG_ERROR1 = $02B7

MSG_ERROR2 = $02DB

MSG_ERROR3 = $0303

MSG_ERROR4 = $0325

MSG_ERROR5 = $0349

MSG_ERROR6 = $036F

MSG_ERROR7 = $0397

MSG_ERROR8 = $03B1

MSG_ERROR9 = $03D5

MSG_ERROR10 = $03F7

MSG_ERROR11 = $0437

MSG_ERROR12 = $043D

;; Shown when P was held and the ROM image is loaded.
MSG_IMAGE_LOADED = $0443

;; Shown while the ROM image loads.
MSG_LOADING_IMAGE = $0491

TX_THE = $04B7

TX_LOADING = $04BC

TX_ROM_IMAGE = $04C5

TX_WAS_NOT = $04D0

TX_FOUND_ON_DRIVE = $04D9

TX_0 = $04E9

TX_ARCNET = $04EB

TX_BOOT = $04F3

TX_IS_NOT = $04F9

TX_AVAILABLE = $0501

TX_CAN_T_BE_LOADED = $050C

TX_TOO_MANY_EXTENTS = $051F

TX_FLOPPY = $0530

TX_HARD_DISK = $0538

TX_WHEN_YOU_ARE_READY = $0543

TX_CLOSE = $0557

TX_DOOR_AND_TRY_AGAIN = $055E

TX_LOST_DATA = $0572

TX_CRC = $057D

TX_SEEK_ERROR = $0582

TX_SPACE = $058D

TX_OR_USE_ANOTHER = $0590

TX_HAS_BEEN = $05A0

TX_SWITCH_DISKS_AND = $05A9

TX_PLEASE_WAIT = $05BB

TX_PRESS_ENTER = $05C7

TX_OR_BREAK = $05D6

TX_ID = $05E2

TX_IST_NICHT = $05E6

TX_GEFUNDEN_AUF = $05F1

TX_DISKETTEN_LAUFWERK = $05FF

TX_KANN = $0613

TX_IST_GELADEN = $0619

TX_DISKETTEN_WECHSELN_UND_DANN = $0626

TX_DIE_FESTPLATTE = $0643

TX_WERDEN = $0653

TX_ZU_VIELE_BEREICHE = $065B

TX_BEREIT = $066D

TX_SCHLIE_EN_UND_ERNEUT = $0675

TX_DURDA = $0692

TX_FEHLER = $0698

TX_NEU_STARTEN_ODER_EINE = $06A1

TX_DR_CKEN = $06CE

TX_ODER = $06D7

TX_WIRD = $06DD

TX_BITTE_WARTEN = $06E3

TX_IM_SYSTEM = $06F0

TX_SUCH = $06FA

TX_ABSENT = $0700

TX_E_DU = $0707

TX_DANS_L_UNIT_0 = $070D

TX_SYST_ME = $071D

TX_NON_CHARGEABLE = $0726

TX_SEGMENTS_TROP_NUMBREUX = $0736

TX_UNIT = $074D

TX_FRANK = $0754

TX_OU_UTILISEZ_UNE_AUTRE = $075B

TX_SOUPLE = $0778

TX_DUR = $0781

TX_NON_PR_TE = $0787

TX_FERMEZ_PORTE_D_UNIT = $0792

TX_CRC_2 = $07B5

TX_ERREUR = $07BB

TX_DE_CHERCHER = $07C3

TX_L_IMAGE = $07D1

TX_DU_ROM = $07DA

TX_CHARG_E = $07E2

TX_CHANGEZ_DE = $07EB

TX_ET_APPUYEZ_SUR = $07F7

TX_OU = $0808

TX_POUR_CONTINUER = $080C

TX_CHARGEMENT_DE = $081B

TX_VEUILLEZ_PATIENTER = $082A

;; RST $30: scans the keyboard for the keys held at reset. A letter A-G replaces the % of MODEL%; L, N, P and BREAK
;; set their flags; the boot keys set BOOT_KEY. ENTER ends the scan.
;; In:    BC = the passes
;; Out:   A = the boot key's code, zero = set when none
SCAN_KEYS = $083E

;; One pass of the scan.
SCAN_PASS = $0844

SCAN_PASS_1 = $084D

SCAN_PASS_2 = $0857

SCAN_PASS_3 = $0861

SCAN_PASS_4 = $086F

SCAN_PASS_5 = $0876

SCAN_PASS_6 = $0886

SCAN_PASS_7 = $088E

SCAN_PASS_8 = $0894

SCAN_PASS_9 = $08A7

SCAN_PASS_10 = $08AB

SCAN_PASS_11 = $08B0

;; RST $08: disk I/O: restores, seeks or reads a sector of the floppy or hard disk.
;; In:    A = 1 floppy, 2 hard disk; B = the function; C = the sector; DE = the cylinder; HL = the buffer
;; Out:   A = 0 and zero = set, or an error code
DISK_IO = $08B5

;; The hard disk: a controller answers when its sector register reads back. Sets up the task file: the sector, the
;; cylinder, and drive 0 with 256-byte sectors.
HARD_DISK_IO = $08C3

;; Waits for the hard disk to be ready.
HD_WAIT_READY = $08D6

HD_WAIT_READY_1 = $08D9

HD_WAIT_READY_2 = $08DC

HD_WAIT_READY_3 = $08ED

HD_WAIT_READY_4 = $08EE

;; Restores or seeks, then reads a sector into HL.
HD_SEEK_READ = $08F0

HD_SEEK_READ_1 = $08FA

HD_SEEK_READ_2 = $092D

HD_SEEK_READ_3 = $0933

;; Turns the hard disk's error register into an error code.
HD_ERROR = $0935

HD_ERROR_1 = $0938

;; Reads the hard disk's error register.
;; Out:   A = C = the errors, B = the status
HD_ERROR_REGISTER = $094C

;; Resets the hard disk controller, then enables it with wait states.
HD_RESET = $0956

HD_RESET_1 = $0959

;; Waits while the hard disk controller is busy or its heads move.
;; Out:   A = the status, zero = set when there was no error
HD_WAIT = $0962

;; The floppy disk.
FLOPPY_IO = $096F

;; Restores drive 0 to track 0.
FLOPPY_RESTORE = $0982

FLOPPY_RESTORE_1 = $099F

;; Function $32: restores drives 1, 2 and 3.
RESTORE_DRIVES = $09A2

RESTORE_DRIVES_1 = $09AA

RESTORE_DRIVES_2 = $09C2

RESTORE_DRIVES_3 = $09CA

;; Seeks, then reads a sector.
FLOPPY_SEEK_READ = $09CD

FLOPPY_SEEK_READ_1 = $09E1

FLOPPY_SEEK_READ_2 = $09E2

;; Turns the floppy disk controller's status into an error code.
FLOPPY_ERROR = $09E6

FLOPPY_ERROR_1 = $09EE

;; Reads a sector into HL: INI takes each byte, with the drive select's wait holding the Z80, until the
;; controller's NMI ends the read at FLOPPY_READ_END.
FLOPPY_READ = $0A00

FLOPPY_READ_1 = $0A14

FLOPPY_READ_2 = $0A2C

FLOPPY_READ_3 = $0A39

FLOPPY_READ_4 = $0A3E

;; The NMI at the end of a sector read: returns past the read loop with the status.
FLOPPY_READ_END = $0A48

FLOPPY_READ_END_1 = $0A4D

FLOPPY_READ_END_2 = $0A56

;; Waits 256 passes of a 13 T-state loop; DELAY_1 waits 18.
;; Keeps: BC
DELAY = $0A58

DELAY_1 = $0A5D

DELAY_2 = $0A60

;; Waits for the floppy disk controller to finish a command, or for the drive to be not ready.
;; Out:   A = the status
FLOPPY_WAIT = $0A64

FLOPPY_WAIT_1 = $0A67

;; Loads the ROM image MODEL%/III from floppy drive 0: finds the directory from the boot sector, searches it for the
;; file and loads it into the RAM under the boot ROM.
LOAD_IMAGE = $0A72

LOAD_IMAGE_1 = $0A8E

LOAD_IMAGE_2 = $0A91

LOAD_IMAGE_3 = $0AA2

LOAD_IMAGE_4 = $0AC4

;; Reads the next directory sector.
NEXT_DIRECTORY_SECTOR = $0ACC

NEXT_DIRECTORY_SECTOR_1 = $0AD8

NEXT_DIRECTORY_SECTOR_2 = $0ADF

;; Searches a directory sector for MODEL%/III.
SEARCH_DIRECTORY = $0AE0

SEARCH_DIRECTORY_1 = $0AE4

SEARCH_DIRECTORY_2 = $0B11

SEARCH_DIRECTORY_3 = $0B22

SEARCH_DIRECTORY_4 = $0B2D

;; Copies the file's directory entry to IMAGE_ENTRY and loads it.
FOUND_IMAGE = $0B36

;; RST $28: loads a program file in load module format through RST $20.
;; Out:   HL = its transfer address
LOAD_FILE = $0B48

LOAD_FILE_1 = $0B4A

LOAD_FILE_2 = $0B54

LOAD_FILE_3 = $0B5A

LOAD_FILE_4 = $0B63

LOAD_FILE_5 = $0B6B

LOAD_FILE_6 = $0B6D

;; RST $20: the next byte of the file being loaded from floppy disk.
;; Out:   A = the byte
NEXT_FILE_BYTE = $0B74

NEXT_FILE_BYTE_1 = $0B82

NEXT_FILE_BYTE_2 = $0B85

;; Reads the file's next sector.
NEXT_FILE_SECTOR = $0B88

NEXT_FILE_SECTOR_1 = $0B93

NEXT_FILE_SECTOR_2 = $0B9E

NEXT_FILE_SECTOR_3 = $0BAC

;; Moves to the file's next extent.
NEXT_EXTENT = $0BB7

NEXT_EXTENT_1 = $0BC9

;; Compares B bytes of a name with a pattern, in which % matches any character.
;; In:    DE = the pattern, HL = the name
;; Out:   zero = set when they match
COMPARE_NAMES = $0BF6

COMPARE_NAMES_1 = $0BFD

;; Multiplies A by B.
;; Out:   A = the product's low byte
MULTIPLY = $0C02

MULTIPLY_1 = $0C07

;; Reads a floppy sector into SECTOR_BUFFER.
READ_SECTOR = $0C0B

READ_SECTOR_1 = $0C0C

;; An ARCNET board answered: shows that it cannot boot from it.
ARCNET_FOUND = $0C15

;; Boots over the RS-232 port (right SHIFT at reset): finds the baud rate, then loads a program file through RST
;; $20 from the port.
RS232_BOOT = $0C1A

RS232_BOOT_1 = $0C1F

RS232_BOOT_2 = $0C28

;; Finds the baud rate of the sender's characters.
FIND_BAUD = $0C3E

FIND_BAUD_1 = $0C40

FIND_BAUD_2 = $0C47

FIND_BAUD_3 = $0C4E

FIND_BAUD_4 = $0C57

FIND_BAUD_5 = $0C59

FIND_BAUD_6 = $0C74

;; Shows a receive error and starts again.
RS232_ERROR = $0C8B

;; Receives a byte from the RS-232 port: RST $20 during an RS-232 boot.
;; Out:   A = the byte
RS232_RECEIVE = $0CA4

;; Sends a text, ended by a zero byte, over the RS-232 port.
;; In:    HL = the text
RS232_SEND_TEXT = $0CB0

;; Makes a code 0-15 the letter A-P in ERROR_LETTER, a one-letter text for a message list.
;; Out:   zero = clear
CODE_LETTER = $0CBE

;; Ended by the zero that starts NOT_READY_LIST.
FOUND_BAUD_TEXT = $0CC4

;; The RS-232 boot's message lists.
NOT_READY_LIST = $0CD4

;; Three spaces, to erase the "Not" while the port is ready.
BLANK_TEXT = $0CDC

FOUND_BAUD_LIST = $0CE0

RECEIVE_ERROR_LIST = $0CE8

;; The RAM test (the period key at reset), which runs until RESET with its stack in video RAM.
RAM_TEST = $0CF2

;; Fills the screen with spaces and goes on at IX.
CLEAR_AND_GO = $0D04

;; Shows the title and waits for ENTER.
RAM_TEST_TITLE = $0D14

RAM_TEST_TITLE_1 = $0D2F

;; Shows the column headings.
RAM_TEST_HEADINGS = $0D3D

;; Round 1: writes and reads $55 through RAM.
RAM_ROUND1 = $0D4F

RAM_ROUND1_1 = $0D6C

RAM_ROUND1_2 = $0D77

;; Round 2: $AA.
RAM_ROUND2 = $0D7D

RAM_ROUND2_1 = $0D9A

RAM_ROUND2_2 = $0DA5

;; Round 3: each byte's own address.
RAM_ROUND3 = $0DAC

RAM_ROUND3_1 = $0DAE

RAM_ROUND3_2 = $0DDA

RAM_ROUND3_3 = $0DED

RAM_ROUND3_4 = $0DF3

RAM_ROUND3_5 = $0DFE

;; Shows a failing address and its bits.
RAM_ERROR = $0E0A

RAM_ERROR_1 = $0E1C

;; The RAM test's texts.
RAM_TEST_TEXTS = $0ED2

RAM_ENTER_TEXT = $0EE3

RAM_ERRORS_TEXT = $0F0C

RAM_HEADINGS_TEXT = $0F32

RAM_PATTERN_TEXT = $0F56

;; Written over the 55h for round 2.
RAM_AA_TEXT = $0F6A

;; Round 3's title, its pattern after it.
RAM_ADDRESS_TEXT = $0F6E

;; Shown where the stack is, as video RAM holds it.
RAM_STACK_TEXT = $0F92

COPYRIGHT = $0FEB

MODEL3_JUMP_TABLE = $3000

KEYBOARD_ROW0 = $3801

KEYBOARD_ROW1 = $3802

KEYBOARD_ROW2 = $3804

KEYBOARD_ROW4 = $3810

KEYBOARD_ROW5 = $3820

KEYBOARD_ROW6 = $3840

KEYBOARD_ROW7 = $3880

VIDEO = $3C00

RST08_VECTOR = $4000

RST10_VECTOR = $4003

RST18_VECTOR = $4006

RST20_VECTOR = $4009

RST28_VECTOR = $400C

RST30_VECTOR = $400F

RST38_VECTOR = $4012

NMI_VECTOR = $4015

IMAGE_NAME = $4018

IMAGE_LETTER = $401D

EXIT_RAM = $4020

EXIT_ADDRESS = $4024

HALT_RAM = $4027

READ_WORD_RAM = $403E

BOOT_TYPE = $4055

BOOT_SIZE = $4056

BAUD_CODE = $4057

IMAGE_LOADED = $4058

BOOT_KEY = $4059

BREAK_HELD = $405B

FIRST_SECTOR = $405C

DIR_CYLINDER = $405D

NEXT_SECTOR = $405E

SIDES = $405F

SECTORS_LEFT = $4060

FILE_CYLINDER = $4062

GRANULE_SECTORS = $4063

NO_IMAGE_HELD = $4064

PAUSE_HELD = $4065

LOAD_HELD = $4066

RESTORE_ERROR = $4067

ERROR_LETTER = $4068

BOOT_VARIABLES_END = $406B

STACK_TOP = $40A0

IMAGE_ENTRY = $40A2

SECTOR_BUFFER = $4300

