; rom: $F000-$FFFF sha256=7cf8678b748bda1ffedee69ea54888feb3f5ec66dca8143375cbdf8c3de4d573
; data: $F000-$F0D1
; data: $F0D4-$F0D4
; data: $F1B8-$F1B8
; data: $F3B2-$F3B2
; data: $F7AC-$F7AE
; data: $FD4C-$FF92
; data: $FFED-$FFFF
;; The names of the PET's kernal of BASIC 4, $F000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../PetEquates.asm"

ST_WRITE_TIMEOUT = 1

TAPE_PROGRAM = 1

ST_READ_TIMEOUT = 2

TAPE_DATA = 2

TAPE_DATA_HEADER = 4

TAPE_END_OF_TAPE = 5

IRQV_LEADER = 8

IRQV_WRITE = 10

IRQV_NORMAL = 12

IRQV_READ = 14

ST_EOI = 64

TXTPTR = 119

KEY_SHIFTED = 128

ST_NOT_PRESENT = 128

LSTX = 151

SHFLAG = 152

RVS = 159

SFDX = 166

BLNSW = 167

PNT = 196

QTSW = 205

INSRT = 220

LDTB1 = 224

;; The byte that makes the chip's checksum $F0, its page: the sum of its bytes, adding each carry back in.
CHECKSUM_BYTE = 245

BUF = 512

KEYD = 623

TBUFFR1 = 634

TBUFFR2 = 826

TAB_STOPS = 1006

REPEAT_KEY = 1016

READY = 46079

BRKE = 54392

ERROPR = 55204

;; Inherit: <Editor4:PULS>
PULS = 58434

;; Inherit: <Editor4:KEY>
KEY = 58453

;; The length of a day on the jiffy clock, plus one: when <CQTIMR> reaches it, <UDTIM> sets the clock to zero.
JIFFIES_PER_DAY = 5184001

CHANNL = $10

LINNUM = $11

INDEX = $1F

TXTTAB = $28

VARTAB = $2A

CHRGOT = $76

CQTIMR = $8D

CINV = $90

CBINV = $92

NMINV = $94

CQSTAT = $96

SKIP_COUNT = $99

STKEY = $9B

TAPE_DRIFT = $9C

VERCK = $9D

NDX = $9E

C3PO = $A0

INDX = $A1

INPUT_ROW = $A3

INPUT_COLUMN = $A4

BSOUR = $A5

LEADER_SEEN = $AB

CRSW = $AC

XSAV = $AD

LDTND = $AE

DFLTN = $AF

DFLTO = $B0

PRTY = $B1

DPSW = $B2

WORKA = $B4

WORKB = $B5

BITCI = $B7

PULSE_PHASE = $B9

SYNC_COUNT = $BA

PASSES = $BD

PULSE_ERROR = $BE

SEQUENCE = $BF

PTR1 = $C0

PTR2 = $C1

BLOCK_STATE = $C2

CHECKSUM = $C3

PNTR = $C6

SAL = $C7

EAL = $C9

TAPE_SPEED = $CB

PULSE_WIDTH = $CC

TIMER_ON = $CE

END_SEEN = $CF

BYTE_ERROR = $D0

FNLEN = $D1

LA = $D2

SA = $D3

FA = $D4

LNMX = $D5

TAPE1 = $D6

TBLX = $D8

CHAR_TEMP = $D9

FNADR = $DA

TAPE_BYTE = $DD

FSBLK = $DE

MYCH = $DF

CAS1 = $F9

CAS2 = $FA

STAL = $FB

BAD = $0100

LAT = $0251

FAT = $025B

SAT = $0265

USRCMD = $03FA

BOB = $03FC

TYPERR = $B3ED

FINI = $B4AD

FLOAD = $B60B

STXTPT = $B622

STOP = $B7C6

FRMNUM = $BD84

FRMEVL = $BD98

CHKCOM = $BEF5

SNERR = $BF00

FRESTR = $C7B5

GETBYT = $C8D4

GETADR = $C92D

INIT = $D3B6

CALLE = $D472

RECORD = $D7AF

CATLOG = $D873

DOPEN = $D942

APPEND = $D977

GETDS = $D995

FORMAT = $D9D2

DCLOSE = $DA07

COLECT = $DA65

BACKUP = $DA7E

DCOPY = $DAA7

CONCAT = $DAC7

DSAVE = $DB0D

DLOAD = $DB3A

RENAME = $DB55

DSCRTC = $DB66

OLDCLR = $DBE1

;; Inherit: <Editor4:CINT>
CINT = $E000

;; Inherit: <Editor4:LP2>
LP2 = $E0A7

;; Inherit: <Editor4:LOOP5>
LOOP5 = $E116

;; Inherit: <Editor4:PRT>
PRT = $E202

;; Inherit: <Editor4:PREND>
PREND = $E600

MS1 = $F000

;; The kernal's messages. Each ends at a character with bit 7 set, and <MSG> prints one from its offset here, so a
;; message's offset is its label less this one. Some print in parts: <MS5> and <MS10> end with
;; <MS20>, and an error prints <MS22> or <MS12>, the last letters of another message, before " ERROR".
MSG1 = $F000

MS2 = $F00E

MS3 = $F017

MS4 = $F024

MS5 = $F032

MS20 = $F039

MS6 = $F03D

MS7 = $F041

MS8 = $F04D

MS9 = $F056

MS10 = $F05F

MS22 = $F060

MS11 = $F064

MS21 = $F06D

MS12 = $F06E

MS13 = $F074

MS15 = $F086

MS16 = $F094

MS17 = $F0A3

MS18 = $F0AA

MS19 = $F0AE

MSG30 = $F0B6

MSG31 = $F0C5

;; Commands the device in <FA> to talk, under ATN.
;; In: FA = the device
;; Out: CQSTAT = with <ST_NOT_PRESENT> when no device answered
;; Uses: A
TALK = $F0D2

;; Commands the device in <FA> to listen, under ATN.
;;
;; Like <TALK>, it first sends any byte <CIOUT> holds back, with EOI, so the device listening before gets its
;; last byte marked.
;; Inherit: <TALK> In, Out, Uses
;; Entry: LIST1 = sends the command in A, or'd with FA
LISTN = $F0D5

LIST1 = $F0D7

LISTN_1 = $F0FA

LISTN_2 = $F0FF

;; Sends the byte in <BSOUR> on the IEEE-488 bus with the three-wire handshake.
;;
;; It puts the byte on the data lines (inverted), waits for NRFD to rise, sets DAV, and waits for NDAC to rise
;; while the VIA's timer 1 runs for about 65 milliseconds, or, while <BOB> has bit 7 set, until STOP. With both
;; NRFD and NDAC high at the start, no device is there.
;; In: BSOUR = the byte
;; Out: CQSTAT = with <ST_NOT_PRESENT> or <ST_WRITE_TIMEOUT> on failure
;; Uses: A
ISOUR = $F109

ISOUR_1 = $F11E

ISOUR_2 = $F128

ISOUR_3 = $F12D

ISOUR_4 = $F138

;; Sends a secondary address after <LISTN> or <TALK>, then releases ATN.
;; In: A = the secondary address with its command bits ($60 and up)
;; Inherit: <ISOUR> Out, Uses
SECND = $F143

;; Releases ATN, ending a command on the bus.
;; Uses: A
SCATN = $F148

;; Handles <ISOUR>'s timeout: while <BOB> has bit 7 set, waits again for the device (STOP stops the program),
;; and otherwise ends with the timeout error, <ERRP0>.
ERRS3 = $F151

;; Handles <ACPTR>'s timeout: while <BOB> has bit 7 set, waits again for the device (STOP stops the program),
;; and otherwise ends with the timeout error, <ERRP1>.
ERRS4 = $F15B

;; Ends <ISOUR> with an error: sets <ST_WRITE_TIMEOUT>, then releases DAV and the data lines.
;; Entry: ERRP7 = sets ST_NOT_PRESENT instead
ERRP0 = $F165

ERRP0_1 = $F167

ERRP7 = $F16C

;; Ends <ACPTR> when no byte came in time: sets <ST_READ_TIMEOUT> and stops the handshake.
;; Out: A = a carriage return
ERRP1 = $F170

;; Holds NRFD and NDAC low: the PET, as listener, is not ready for a byte and has not taken one.
;; Out: A = a carriage return
ER001 = $F175

;; Prints one of the kernal's <MSG1> on the screen, whatever the output device.
;; In: Y = the message's offset from MSG1
;; Out: Y = just past it
;; Uses: A
MSG = $F185

;; Sends a secondary address after <TALK>, then turns the bus around so that the device talks and the PET listens.
;; In: A = the secondary address with its command bits
;; Entry: TKATN = only turns the bus around, for a talker without a secondary address
;; Uses: A
TKSA = $F193

TKATN = $F198

;; Sends a byte to the device listening on the IEEE-488 bus.
;;
;; The byte is held back in <BSOUR>, and the one held back before goes out: so <UNLSN> or <LISTN> can send the
;; last byte with EOI.
;; In: A = the byte
;; Keeps: X, Y
CIOUT = $F19E

CIOUT_1 = $F1A6

CIOUT_2 = $F1AB

;; Sends UNTALK under ATN, so the device talking stops.
;;
;; It pulls ATN low at once, before it waits for DAV to send the command.
;; Uses: A
UNTLK = $F1AE

;; Sends any byte <CIOUT> holds back, with EOI, then UNLISTEN under ATN, so the device listening stops.
;; Uses: A
UNLSN = $F1B9

;; Receives a byte from the device talking on the IEEE-488 bus.
;;
;; It sets NRFD, waits for DAV with the VIA's timer 1 as a timeout (or, while <BOB> has bit 7 set, until STOP),
;; takes the byte, and checks EOI.
;; Out: A = the byte, CQSTAT = with <ST_EOI> for the last byte, or <ST_READ_TIMEOUT> and A a carriage return
;; Keeps: X, Y
ACPTR = $F1C0

ACPTR_1 = $F1CD

ACPTR_2 = $F1D2

ACPTR_3 = $F1EE

ACPTR_4 = $F1F9

;; Gets a character from the input device without waiting: GET and GET#.
;;
;; From the keyboard it takes the first key in <KEYD>, or returns 0; from another device it reads a byte as
;; <BASIN> does.
;; Out: A = the character, or 0 for no key
;; Uses: X, Y
GETIN = $F205

;; Reads a character from the input device: INPUT and INPUT#.
;;
;; From the keyboard, the editor (<LOOP5>) waits for a line ended by RETURN and returns it a character at
;; a time, starting where the input began; from the screen, it reads the cursor's line. A tape file gives the
;; next byte of its buffer, with <ST_EOI> when the byte after it is the zero that ends the file; a device on the
;; bus gives the byte it sends, or a carriage return once <CQSTAT> is not zero.
;; Out: A = the character
;; Keeps: X
;; Entry: BN10 = reads from the device in A, not the keyboard
BASIN = $F215

BN10 = $F224

BASIN_1 = $F231

BASIN_2 = $F243

;; Gets the next byte of the current cassette's buffer, reading the next block when it is used up.
;;
;; A new block's first byte is its type, which it skips.
;; In: FA = the cassette
;; Out: A = the byte, zero = set for a zero byte, X = FA, Y = the byte's index
;; Uses: A
JTGET = $F249

JTGET_1 = $F259

JTGET_2 = $F25C

JTGET_3 = $F262

JTGET_4 = $F263

;; Writes a character to the output device: PRINT, PRINT# and CMD.
;;
;; The screen goes through the editor (<PRT>), the bus through <CIOUT>, and a cassette into its buffer,
;; written to tape as a block when full.
;; In: A = the character
;; Keeps: A, X, Y
BSOUT = $F266

BSOUT_1 = $F271

BSOUT_2 = $F277

;; Puts a byte into the current cassette's buffer, writing the full buffer as a block first.
;;
;; Line feeds are dropped. A new block starts with the type <TAPE_DATA>.
;; In: A = the byte, FA = the cassette
;; Keeps: A, X, Y
BO21 = $F278

BO21_1 = $F298

;; Pulls Y, X and A from the stack, as the channel routines pushed them, and returns to the caller's caller.
RSTOR = $F29C

;; Forgets all the open files and restores the default channels.
;; Uses: A
CLALL = $F2A2

;; Restores the default channels, the keyboard for input and the screen for output, unlistening or untalking a
;; device on the bus first.
;; Out: A = 0
CLRCHN = $F2A6

CLRCHN_1 = $F2AF

;; Sets the input channel to the keyboard and the output channel to the screen.
;; Out: A = 0
JX770 = $F2B8

;; Looks up a logical file in the file table.
;; In: A = the logical file
;; Out: zero = set when it is open, X = its index in <LAT>
;; Uses: X
JLTLK = $F2C1

JLTLK_1 = $F2C3

;; Makes the open file at an index the current file.
;; In: X = its index
;; Out: LA, FA, SA = its logical number, device and secondary address
;; Uses: A
JZ100 = $F2CD

JZ100_1 = $F2DC

;; Closes a file: BASIC's CLOSE statement.
;;
;; A tape file being written gets a zero to end it and its last block, and, opened with secondary address 2, an
;; end-of-tape header; a file on the bus gets the CLOSE command. The file leaves the table, the last entry taking
;; its place.
;; Uses: A, X, Y
CLOSE = $F2DD

CLOSE_1 = $F315

CLOSE_2 = $F318

CLOSE_3 = $F334

;; Checks whether STOP is down; if it is, restores the default channels and empties the keyboard buffer.
;; Out: zero = set when STOP is down
;; Uses: A
STOP1 = $F335

STOP1_1 = $F342

;; Checks for STOP and stops the program with BREAK if it is down, through BASIC's <STOP>.
;; Uses: A
STOP_KEY = $F343

;; Prints one of the kernal's <MSG1> in direct mode only.
;; In: Y = the message's offset
;; Uses: A, Y
SPMSG = $F349

;; Tells whether BASIC is in direct mode: whether TXTPTR is in the input buffer, page 2.
;; Out: zero = set in direct mode
;; Uses: A
TXTST = $F351

;; Loads or verifies a program from the device in <FA>, a cassette or a disk, into the memory from <STAL>.
;;
;; A program on the bus is read from its first two bytes, its address, to EOI; one on tape is found by its header,
;; or the first program when there is no name, and read into the memory its header names. A disk that doesn't
;; send the first byte gives the ?FILE NOT FOUND error. The monitor, in BASIC's ROM, calls it directly for its L
;; command.
;; In: FA = the device, VERCK = 0 to load, 1 to verify, FNADR/FNLEN = the name
;; Out: EAL = the end of what was loaded, CQSTAT = the result
LD15 = $F356

LD15_1 = $F35A

LD15_2 = $F35D

LD15_3 = $F36E

LD15_4 = $F38F

LD15_5 = $F3B3

LD15_6 = $F3B5

LD15_7 = $F3BB

LD15_8 = $F3C1

LD15_9 = $F3C6

;; Inherit: <LD15>
;; Finds the program's header on the cassette and starts reading its data block.
LD100 = $F3D4

LD100_1 = $F3DD

LD100_2 = $F3E6

LD100_3 = $F3E9

LD100_4 = $F3EE

;; Loads a program: BASIC's LOAD statement.
;;
;; After waiting for the keys of row 9 to be up (for shifted RUN, which types LOAD), it loads from the device. In
;; direct mode the program's end becomes <VARTAB> and BASIC prints READY. and relinks it; in a program, the program
;; loaded runs from its start, keeping the variables. A failed load gives the ?LOAD ERROR.
;; Entry: LD10 = loads or verifies, by VERCK
LOAD = $F401

LD10 = $F405

LOAD_1 = $F40D

LOAD_2 = $F42E

LOAD_3 = $F443

;; Prints "SEARCHING" and, with a name, "FOR" and the name, in direct mode.
;; Uses: A, Y
LD300 = $F449

;; Prints the file name at <FNADR>.
;; Uses: A, Y
LD105 = $F45C

LD105_1 = $F462

LD105_2 = $F46C

;; Prints "LOADING" or "VERIFYING", by <VERCK>, in direct mode.
;; Uses: A, Y
LD400 = $F46D

LD400_1 = $F475

;; Reads the parameters of LOAD, SAVE and VERIFY from the program text: a name, the device (1 by default) and the
;; secondary address (0).
;; Out: FNADR/FNLEN = the name, FA = the device, SA = the secondary address, CQSTAT = 0
;; Uses: A, X, Y
PARS1 = $F47D

PARS1_1 = $F49E

;; Reads a comma and a byte from the program text, or gives a syntax error.
;; Out: X = the byte
;; Uses: A, Y
PR070 = $F49F

;; Sends a file's name to the device on the bus with the OPEN command for its secondary address.
;;
;; Nothing is sent for a secondary address with bit 7 set or an empty name.
;; In: SA = the secondary address, FNADR/FNLEN = the name
;; Errors: ?DEVICE NOT PRESENT when no device answers
;; Uses: A, Y
;; Entry: OP37 = gives the ?DEVICE NOT PRESENT error
OPENI = $F4A5

OP37 = $F4BB

OPENI_1 = $F4C0

OPENI_2 = $F4C6

OPENI_3 = $F4D0

;; Reads tape headers until one with the name at <FNADR>, or the end of the tape.
;; Out: zero = clear when found, X = its type
;; Uses: A, Y
FAF = $F4D3

FAF_1 = $F4E0

FAF_2 = $F4F4

FAF_3 = $F4F5

;; Verifies a program against memory: BASIC's VERIFY statement.
;;
;; It prints OK when they match, or gives the ?VERIFY ERROR.
VER = $F4F6

VER_1 = $F508

;; Reads the parameters of OPEN and CLOSE from the program text: the logical file, then optionally the device (1),
;; the secondary address (0, or $FF for a device from 3 up) and a name.
;; Out: LA, FA, SA, FNADR/FNLEN = them, CQSTAT = 0
;; Uses: A, X, Y
PARS2 = $F50D

PARS2_1 = $F52E

;; Evaluates a string expression as the file name.
;; Out: FNADR/FNLEN = the string
;; Uses: A, X, Y
PR200 = $F53C

;; Returns from its caller's caller when the statement has ended, so a parameter list may stop early.
;; Uses: A
PR140 = $F54D

PR140_1 = $F554

;; Reads a comma, and gives a syntax error unless more of the statement follows it.
;; Uses: A, Y
PR150 = $F555

;; Gives a syntax error if the statement has ended.
;; Uses: A
PR130 = $F558

PR130_1 = $F55D

;; Opens a file: BASIC's OPEN statement.
;;
;; It adds the file to the table, with $60 added to its secondary address. A tape file to read waits for PLAY and
;; finds its header, by name or the first; one to write waits for PLAY and RECORD and writes a data header; a file
;; on the bus sends its name.
;; Errors: ?TOO MANY FILES, ?FILE OPEN, ?FILE NOT FOUND, ?DEVICE NOT PRESENT
;; Uses: A, X, Y
OPEN = $F560

OPEN_1 = $F598

;; Gives the ?FILE NOT FOUND error.
OP160 = $F5AD

;; Gives a kernal error: forgets all files (<CLALL>, which closes none, so a cassette's buffer is not written and no
;; device is sent CLOSE), prints "?" and the message, and goes on through BASIC's <TYPERR>, which prints " ERROR".
;; In: Y = the message's offset in <MSG1>
ERMSG = $F5AF

;; Finishes <OPEN> for a tape file: finds the first header when reading without a name, and sets the buffer's index,
;; past the end for a file read so the first byte reads a block, or past a <TAPE_DATA> type for a file written.
OP170 = $F5C2

OP170_1 = $F5C9

OP170_2 = $F5D1

OP170_3 = $F5E2

OP170_4 = $F5E4

;; Reads tape blocks until a program header, a data file's header or the end-of-tape header; in direct mode it
;; prints "FOUND" and the name of each header found.
;; Out: zero = set at the end of the tape, X = the type found
;; Keeps: VERCK
;; Uses: A, Y
FAH = $F5E5

FAH_1 = $F5E8

FAH_2 = $F5FB

FAH_3 = $F608

FAH_4 = $F612

FAH_5 = $F614

;; Writes a tape header: the type, <STAL> and <EAL>, and the file name, in a block padded with spaces.
;; In: A = the type, FA = the cassette, FNADR/FNLEN = the name
;; Keeps: STAL, EAL
TAPEH = $F619

TAPEH_1 = $F62E

TAPEH_2 = $F652

TAPEH_3 = $F664

;; Takes the start and end addresses from the header in the cassette's buffer.
;; Out: SAL/EAL = them, STAL = the start
;; Uses: A, X, Y
LDAD2 = $F67B

LDAD2_1 = $F682

;; Points <TAPE1> at the buffer of the cassette in <FA>: <TBUFFR1>, or <TBUFFR2> for cassette 2.
;; Uses: A
ZZZ = $F695

ZZZ_1 = $F6AA

;; Sets the range a tape block reads or writes to the cassette's buffer, once the tape is idle.
;; Out: STAL = the buffer, EAL = its end
;; Uses: A
LDAD1 = $F6AB

;; Calls a machine-language routine: BASIC's SYS statement.
;;
;; It evaluates the address into <LINNUM> and jumps there; the routine returns to BASIC with RTS.
SYS = $F6C3

;; Sets the range a LOAD or SAVE covers to the BASIC program, <TXTTAB> to <VARTAB>.
;; Out: STAL = the start, EAL = the end
;; Uses: A
SV60 = $F6CC

;; Saves the program: BASIC's SAVE statement.
;;
;; On the bus it opens the file with secondary address 1 and sends the start address, then the bytes; on tape it
;; writes a program header and the data block, and, for secondary address 2 or 3, an end-of-tape header.
;; Errors: ?DEVICE NOT PRESENT for the keyboard or the screen
;; Entry: SV5 = saves STAL to EAL to the device in FA, for the monitor
SAVE = $F6DD

SV5 = $F6E3

SAVE_1 = $F6E7

SAVE_2 = $F6EC

SAVE_3 = $F6FD

SAVE_4 = $F717

SAVE_5 = $F72C

;; Sends the CLOSE command for the current file's secondary address to the device on the bus.
;;
;; Nothing is sent for a secondary address with bit 7 set.
;; In: SA = the secondary address
;; Uses: A
CLSE1 = $F72F

;; Inherit: <SAVE>
;; Saves STAL to EAL to a cassette.
SV100 = $F742

SV100_1 = $F755

;; Updates the jiffy clock and reads the STOP key, sixty times a second.
;;
;; The clock counts up in <CQTIMR>, skipping a count every 623 to keep time with the retrace's slightly faster
;; rate, and goes back to zero after a day. Then keyboard row 9, which the scan leaves selected, is read into
;; <STKEY>.
;; Uses: A, X
UDTIM = $F768

UDTIM_1 = $F770

UDTIM_2 = $F77A

UDTIM_3 = $F784

UDTIM_4 = $F786

UDTIM_5 = $F794

UDTIM_6 = $F79B

UDTIM_7 = $F7A1

UDTIM_8 = $F7AB

;; <JIFFIES_PER_DAY>, high byte first, as <CQTIMR> holds the clock.
UD70 = $F7AC

;; Makes an open file the input channel: GET#, INPUT# and the like.
;;
;; A file on the bus is commanded to talk, after BASIC forgets the disk status it last read (<OLDCLR>).
;; In: X = the logical file
;; Errors: ?FILE NOT OPEN, ?NOT INPUT FILE, ?DEVICE NOT PRESENT
;; Keeps: A, X, Y
CHKIN = $F7AF

CHKIN_1 = $F7BE

CHKIN_2 = $F7C0

CHKIN_3 = $F7C3

CHKIN_4 = $F7DA

CHKIN_5 = $F7DF

CHKIN_6 = $F7F0

CHKIN_7 = $F7F3

CHKIN_8 = $F7FA

;; Makes an open file the output channel: PRINT# and CMD.
;;
;; A file on the bus is commanded to listen, after BASIC forgets the disk status it last read (<OLDCLR>).
;; In: X = the logical file
;; Errors: ?FILE NOT OPEN, ?NOT OUTPUT FILE, ?DEVICE NOT PRESENT
;; Keeps: A, X, Y
CHKOUT = $F7FE

CHKOUT_1 = $F818

CHKOUT_2 = $F828

CHKOUT_3 = $F82D

CHKOUT_4 = $F83D

CHKOUT_5 = $F840

CHKOUT_6 = $F847

;; Moves the current cassette's buffer index to the next byte.
;; In: FA = the cassette
;; Out: Y = the index, zero = set when the buffer is full, X = FA
;; Uses: A
JTP20 = $F84B

;; Asks for PLAY on the cassette in <FA> and waits for it, unless it is already down; STOP stops the program.
;; Uses: A, X, Y
CSTE1 = $F857

CSTE1_1 = $F85E

CSTE1_2 = $F86D

;; Reads the keys of the cassette in <FA>.
;; Out: zero = set while PLAY is down
;; Uses: A, X
CS10 = $F87A

CS10_1 = $F883

CS10_2 = $F88B

;; Asks for PLAY and RECORD on the cassette in <FA> and waits for a key, unless one is already down.
;; Uses: A, X, Y
CSTE2 = $F88C

;; Reads the next tape block into the cassette's buffer, and waits for it.
;; Out: CQSTAT = the result
RBLK = $F89A

;; Starts reading a tape block into <STAL> to <EAL>, after PLAY.
;;
;; It enables the cassette's read-line interrupt, CA1 of PIA 1 for cassette 1 or CB1 of the VIA for cassette 2,
;; and starts the motor with <READ> as the interrupt handler.
TRD = $F8A3

TRD_1 = $F8C4

TRD_2 = $F8C7

;; Writes the cassette's buffer to tape as a block.
WBLK = $F8CB

;; Writes <STAL> to <EAL> to tape after a short leader, the length a data block has.
TWRT = $F8CE

;; Starts writing <STAL> to <EAL> to tape, after PLAY and RECORD, and waits until it is written.
;; In: CHECKSUM = the leader's length
TWRT2 = $F8D5

;; Starts the tape: sets the interrupt handler, the two copies, the motor and its interlock, waits a third of a
;; second for the motor's speed, starts the VIA's timer 2, then waits for the handler to finish.
;;
;; The retrace interrupt is off while the tape runs, so this updates the clock itself.
;; In: X = the handler's index in <IRQ_VECTORS>
TAPE = $F8E0

TAPE_1 = $F8FB

TAPE_2 = $F905

TAPE_3 = $F907

TAPE_4 = $F909

TAPE_5 = $F913

TAPE_6 = $F92A

;; Waits until the tape's interrupt handler has finished and <CINV> points at the editor's again; STOP stops the
;; program.
;; Uses: A
TWAIT = $F92B

;; Checks for STOP while the tape runs: if it is down, stops the tape, restores the channels and stops the program.
;; Uses: A
TSTOP = $F935

TSTOP_1 = $F942

;; Starts the VIA's timer 1 to time out after a period scaled by <TAPE_SPEED>, so a missing pulse is noticed.
;; In: X = the period
;; Uses: A, X
STT1 = $F945

STT1_1 = $F95A

STT1_2 = $F961

;; Handles each pulse read from the tape, as the interrupt handler while a block is read.
;;
;; It times the pulse with the VIA's timer 2, sorts it as short, medium or long against <TAPE_SPEED> (which it
;; adjusts as the tape's speed drifts), and pairs the pulses into bits, the bits into bytes, checking parity. A
;; byte marker starts each byte; the VIA's timer 1 runs out in the gap after a block. Each complete byte goes to
;; <RADJ>.
READ = $F976

READ_1 = $F9AE

READ_2 = $F9CD

READ_3 = $F9D0

READ_4 = $F9D8

READ_5 = $F9DC

READ_6 = $F9DE

READ_7 = $F9F1

READ_8 = $FA04

READ_9 = $FA0D

READ_10 = $FA10

READ_11 = $FA1A

READ_12 = $FA1C

READ_13 = $FA33

READ_14 = $FA4C

READ_15 = $FA54

READ_16 = $FA5B

READ_17 = $FA80

READ_18 = $FA8F

READ_19 = $FA99

;; Takes a complete byte read from tape: finds the leader's end and the sync bytes, then stores or compares each
;; data byte, logging the first copy's bad bytes in <BAD> and correcting them from the second, and at the block's
;; end checks the checksum.
RADJ = $FA9C

RADJ_1 = $FAAC

RADJ_2 = $FAC2

RADJ_3 = $FAC6

RADJ_4 = $FAC9

RADJ_5 = $FADF

RADJ_6 = $FAE5

RADJ_7 = $FAF6

RADJ_8 = $FAFC

RADJ_9 = $FB0A

RADJ_10 = $FB12

RADJ_11 = $FB27

RADJ_12 = $FB44

RADJ_13 = $FB6C

RADJ_14 = $FB70

RADJ_15 = $FB77

RADJ_16 = $FB81

RADJ_17 = $FB89

RADJ_18 = $FB8B

RADJ_19 = $FB94

RADJ_20 = $FBA0

RADJ_21 = $FBB8

;; Sets <SAL> to <STAL>, the start of the block.
;; Uses: A
RD300 = $FBBB

;; Adds bits to the I/O status.
;; In: A = the bits
;; Out: A = CQSTAT
UDST = $FBC4

;; Resets the tape's bit state for a new byte: 8 bits to come, parity and error flags clear.
;; Out: A = 0
NEWCH = $FBC9

;; Writes the next pulse of a bit to tape: medium for a 1 in bit 0 of <TAPE_BYTE>, short for a 0.
;; Out: zero = clear after the first half of the pulse
;; Uses: A, X
;; Entry: WRTW = writes a medium pulse, WRT1 = a pulse of the length in A
WRITE = $FBD8

WRTW = $FBDF

WRT1 = $FBE1

;; Writes half of a tape pulse: sets the VIA's timer 2 to its length and toggles the write line.
;; In: A = the length's low byte, X = its high byte
;; Out: zero = set when the write line went low, the end of a pulse
WRTX = $FBE3

;; Marks the end of a block's data, the checksum sent, by setting bit 7 of <SAL>'s high byte.
WRTL3 = $FBF4

;; Writes a tape block's bytes, as the interrupt handler while a block is written.
;;
;; Each byte is a byte marker, a long then a medium pulse, then its eight bits and the parity bit, two pulses each.
;; The bytes are the nine sync bytes, the data from <SAL> to <EAL>, and the checksum. At the block's end
;; <WRNC> goes on to the second copy or stops the tape.
WRTN = $FBF9

WRTN_1 = $FC0F

WRTN_2 = $FC1C

WRTN_3 = $FC35

WRTN_4 = $FC38

;; Picks the next byte to write: a sync byte, the next data byte (adding it to the checksum), or the checksum.
WRTS = $FC42

WRTS_1 = $FC58

WRTS_2 = $FC5C

WRTS_3 = $FC6B

WRTS_4 = $FC7D

WRTS_5 = $FC83

;; Ends a copy of a block: stops the motor after the second, and writes the gap's leader before the next.
WRNC = $FC86

WRNC_1 = $FC8D

;; Writes a leader of short pulses, as the interrupt handler before each copy of a block.
;;
;; It counts pulses down in <PASSES>, a group ending as the count reaches zero, so each group after the first is 256
;; pulses; only <WRNC> seeds a first group of 80, the gap after a copy. Groups go on until <CHECKSUM>, counted down
;; through zero, goes negative; then <WRTN> writes the copy.
WRTZ = $FC99

;; Stops the tape: motors off, the VIA's interrupts off, cassette 1's read interrupt off and the retrace interrupt
;; on, and <CINV> back to the editor's handler.
;; Keeps: interrupt
TNIF = $FCC0

;; Stops the tape after the last copy of a block and leaves the interrupt.
STKY = $FCDB

;; Sets the interrupt handler.
;; In: X = its index in <IRQ_VECTORS>
;; Uses: A
BSIV = $FCE0

;; Stops both cassettes' motors and the retrace interrupt.
;; Uses: A
TNOF = $FCEB

;; Adds <SAL> up to <EAL> into <CHECKSUM> with exclusive or.
;; In: Y = 0
;; Uses: A
VPRTY = $FCF9

VPRTY_1 = $FD05

;; Compares <SAL> with <EAL>.
;; Out: zero = set when equal, carry = set when SAL is at or past EAL
;; Uses: A
WRT62 = $FD0B

WRT62_1 = $FD15

;; Starts the PET at power-up and reset.
;;
;; It sets up the I/O and the screen (<CINT>), the NMI vector to BASIC's <READY>, the BRK vector to the
;; monitor (<BRKE>), the monitor's vector for unknown commands, and the bus's timeouts (<BOB>), then starts BASIC
;; (<INIT>), or the monitor (<CALLE>) when the diagnostic sense line is low. The monitor is in BASIC's ROM.
START = $FD16

START_1 = $FD46

;; Handles NMI through <NMINV>.
NMI = $FD49

;; The interrupt handlers <BSIV> loads into <CINV>, at the indexes <IRQV_LEADER>, <IRQV_WRITE>, <IRQV_NORMAL>
;; and <IRQV_READ> from 8 bytes before this table.
IRQ_VECTORS = $FD54

;; <CHECKSUM_BYTE>, which makes the chip's checksum come out to its page.
CKSUMF = $FD5C

;; Concatenates two disk files: <CONCAT>, BASIC's CONCAT.
CQCONC = $FF93

;; Opens a disk file: <DOPEN>, BASIC's DOPEN.
CQDOPN = $FF96

;; Closes disk files: <DCLOSE>, BASIC's DCLOSE.
CQDCLS = $FF99

;; Positions a relative file: <RECORD>, BASIC's RECORD.
CQRECD = $FF9C

;; Formats a disk: <FORMAT>, BASIC's HEADER.
CQFORM = $FF9F

;; Validates a disk: <COLECT>, BASIC's COLLECT.
CQCOLL = $FFA2

;; Copies a disk: <BACKUP>, BASIC's BACKUP.
CQBACK = $FFA5

;; Copies disk files: <DCOPY>, BASIC's COPY.
CQCOPY = $FFA8

;; Opens a disk file to add to it: <APPEND>, BASIC's APPEND.
CQAPND = $FFAB

;; Saves the program to disk: <DSAVE>, BASIC's DSAVE.
CQDSAV = $FFAE

;; Loads a program from disk: <DLOAD>, BASIC's DLOAD.
CQDLOD = $FFB1

;; Lists a disk's directory: <CATLOG>, BASIC's CATALOG and DIRECTORY.
CQDCAT = $FFB4

;; Renames a disk file: <RENAME>, BASIC's RENAME.
CQRENM = $FFB7

;; Deletes disk files: <DSCRTC>, BASIC's SCRATCH.
CQSCRA = $FFBA

;; Reads the disk status: <GETDS>, for BASIC's DS and DS$.
CQRDDS = $FFBD

;; Opens a file: <OPEN>, BASIC's OPEN.
CQOPEN = $FFC0

;; Closes a file: <CLOSE>, BASIC's CLOSE.
CQCLOS = $FFC3

;; Sets the input channel: <CHKIN>.
CQOIN = $FFC6

;; Sets the output channel: <CHKOUT>.
CQOOUT = $FFC9

;; Restores the default channels: <CLRCHN>.
CQCCHN = $FFCC

;; Reads a character: <BASIN>.
CQINCH = $FFCF

;; Writes a character: <BSOUT>.
OUTCH = $FFD2

;; Loads a program: <LOAD>, BASIC's LOAD.
CQLOAD = $FFD5

;; Saves the program: <SAVE>, BASIC's SAVE.
CQSAVE = $FFD8

;; Verifies a program: <VER>, BASIC's VERIFY.
CQVERF = $FFDB

;; Calls machine language: <SYS>, BASIC's SYS.
CQSYS = $FFDE

;; Checks the STOP key: <STOP_KEY>.
ISCNTC = $FFE1

;; Gets a character without waiting: <GETIN>.
CZGETL = $FFE4

;; Inherit: <CLALL>
CQCALL = $FFE7

;; Updates the jiffy clock: <UDTIM>, which the editor's interrupt handler calls.
JUDTIM = $FFEA

;; The 6502's vectors: NMI through <NMINV>, reset, and IRQ and BRK into the editor.
VECTORS = $FFFA

