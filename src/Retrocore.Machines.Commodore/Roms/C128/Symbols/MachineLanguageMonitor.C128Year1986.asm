; rom: $B000-$BFFF sha256=8c377da290f9bc30eca9f2451a6eba582e8e6271af52dfb0ef85b38b5eb8dc75
; rom: $B000-$BFFF sha256=f3cdd1b3c5c7d81c4978aad988d2dad7cafe87032f7db7df3bd81a2128415895
; data: $B00C-$B013
; data: $B03D-$B045
; data: $B053-$B06F
; data: $B0BF-$B0C1
; data: $B0E6-$B119
; data: $B1CC-$B1CF
; data: $B20E-$B210
; data: $B233-$B233
; data: $B3C7-$B3CD
; data: $B536-$B53A
; data: $B5B1-$B5B4
; data: $B5F5-$B5F8
; data: $B6C3-$B7A4
; data: $B7C8-$B7C8
; data: $B87D-$B87D
; data: $B88A-$B891
; data: $B8B0-$B8B2
; data: $B8BC-$B8C0
; data: $B9AE-$B9AE
; data: $BA94-$BA94
; data: $BB72-$BFFF
;; The names of the Commodore 128's monitor, 1986 and 1985, $B000-$BFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; The bank for G and J, and the one a BRK left.
BANK = $02

;; The PC for G and J, high byte first.
PC = $03

S_REG = $05

A_REG = $06

X_REG = $07

Y_REG = $08

;; The stack pointer when the monitor was entered, which G restores.
STKPTR = $09

;; A number read (CVTPARAM): 3 bytes, low first, the third the bank. So also each command's value: a count (M's
;; lines, D's bytes), a destination (C's and T's), a byte (F's fill, H's pattern) or @'s device.
T0 = $60

;; A count: a range's bytes less one. Also scratch: ASSMBLE's pattern length (the packed mnemonic and the
;; operand; the format in T1+1), PRNTMN's packed mnemonic, and the @ command's word count.
T1 = $63

;; The working pointer: address and bank.
T2 = $66

;; The index of the next character in BUF.
MTXTPTR = $7A

STATUS = $90

;; The kernal's load or verify flag, which the monitor also uses for its own: the L, S or V letter, the copy flag,
;; and the search pattern's length.
VERCK = $93

;; Where ASSMBLE's pattern match has reached in XPORM.
PTR2 = $9F

FNLEN = $B7

SA = $B9

FA = $BA

FNADR = $BB

BA = $C6

FNBANK = $C7

;; The keyboard buffer's count.
NDX = $D0

;; Bit 7 set while the 80-column screen is in use.
MODE = $D7

;; The input buffer, which BASIC shares.
BUF = $0200

;; INDSTA's and INDCMP's pointer: the page 0 address of the address.
STAVEC = $02B9

CMPVEC = $02C8

;; The monitor's command vector: points at JIMONRTN, or at a program's own commands. M128's table calls it
;; IEXMON.
;; Also: IMON (M128)
IEXMON = $032E

;; The keyboard buffer.
KEYBUF = $034A

;; BASIC's restart vector, which X jumps through.
SYSTEM_VECTOR = $0A00

;; The search pattern for H.
HBUFF = $0A80

;; The number conversions' work: a BCD value, 4 bytes high first, then a power of 2 (HEXDEC). Also ASSMBLE's
;; pattern: the packed mnemonic, then the operand's characters.
;; Also: ASMBUF (M128)
XPORM = $0AA0

;; The decoded instruction's format (INDCTBL).
FORMAT = $0AAA

;; The decoded instruction's operand length, 0 to 2.
LENGTH = $0AAB

;; The mnemonic ASSMBLE reads, 3 characters.
MSAL = $0AAC

;; A saved X. Also SUBT0's amount.
SXREG = $0AAF

;; The opcode ASSMBLE is trying.
OPCODE = $0AB1

;; MINDFET's, MINDSTA's and MINDCMP's saved X.
XSAVE = $0AB2

;; $80 while a copy runs from the end.
DIRECTION = $0AB3

;; CVTPARAM's digits; PNTDIGITS's printed digits.
COUNT = $0AB4

NUMBER = $0AB5

SHIFT = $0AB6

;; A range's end; CVTPARAM's copy of the value for a decimal digit.
TEMPS = $0AB7

;; The monitor's jump table. JMOMNIT: the cold start (the BASIC MONITOR command, or RUN/STOP held at reset).
JMOMNIT = $B000

;; The break entry: the kernal's RESTOR points CBINV here, so a BRK enters the monitor.
JMONBRK = $B003

;; Where IEXMON points: returns into MONMAIN to look up the command.
JIMONRTN = $B006

;; Enters at a BRK: prints BREAK and a bell, then takes the bank, Y, X, A, SR and PC the kernal's IRQ entry
;; left on the stack into BANK to Y_REG.
MONBRK = $B009

PULL_REGISTERS = $B019

;; The cold start: the system map, the registers zeroed, PC = $B000 in bank 15, and MONITOR printed.
MOMNIT = $B021

;; Both entries: keeps the stack pointer in STKPTR, turns on the kernal's messages, enables interrupts,
;; and shows the registers.
MONITOR_ENTERED = $B046

;; The R command: prints the register heading, then "; " and the bank and PC, SR, A, X, Y and SP, so the line
;; can be edited and entered as a ; command.
SHOWREG = $B050

SHOW_NEXT_REGISTER = $B080

;; The main loop: reads a line into BUF, skips spaces, and jumps through IEXMON with the command's character
;; in A.
MONMAIN = $B08B

READ_LINE = $B092

SKIP_SPACES = $B0A6

;; Looks command character A up in COMTBL. The first 15 run through EXECTBL with their parameter read
;; (EVALPARM's RTS goes to the command), $ + & % convert a number (NUMCVRT), and L, S and V go to MONLSV.
FIND_COMMAND = $B0B2

NEXT_COMMAND = $B0B4

;; Prints a question mark after the line (cursor right, ?) and starts again.
MONERR = $B0BC

COMMAND_FOUND = $B0C5

LOAD_SAVE_VERIFY = $B0DB

CONVERT_NUMBER = $B0E0

;; The X command: returns to BASIC through SYSTEM_VECTOR.
EXITMON = $B0E3

;; The commands MONMAIN knows: the first 15 run through EXECTBL, then $ + & % (number conversion, and the
;; bases CVTPARAM reads) and L S V.
COMTBL = $B0E6

;; The addresses, less 1 for the RTS that reaches them, of COMTBL's first 15 commands.
EXECTBL = $B0FC

;; Reads the byte at T2 + Y in bank T2+2 (INDFET).
;; Out: A = the byte
;; Keeps: X
MINDFET = $B11A

;; Writes A to T2 + Y in bank T2+2 (INDSTA).
;; Keeps: X
MINDSTA = $B12A

;; Compares A with the byte at T2 + Y in bank T2+2 (INDCMP).
;; Out: zero = set when equal
;; Keeps: X
MINDCMP = $B13D

;; The M command: shows lines of 8 bytes (40 columns) or 16 (80) from the first address to the second, or
;; 12 lines from the first or from where the last command left T2.
SHOWMEM = $B152

TWELVE_LINES = $B15C

SHOW_RANGE = $B162

BYTES_TO_LINES = $B16E

SHOW_NEXT_LINE = $B177

NEXT_LINE_ADDRESS = $B186

SHOWMEM_DONE = $B18E

SHOWMEM_ERROR = $B191

;; The ; command: sets the bank and PC (CHNGADD), then SR, A, X, Y and SP in order from the values given.
CHNGREG = $B194

NEXT_REGISTER_VALUE = $B199

CHNGREG_DONE = $B1A8

;; The > command: writes the values given, up to a line's 8 or 16, from the address given, then shows the
;; line again over the one entered.
CHNGMEM = $B1AB

NEXT_MEMORY_VALUE = $B1B2

CHECK_8_VALUES = $B1C5

SHOW_CHANGED_LINE = $B1C9

;; The G command: sets the bank and PC if given, restores the stack pointer to STKPTR, and jumps there
;; with the registers (JMPFAR).
GOTOLOC = $B1D6

;; The J command: sets the bank and PC if given and calls there with the registers (JSRFAR), returning to
;; MONMAIN.
JMPSUB = $B1DF

;; Shows a line of memory from T2: >, the bank and address, 8 or 16 bytes in hex, then a colon and the same
;; bytes reversed as characters, with a period for a code below $20 or from $80 to $9F.
SHOWLIN = $B1E8

NEXT_HEX_BYTE = $B1F7

SHOW_HEX_BYTE = $B1FA

CHECK_8_BYTES = $B209

NEXT_CHARACTER = $B213

SHOW_CHARACTER = $B220

CHECK_8_CHARACTERS = $B22C

;; The C command (and T at XFER): compares, or copies and compares, the range from the first address to the
;; second with the memory at the third, showing each source address that differs. VERCK is $80 for a copy, which runs
;; from the end (DIRECTION $80) when the target is above the source.
CMPXFR = $B231

XFER = $B234

CMPXFR_ERROR = $B247

CHECK_DIRECTION = $B24A

COPY_END_POINTER = $B26D

START_COMPARE = $B27A

COMPARE_NEXT = $B27F

COMPARE_BYTE = $B299

NEXT_TARGET = $B2AA

MOVE_BACKWARD = $B2BA

MOVE_FORWARD = $B2C3

COUNT_BYTE = $B2C6

CMPXFR_DONE = $B2CB

;; The H command: finds a pattern of up to 32 bytes, given as values or, after an apostrophe, as text, in
;; the range, and shows each address where it starts.
SEARCH = $B2CE

COPY_TEXT_PATTERN = $B2E3

READ_VALUE_PATTERN = $B2F2

STORE_PATTERN_VALUE = $B2F8

START_SEARCH = $B307

SEARCH_NEXT = $B30C

COMPARE_PATTERN = $B30E

SEARCH_ADVANCE = $B324

SEARCH_DONE = $B331

SEARCH_ERROR = $B334

;; The L, S and V commands (VERCK holds the letter): sets device 1, secondary address 1 and bank 0, copies
;; a quoted name to FNBUFF, then takes the device, the start and, for S, the end. A load or verify without a
;; start is not relocated; with one it loads there (secondary address 0).
MONLSV = $B337

FIND_NAME = $B34E

COPY_NAME = $B35D

MONLSV_ERROR = $B370

NAME_COPIED = $B373

;; Saves from T2 to the end address in X (low) and Y (high) (SAVE), with secondary address 0.
MONSAVE = $B39F

MONLSV_DONE = $B3A8

;; Loads (L) or verifies (V) with LOAD, printing ERROR when a verify fails (a failed load goes to MONERR).
MONLOAD = $B3AB

DO_LOAD = $B3B7

LOAD_AT_ADDRESS = $B3D1

;; The F command: fills the range, in one bank, with the value given.
FILLMEM = $B3DB

FILL_NEXT = $B3EE

FILLMEM_DONE = $B400

FILLMEM_ERROR = $B403

;; The A command, and the period: assembles the instruction after the address. It packs the mnemonic into
;; XPORM (5 bits a letter, less $3F), builds the operand's pattern in XPORM+2 on (a number becomes $ and two or
;; four zeros), then tries every opcode until one disassembles to the same pattern. It stores the instruction,
;; shows it disassembled, and puts "A " and the next address in the keyboard buffer.
ASSMBLE = $B406

START_MNEMONIC = $B40B

READ_MNEMONIC = $B413

STORE_MNEMONIC_CHAR = $B41F

PACK_MNEMONIC = $B42B

PACK_BITS = $B436

ASSMBLE_ERROR = $B442

READ_OPERAND = $B445

NEXT_OPERAND_PART = $B447

CHECK_WIDTH = $B46B

DUMMY_ZEROS = $B471

STORE_ZERO = $B473

OPERAND_READ = $B47A

COPY_OPERAND_CHAR = $B47C

FIND_OPCODE = $B48F

TRY_OPCODE = $B496

MATCH_MODE = $B4B4

MATCH_ZEROS = $B4BD

MATCH_MODE_CHARS = $B4CC

NEXT_MODE_POSITION = $B4DF

MATCH_BRANCH = $B4E4

CHECK_PATTERN_LENGTH = $B4EA

STORE_INSTRUCTION = $B4F3

BRANCH_BACKWARD = $B511

STORE_OFFSET = $B519

STORE_OPERAND = $B521

STORE_BYTE = $B524

STORE_OPCODE = $B52A

ASSMBLE_FAILED = $B579

;; Matches A twice against the pattern (MATCH_CHAR).
MATCH_TWO = $B57C

;; Matches A against the pattern's next character at PTR2; on a mismatch, drops the caller and tries the
;; next opcode (NEXT_OPCODE).
MATCH_CHAR = $B57F

NEXT_OPCODE = $B58B

CHAR_MATCHED = $B593

;; The D command: disassembles from the first address to the second, or else the instructions that start in the
;; 21 bytes from the first address or from T2.
DISASSM = $B599

DEFAULT_COUNT = $B5A3

DISASSEMBLE_RANGE = $B5A9

DISASSEMBLE_NEXT = $B5AE

DISASSM_DONE = $B5CE

DISASSM_ERROR = $B5D1

;; Shows the instruction at T2: a period, the address, the bytes, the mnemonic and the operand, a branch's as
;; its target.
;; Out: LENGTH = the operand's length
DISASM1 = $B5D4

;; As DISASM1, without the period.
SHOW_INSTRUCTION = $B5DC

NEXT_INSTRUCTION_BYTE = $B5EF

SHOW_INSTRUCTION_BYTE = $B5FC

COUNT_INSTRUCTION_BYTE = $B602

SHOW_MODE = $B60F

SHOW_OPERAND = $B618

SHOW_MODE_CHARS = $B62A

NEXT_MODE_CHAR = $B63D

SHOW_BRANCH_TARGET = $B641

PRINT_TARGET = $B64A

;; Adds branch offset A, sign-extended, and the carry to T2's address.
;; Out: A = the low byte; X = the high byte
BRANCH_TARGET = $B64D

ADD_OFFSET = $B653

BRANCH_TARGET_DONE = $B658

;; Decodes opcode A: its mode from OPCDTBL and INDCTBL, and its mnemonic's place in MNEMTBL. An opcode
;; with no instruction gets mode 0, one byte (NO_INSTRUCTION).
;; Out: A = the mnemonic's index; FORMAT = the mode's flags; LENGTH = the operand's length, 0 to 2
CALCMN = $B659

LOOK_UP_MODE = $B668

MODE_FOUND = $B673

NO_INSTRUCTION = $B677

SET_FORMAT = $B67B

NEXT_INDEX_BIT = $B692

SHIFT_INDEX = $B696

COUNT_INDEX_BIT = $B69D

;; Unpacks mnemonic A from MNEMTBL and prints its X letters (3) and a space.
PRNTMN = $B6A1

NEXT_LETTER = $B6AC

UNPACK_LETTER = $B6B0

;; Each opcode's mode, as a nibble that indexes INDCTBL (CALCMN). An even opcode's is in byte opcode / 4, in the
;; high nibble when the opcode's bit 1 is clear and the low when set; the modes of opcodes ending in binary 01 are
;; in bytes 64 to 67, by bits 2 to 4.
OPCDTBL = $B6C3

;; Each mode's format: bits 0-1 the operand's length, the others which characters of MODETBL and MODETBL2 the
;; operand shows (read from bit 7). $9D is a branch's.
INDCTBL = $B707

;; The characters before (from the end) and after the operand, by position: MODETBL's first, then MODETBL2's.
MODETBL = $B715

MODETBL2 = $B71B

;; The mnemonics, each packed into two bytes (5 bits a letter, less $3F, from bit 15, bit 0 unused): their high
;; bytes, by CALCMN's index.
MNEMTBL = $B721

;; Their low bytes.
MNEMTBR = $B761

;; Not used.
NOT_USED = $B7A1

;; Reads a parameter (EVALPARM) from the character before the text pointer.
GETPARM = $B7A5

;; Reads a number from BUF into T0 (CVTPARAM). A bad number, or one followed by anything but a space, a comma or
;; the line's end (GETCHR's: also a colon or a question mark), drops the caller and goes to MONERR.
;; Out: carry = set when the line ends with no number; clear otherwise, even for a space or comma with no digits;
;; A = COUNT, the digits read
EVALPARM = $B7A7

CHECK_SEPARATOR = $B7BA

PARAMETER_ERROR = $B7C2

NO_PARAMETER = $B7C7

PARAMETER_FOUND = $B7C9

;; Converts the number at the text pointer into T0 (3 bytes): hexadecimal, or after $, + (decimal), & (octal)
;; or % (binary).
;; Out: carry = set when the number is bad or above $FFFFF; A = COUNT, its digits; SHIFT = the base, or
;; the caller's Y when the line ends first
;; Keeps: X, Y
CVTPARAM = $B7CE

SKIP_LEADING_SPACES = $B7DD

CHECK_PREFIX = $B7E5

FIND_BASE = $B7EB

BASE_FOUND = $B7F6

NEXT_DIGIT = $B7FF

CHECK_DIGIT = $B813

SAVE_VALUE = $B826

SHIFT_VALUE = $B82E

SHIFT_BIT = $B831

ADD_DIGIT = $B862

BAD_NUMBER = $B87C

NUMBER_DONE = $B87E

;; The bases CVTPARAM reads, by prefix in COMTBL+15's order ($ + & %): 16, 10, 8 and 2. Then, at BASETBL+4, the
;; bits each digit shifts the value by; a decimal digit's 3 add twice the old value, making 10.
BASETBL = $B88A

;; Prints T2's bank and address, five hex digits, and a space.
PRNTHEX = $B892

;; Prints A (low) and X (high) as four hex digits and a space.
PRINT_WORD = $B89F

;; Prints A as two hex digits and a space.
PRINT_BYTE = $B8A5

;; Prints a space.
PRINT_SPACE = $B8A8

;; Moves the cursor to the start of the line it was on (return, cursor up).
LINE_START = $B8AD

;; Prints a return.
NEW_LINE = $B8B4

;; Starts a new, cleared line (return, ESC Q, space).
CLRLIN = $B8B9

;; Prints A as two hex digits.
;; Keeps: X
PRNTBYT = $B8C2

;; Converts A to two hex digits.
;; Out: A = the high digit, X = the low
CVTBYT = $B8D2

TO_HEX_DIGIT = $B8DC

HEX_DIGIT_DONE = $B8E4

;; As GETCHR, from the character before the text pointer.
TESTCHR = $B8E7

;; Reads the next character of BUF at MTXTPTR and moves past it.
;; Out: A = the character; zero = set at the line's end (0), a colon or a question mark
;; Keeps: X
GETCHR = $B8E9

GETCHR_DONE = $B8F9

;; Copies T0, the number read, to T2, the working pointer.
MOVEVAL = $B901

;; Subtracts T2 from T0.
;; Out: T0 = the difference; carry = clear when T0 was below T2
CALCCNT = $B90E

;; Subtracts 1 from T0 (SUBT0 with 1).
DECT0 = $B922

;; Subtracts A from T0.
;; Out: carry = clear when T0 goes below 0
SUBT0 = $B924

;; Subtracts 1 from T1, the count.
;; Out: carry = clear when it goes below 0
DECCNT = $B93C

;; Adds 1 to T2, carrying into the bank.
INCPTR = $B950

;; Adds A to T2, carrying into the bank.
ADDPTR = $B952

ADDPTR_DONE = $B95F

;; Subtracts 1 from T2, borrowing from the bank.
DECPTR = $B960

;; With carry clear (an address read), sets BANK and PC from T0.
CHNGADD = $B974

CHNGADD_DONE = $B982

;; Reads a range: copies the start, which the caller has read into T0, to T2, reads the end into TEMPS, and puts
;; the count, end - start, into T1.
;; In: carry = from reading the start: set when the line ended before it
;; Out: carry = set when an address is missing or the end is below the start
PREPPTR = $B983

RANGE_ERROR = $B9AF

;; The $, +, & and % commands: shows the number given in hexadecimal, decimal, octal and binary.
NUMCVRT = $B9B1

SHOW_HEX_WORD = $B9C7

;; Converts T0 to BCD in XPORM, 4 bytes high first, adding the powers of 2 (XPORM+4 on) in decimal mode
;; with interrupts off. It shifts the value out of T2, a copy (MOVEVAL).
HEXDEC = $BA07

CLEAR_XPORM = $BA0E

NEXT_BIT = $BA1C

ADD_POWER = $BA27

DOUBLE_POWER = $BA33

DOUBLE_DIGITS = $BA36

;; Prints T0 in octal or binary, through XPORM (PNTDIGITS).
;; In: A = 0; X = the digits; Y = the bits per digit - 1
PNTOBD = $BA47

;; Prints the value in XPORM, 4 bytes high first, as X digits of Y + 1 bits each, without leading zeros
;; (the last digit always shows); BCD with Y = 3 prints in decimal.
;; In: A = 0; X = the digits; Y = the bits per digit - 1
PNTDIGITS = $BA5D

NEXT_OUT_DIGIT = $BA63

SHIFT_OUT_BIT = $BA68

PRINT_DIGIT = $BA84

DIGIT_DONE = $BA8C

;; The @ command: sends the rest of the line to the device given (default 8, 4 to 30) on channel 15 and
;; shows its reply, or shows the directory (SHOWDIR) when the rest starts with $.
DISKCMD = $BA90

DEVICE_GIVEN = $BA95

SEND_COMMAND_CHAR = $BAC9

COMMAND_SENT = $BAD7

SHOW_STATUS_CHAR = $BAE4

DISKCMD_DONE = $BAF4

DISKCMD_ERROR = $BB00

;; Shows the directory: opens the rest of the line, from the $, as the file name with secondary address $60
;; (channel 0), and prints each line's block count and text.
SHOWDIR = $BB03

FIND_NAME_END = $BB08

SKIP_WORDS = $BB2F

READ_WORD = $BB31

SHOW_DIRECTORY_CHAR = $BB58

DIRECTORY_LINE_DONE = $BB66

MMU_CR = $FF00

SETBNK = $FF68

JSRFAR = $FF6E

JMPFAR = $FF71

INDFET = $FF74

INDSTA = $FF77

INDCMP = $FF7A

;; Prints the text after the call, to a zero.
PRIMM = $FF7D

SETMSG = $FF90

SETLFS = $FFBA

SETNAM = $FFBD

OPEN = $FFC0

CLOSE = $FFC3

CHKIN = $FFC6

CKOUT = $FFC9

CLRCH = $FFCC

BASIN = $FFCF

BSOUT = $FFD2

LOAD = $FFD5

SAVE = $FFD8

STOP = $FFE1

