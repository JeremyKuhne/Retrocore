; rom: $F000-$FFFF sha256=056d5e84a6e4f2b5b40a4109f49515c2496a4bf99139a9f59abe486ded5cd03d
; data: $F000-$F0B5
; data: $F76D-$F76F
; data: $FD01-$FD10
; data: $FDCF-$FDCF
; data: $FDE0-$FE14
; data: $FFB1-$FFBF
; data: $FFED-$FFFF
;; The names of the PET's kernal of BASIC 2, $F000-$FFFF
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

BUF = 512

KEYD = 623

TBUFFR1 = 634

TBUFFR2 = 826

;; Inherit: <Editor2:PULS>
PULS = 58907

;; Inherit: <Editor2:KEY>
KEY = 58926

;; The length of a day on the jiffy clock, plus one: when <CQTIMR> reaches it, <UDTIM> sets the clock to zero.
JIFFIES_PER_DAY = 5184001

CHANNL = $0E

LINNUM = $11

INDEX = $1F

TXTTAB = $28

VARTAB = $2A

CHRGOT = $76

TXTPTR = $77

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

MEMUSS = $FD

BAD = $0100

MON_PCH = $0200

MON_PCL = $0201

MON_SR = $0202

MON_AC = $0203

MON_XR = $0204

MON_YR = $0205

MON_SP = $0206

MON_INVH = $0207

MON_INVL = $0208

LAT = $0251

FAT = $025B

SAT = $0265

USRCMD = $03FA

TYPERR = $C377

READY = $C389

FINI = $C439

FLOAD = $C590

STXTPT = $C5A7

STOP = $C73F

FRMNUM = $CC8B

FRMEVL = $CC9F

CHKCOM = $CDF8

SNERR = $CE03

FRESTR = $D57D

GETBYT = $D678

GETADR = $D6D2

INIT = $E116

;; Inherit: <Editor2:CINT>
CINT = $E1DE

;; Inherit: <Editor2:LP2>
LP2 = $E285

;; Inherit: <Editor2:LOOP5>
LOOP5 = $E2F4

;; Inherit: <Editor2:PRT>
PRT = $E3D8

;; Inherit: <Editor2:PREND>
PREND = $E6E4

;; Inherit: <Editor2:WROA>
WROA = $E76A

;; Inherit: <Editor2:WROB>
WROB = $E775

;; Inherit: <Editor2:WRTWO>
WRTWO = $E784

;; Inherit: <Editor2:T2T2>
T2T2 = $E797

;; Inherit: <Editor2:RDOA>
RDOA = $E7A7

;; Inherit: <Editor2:RDOB>
RDOB = $E7B6

;; Inherit: <Editor2:RDOC>
RDOC = $E7EB

;; Inherit: <Editor2:ERROPR>
ERROPR = $E7F7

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

;; Commands the device in <FA> to talk, under ATN.
;; In: FA = the device
;; Out: CQSTAT = with <ST_NOT_PRESENT> when no device answered
;; Uses: A
TALK = $F0B6

;; Commands the device in <FA> to listen, under ATN.
;;
;; Like <TALK>, it first sends any byte <CIOUT> holds back, with EOI, so the device listening before gets its
;; last byte marked.
;; Inherit: <TALK> In, Out, Uses
;; Entry: LIST1 = sends the command in A, or'd with FA
LISTN = $F0BA

LIST1 = $F0BC

LISTN_1 = $F0DF

LISTN_2 = $F0E4

;; Sends the byte in <BSOUR> on the IEEE-488 bus with the three-wire handshake.
;;
;; It puts the byte on the data lines (inverted), waits for NRFD to rise, sets DAV, and waits for NDAC to rise
;; while the VIA's timer 1 runs for about 65 milliseconds. With both NRFD and NDAC high at the start, no device is
;; there.
;; In: BSOUR = the byte
;; Out: CQSTAT = with <ST_NOT_PRESENT> or <ST_WRITE_TIMEOUT> on failure
;; Uses: A
ISOUR = $F0EE

ISOUR_1 = $F103

ISOUR_2 = $F112

ISOUR_3 = $F11D

;; Sends a secondary address after <LISTN> or <TALK>, then releases ATN.
;; In: A = the secondary address with its command bits ($60 and up)
;; Inherit: <ISOUR> Out, Uses
SECND = $F128

;; Releases ATN, ending a command on the bus.
;; Uses: A
SCATN = $F12D

;; Ends <ISOUR> with an error: sets <ST_WRITE_TIMEOUT>, then releases DAV and the data lines.
;; Entry: ERRP7 = sets ST_NOT_PRESENT instead
ERRP0 = $F136

ERRP0_1 = $F138

ERRP7 = $F13D

;; Ends <ACPTR> when no byte came in time: sets <ST_READ_TIMEOUT> and stops the handshake.
;; Out: A = a carriage return
ERRP1 = $F141

;; Holds NRFD and NDAC low: the PET, as listener, is not ready for a byte and has not taken one.
;; Out: A = a carriage return
ER001 = $F146

;; Prints one of the kernal's <MSG1> on the screen, whatever the output device.
;; In: Y = the message's offset from MSG1
;; Out: Y = just past it
;; Uses: A
MSG = $F156

;; Sends a secondary address after <TALK>, then turns the bus around so that the device talks and the PET listens.
;; In: A = the secondary address with its command bits
;; Entry: TKATN = only turns the bus around, for a talker without a secondary address
;; Uses: A
TKSA = $F164

TKATN = $F169

;; Sends a byte to the device listening on the IEEE-488 bus.
;;
;; The byte is held back in <BSOUR>, and the one held back before goes out: so <UNLSN> or <LISTN> can send the
;; last byte with EOI.
;; In: A = the byte
;; Keeps: X, Y
CIOUT = $F16F

CIOUT_1 = $F177

CIOUT_2 = $F17C

;; Sends UNTALK under ATN, so the device talking stops.
;; Uses: A
UNTLK = $F17F

;; Sends any byte <CIOUT> holds back, with EOI, then UNLISTEN under ATN, so the device listening stops.
;; Uses: A
UNLSN = $F183

UNLSN_1 = $F185

;; Receives a byte from the device talking on the IEEE-488 bus.
;;
;; It sets NRFD, waits for DAV with the VIA's timer 1 as a timeout, takes the byte, and checks EOI.
;; Out: A = the byte, CQSTAT = with <ST_EOI> for the last byte, or <ST_READ_TIMEOUT> and A a carriage return
;; Keeps: X, Y
ACPTR = $F18C

ACPTR_1 = $F19E

ACPTR_2 = $F1BA

ACPTR_3 = $F1C5

;; Gets a character from the input device without waiting: GET and GET#.
;;
;; From the keyboard it takes the first key in <KEYD>, or returns 0; from another device it reads a byte as
;; <BASIN> does.
;; Out: A = the character, or 0 for no key
;; Uses: X, Y
GETIN = $F1D1

;; Reads a character from the input device: INPUT and INPUT#.
;;
;; From the keyboard, the editor (<LOOP5>) waits for a line ended by RETURN and returns it a character at
;; a time, starting where the input began; from the screen, it reads the cursor's line. A tape file gives the
;; next byte of its buffer, with <ST_EOI> when the byte after it is the zero that ends the file; a device on the
;; bus gives the byte it sends, or a carriage return once <CQSTAT> is not zero.
;; Out: A = the character
;; Keeps: X
;; Entry: BN10 = reads from the device in A, not the keyboard
BASIN = $F1E1

BN10 = $F1F0

BASIN_1 = $F1FD

BASIN_2 = $F20F

;; Gets the next byte of the current cassette's buffer, reading the next block when it is used up.
;;
;; A new block's first byte is its type, which it skips.
;; In: FA = the cassette
;; Out: A = the byte, zero = set for a zero byte, X = FA, Y = the byte's index
;; Uses: A
JTGET = $F215

JTGET_1 = $F225

JTGET_2 = $F228

JTGET_3 = $F22E

JTGET_4 = $F22F

;; Writes a character to the output device: PRINT, PRINT# and CMD.
;;
;; The screen goes through the editor (<PRT>), the bus through <CIOUT>, and a cassette into its buffer,
;; written to tape as a block when full.
;; In: A = the character
;; Keeps: A, X, Y
BSOUT = $F232

BSOUT_1 = $F23D

BSOUT_2 = $F243

;; Puts a byte into the current cassette's buffer, writing the full buffer as a block first.
;;
;; Line feeds are dropped. A new block starts with the type <TAPE_DATA>.
;; In: A = the byte, FA = the cassette
;; Keeps: A, X, Y
BO21 = $F244

BO21_1 = $F264

;; Pulls Y, X and A from the stack, as the channel routines pushed them, and returns to the caller's caller.
RSTOR = $F268

;; Forgets all the open files and restores the default channels.
;; Uses: A
CLALL = $F26E

;; Restores the default channels, the keyboard for input and the screen for output, unlistening or untalking a
;; device on the bus first.
;; Out: A = 0
CLRCHN = $F272

CLRCHN_1 = $F27B

;; Sets the input channel to the keyboard and the output channel to the screen.
;; Out: A = 0
JX770 = $F284

;; Looks up a logical file in the file table.
;; In: A = the logical file
;; Out: zero = set when it is open, X = its index in <LAT>
;; Uses: X
JLTLK = $F28D

JLTLK_1 = $F28F

;; Makes the open file at an index the current file.
;; In: X = its index
;; Out: LA, FA, SA = its logical number, device and secondary address
;; Uses: A
JZ100 = $F299

JZ100_1 = $F2A8

;; Closes a file: BASIC's CLOSE statement.
;;
;; A tape file being written gets a zero to end it and its last block, and, opened with secondary address 2, an
;; end-of-tape header; a file on the bus gets the CLOSE command. The file leaves the table, the last entry taking
;; its place.
;; Uses: A, X, Y
CLOSE = $F2A9

CLOSE_1 = $F2E1

CLOSE_2 = $F2E4

CLOSE_3 = $F300

;; Checks whether STOP is down; if it is, restores the default channels and empties the keyboard buffer.
;; Out: zero = set when STOP is down
;; Uses: A
STOP1 = $F301

STOP1_1 = $F30E

;; Checks for STOP and stops the program with BREAK if it is down, through BASIC's <STOP>.
;; Uses: A
STOP_KEY = $F30F

;; Prints one of the kernal's <MSG1> in direct mode only.
;; In: Y = the message's offset
;; Uses: A, Y
SPMSG = $F315

;; Tells whether BASIC is in direct mode: whether TXTPTR is in the input buffer, page 2.
;; Out: zero = set in direct mode
;; Uses: A
TXTST = $F31D

;; Loads or verifies a program from the device in <FA>, a cassette or a disk, into the memory from <STAL>.
;;
;; A program on the bus is read from its first two bytes, its address, to EOI; one on tape is found by its header,
;; or the first program when there is no name, and read into the memory its header names.
;; In: FA = the device, VERCK = 0 to load, 1 to verify, FNADR/FNLEN = the name
;; Out: EAL = the end of what was loaded, CQSTAT = the result
LD15 = $F322

LD15_1 = $F326

LD15_2 = $F329

LD15_3 = $F33A

LD15_4 = $F355

LD15_5 = $F378

LD15_6 = $F37A

LD15_7 = $F380

;; Inherit: <LD15>
;; Finds the program's header on the cassette and starts reading its data block.
LD100 = $F395

LD100_1 = $F39E

LD100_2 = $F3A7

LD100_3 = $F3AA

LD100_4 = $F3AF

;; Loads a program: BASIC's LOAD statement.
;;
;; After waiting for the keys of row 9 to be up (for shifted RUN, which types LOAD), it loads from the device. In
;; direct mode the program's end becomes <VARTAB> and BASIC prints READY. and relinks it; in a program, the program
;; loaded runs from its start, keeping the variables. A failed load gives the ?LOAD ERROR.
;; Entry: LD10 = loads or verifies, by VERCK
LOAD = $F3C2

LD10 = $F3C6

LOAD_1 = $F3CE

LOAD_2 = $F3EF

LOAD_3 = $F404

;; Prints "SEARCHING" and, with a name, "FOR" and the name, in direct mode.
;; Uses: A, Y
LD300 = $F40A

;; Prints the file name at <FNADR>.
;; Uses: A, Y
LD105 = $F41D

LD105_1 = $F423

LD105_2 = $F42D

;; Prints "LOADING" or "VERIFYING", by <VERCK>, in direct mode.
;; Uses: A, Y
LD400 = $F42E

LD400_1 = $F436

;; Reads the parameters of LOAD, SAVE and VERIFY from the program text: a name, the device (1 by default) and the
;; secondary address (0).
;; Out: FNADR/FNLEN = the name, FA = the device, SA = the secondary address, CQSTAT = 0
;; Uses: A, X, Y
PARS1 = $F43E

PARS1_1 = $F45F

;; Reads a comma and a byte from the program text, or gives a syntax error.
;; Out: X = the byte
;; Uses: A, Y
PR070 = $F460

;; Sends a file's name to the device on the bus with the OPEN command for its secondary address.
;;
;; Nothing is sent for a secondary address with bit 7 set or an empty name.
;; In: SA = the secondary address, FNADR/FNLEN = the name
;; Errors: ?DEVICE NOT PRESENT when no device answers
;; Uses: A, Y
;; Entry: OP37 = gives the ?DEVICE NOT PRESENT error
OPENI = $F466

OP37 = $F47C

OPENI_1 = $F481

OPENI_2 = $F487

OPENI_3 = $F491

;; Reads tape headers until one with the name at <FNADR>, or the end of the tape.
;; Out: zero = clear when found, X = its type
;; Uses: A, Y
FAF = $F494

FAF_1 = $F4A1

FAF_2 = $F4B5

FAF_3 = $F4B6

;; Verifies a program against memory: BASIC's VERIFY statement.
;;
;; It prints OK when they match, or gives the ?VERIFY ERROR.
VER = $F4B7

VER_1 = $F4C9

;; Reads the parameters of OPEN and CLOSE from the program text: the logical file, then optionally the device (1),
;; the secondary address (0, or $FF for a device from 3 up) and a name.
;; Out: LA, FA, SA, FNADR/FNLEN = them, CQSTAT = 0
;; Uses: A, X, Y
PARS2 = $F4CE

PARS2_1 = $F4EF

;; Evaluates a string expression as the file name.
;; Out: FNADR/FNLEN = the string
;; Uses: A, X, Y
PR200 = $F4FD

;; Returns from its caller's caller when the statement has ended, so a parameter list may stop early.
;; Uses: A
PR140 = $F50E

PR140_1 = $F515

;; Reads a comma, and gives a syntax error unless more of the statement follows it.
;; Uses: A, Y
PR150 = $F516

;; Gives a syntax error if the statement has ended.
;; Uses: A
PR130 = $F519

PR130_1 = $F51E

;; Opens a file: BASIC's OPEN statement.
;;
;; It adds the file to the table, with $60 added to its secondary address. A tape file to read waits for PLAY and
;; finds its header, by name or the first; one to write waits for PLAY and RECORD and writes a data header; a file
;; on the bus sends its name.
;; Errors: ?TOO MANY FILES, ?FILE OPEN, ?FILE NOT FOUND, ?DEVICE NOT PRESENT
;; Uses: A, X, Y
OPEN = $F521

OPEN_1 = $F559

;; Gives the ?FILE NOT FOUND error.
OP160 = $F56E

;; Gives a kernal error: forgets all files (<CLALL>, which closes none, so a cassette's buffer is not written and no
;; device is sent CLOSE), prints "?" and the message, and goes on through BASIC's <TYPERR>, which prints " ERROR".
;; In: Y = the message's offset in <MSG1>
ERMSG = $F570

;; Finishes <OPEN> for a tape file: finds the first header when reading without a name, and sets the buffer's index,
;; past the end for a file read so the first byte reads a block, or past a <TAPE_DATA> type for a file written.
OP170 = $F583

OP170_1 = $F58A

OP170_2 = $F592

OP170_3 = $F5A3

OP170_4 = $F5A5

;; Reads tape blocks until a program header, a data file's header or the end-of-tape header; in direct mode it
;; prints "FOUND" and the name of each header found.
;; Out: zero = set at the end of the tape, X = the type found
;; Keeps: VERCK
;; Uses: A, Y
FAH = $F5A6

FAH_1 = $F5A9

FAH_2 = $F5BC

FAH_3 = $F5C9

FAH_4 = $F5D3

FAH_5 = $F5D5

;; Writes a tape header: the type, <STAL> and <EAL>, and the file name, in a block padded with spaces.
;; In: A = the type, FA = the cassette, FNADR/FNLEN = the name
;; Keeps: STAL, EAL
TAPEH = $F5DA

TAPEH_1 = $F5EF

TAPEH_2 = $F613

TAPEH_3 = $F625

;; Takes the start and end addresses from the header in the cassette's buffer.
;; Out: SAL/EAL = them, STAL = the start
;; Uses: A, X, Y
LDAD2 = $F63C

LDAD2_1 = $F643

;; Points <TAPE1> at the buffer of the cassette in <FA>: <TBUFFR1>, or <TBUFFR2> for cassette 2.
;; Uses: A
ZZZ = $F656

ZZZ_1 = $F66B

;; Sets the range a tape block reads or writes to the cassette's buffer, once the tape is idle.
;; Out: STAL = the buffer, EAL = its end
;; Uses: A
LDAD1 = $F66C

;; Calls a machine-language routine: BASIC's SYS statement.
;;
;; It evaluates the address into <LINNUM> and jumps there; the routine returns to BASIC with RTS.
SYS = $F684

;; Sets the range a LOAD or SAVE covers to the BASIC program, <TXTTAB> to <VARTAB>.
;; Out: STAL = the start, EAL = the end
;; Uses: A
SV60 = $F68D

;; Saves the program: BASIC's SAVE statement.
;;
;; On the bus it opens the file with secondary address 1 and sends the start address, then the bytes; on tape it
;; writes a program header and the data block, and, for secondary address 2 or 3, an end-of-tape header.
;; Errors: ?DEVICE NOT PRESENT for the keyboard or the screen
;; Entry: SV5 = saves STAL to EAL to the device in FA, for the monitor
SAVE = $F69E

SV5 = $F6A4

SAVE_1 = $F6A8

SAVE_2 = $F6AD

SAVE_3 = $F6BE

SAVE_4 = $F6D8

SAVE_5 = $F6ED

;; Sends the CLOSE command for the current file's secondary address to the device on the bus.
;;
;; Nothing is sent for a secondary address with bit 7 set.
;; In: SA = the secondary address
;; Uses: A
CLSE1 = $F6F0

;; Inherit: <SAVE>
;; Saves STAL to EAL to a cassette.
SV100 = $F703

SV100_1 = $F716

;; Updates the jiffy clock and reads the STOP key, sixty times a second.
;;
;; The clock counts up in <CQTIMR>, skipping a count every 623 to keep time with the retrace's slightly faster
;; rate, and goes back to zero after a day. Then keyboard row 9, which the scan leaves selected, is read into
;; <STKEY>.
;; Uses: A, X
UDTIM = $F729

UDTIM_1 = $F731

UDTIM_2 = $F73B

UDTIM_3 = $F745

UDTIM_4 = $F747

UDTIM_5 = $F755

UDTIM_6 = $F75C

UDTIM_7 = $F762

UDTIM_8 = $F76C

;; <JIFFIES_PER_DAY>, high byte first, as <CQTIMR> holds the clock.
UD70 = $F76D

;; Makes an open file the input channel: GET#, INPUT# and the like.
;;
;; A file on the bus is commanded to talk.
;; In: X = the logical file
;; Errors: ?FILE NOT OPEN, ?NOT INPUT FILE, ?DEVICE NOT PRESENT
;; Keeps: A, X, Y
CHKIN = $F770

CHKIN_1 = $F77F

CHKIN_2 = $F781

CHKIN_3 = $F784

CHKIN_4 = $F79B

CHKIN_5 = $F7A0

CHKIN_6 = $F7AE

CHKIN_7 = $F7B1

CHKIN_8 = $F7B8

;; Makes an open file the output channel: PRINT# and CMD.
;;
;; A file on the bus is commanded to listen.
;; In: X = the logical file
;; Errors: ?FILE NOT OPEN, ?NOT OUTPUT FILE, ?DEVICE NOT PRESENT
;; Keeps: A, X, Y
CHKOUT = $F7BC

CHKOUT_1 = $F7D6

CHKOUT_2 = $F7E6

CHKOUT_3 = $F7EB

CHKOUT_4 = $F7F8

CHKOUT_5 = $F7FB

CHKOUT_6 = $F802

;; Moves the current cassette's buffer index to the next byte.
;; In: FA = the cassette
;; Out: Y = the index, zero = set when the buffer is full, X = FA
;; Uses: A
JTP20 = $F806

;; Asks for PLAY on the cassette in <FA> and waits for it, unless it is already down; STOP stops the program.
;; Uses: A, X, Y
CSTE1 = $F812

CSTE1_1 = $F819

CSTE1_2 = $F828

;; Reads the keys of the cassette in <FA>.
;; Out: zero = set while PLAY is down
;; Uses: A, X
CS10 = $F835

CS10_1 = $F83E

CS10_2 = $F846

;; Asks for PLAY and RECORD on the cassette in <FA> and waits for a key, unless one is already down.
;; Uses: A, X, Y
CSTE2 = $F847

;; Reads the next tape block into the cassette's buffer, and waits for it.
;; Out: CQSTAT = the result
RBLK = $F855

;; Starts reading a tape block into <STAL> to <EAL>, after PLAY.
;;
;; It enables the cassette's read-line interrupt, CA1 of PIA 1 for cassette 1 or CB1 of the VIA for cassette 2,
;; and starts the motor with <READ> as the interrupt handler.
TRD = $F85E

TRD_1 = $F87F

TRD_2 = $F882

;; Writes the cassette's buffer to tape as a block.
WBLK = $F886

;; Writes <STAL> to <EAL> to tape after a short leader, the length a data block has.
TWRT = $F889

;; Starts writing <STAL> to <EAL> to tape, after PLAY and RECORD, and waits until it is written.
;; In: CHECKSUM = the leader's length
TWRT2 = $F890

;; Starts the tape: sets the interrupt handler, the two copies, the motor and its interlock, waits a third of a
;; second for the motor's speed, starts the VIA's timer 2, then waits for the handler to finish.
;;
;; The retrace interrupt is off while the tape runs, so this updates the clock itself.
;; In: X = the handler's index in <IRQ_VECTORS>
TAPE = $F89B

TAPE_1 = $F8B6

TAPE_2 = $F8C0

TAPE_3 = $F8C2

TAPE_4 = $F8C4

TAPE_5 = $F8CE

TAPE_6 = $F8E5

;; Waits until the tape's interrupt handler has finished and <CINV> points at the editor's again; STOP stops the
;; program.
;; Uses: A
TWAIT = $F8E6

;; Checks for STOP while the tape runs: if it is down, stops the tape, restores the channels and stops the program.
;; Uses: A
TSTOP = $F8F0

TSTOP_1 = $F8FD

;; Starts the VIA's timer 1 to time out after a period scaled by <TAPE_SPEED>, so a missing pulse is noticed.
;; In: X = the period
;; Uses: A, X
STT1 = $F900

STT1_1 = $F915

STT1_2 = $F91C

;; Handles each pulse read from the tape, as the interrupt handler while a block is read.
;;
;; It times the pulse with the VIA's timer 2, sorts it as short, medium or long against <TAPE_SPEED> (which it
;; adjusts as the tape's speed drifts), and pairs the pulses into bits, the bits into bytes, checking parity. A
;; byte marker starts each byte; the VIA's timer 1 runs out in the gap after a block. Each complete byte goes to
;; <RADJ>.
READ = $F931

READ_1 = $F969

READ_2 = $F988

READ_3 = $F98B

READ_4 = $F993

READ_5 = $F997

READ_6 = $F999

READ_7 = $F9AC

READ_8 = $F9BF

READ_9 = $F9C8

READ_10 = $F9CB

READ_11 = $F9D5

READ_12 = $F9D7

READ_13 = $F9EE

READ_14 = $FA07

READ_15 = $FA0F

READ_16 = $FA16

READ_17 = $FA3B

READ_18 = $FA4A

READ_19 = $FA54

;; Takes a complete byte read from tape: finds the leader's end and the sync bytes, then stores or compares each
;; data byte, logging the first copy's bad bytes in <BAD> and correcting them from the second, and at the block's
;; end checks the checksum.
RADJ = $FA57

RADJ_1 = $FA67

RADJ_2 = $FA7D

RADJ_3 = $FA81

RADJ_4 = $FA84

RADJ_5 = $FA9A

RADJ_6 = $FAA0

RADJ_7 = $FAB1

RADJ_8 = $FAB7

RADJ_9 = $FAC5

RADJ_10 = $FACD

RADJ_11 = $FAE2

RADJ_12 = $FAFF

RADJ_13 = $FB27

RADJ_14 = $FB2B

RADJ_15 = $FB32

RADJ_16 = $FB3C

RADJ_17 = $FB44

RADJ_18 = $FB46

RADJ_19 = $FB4F

RADJ_20 = $FB5B

RADJ_21 = $FB73

;; Sets <SAL> to <STAL>, the start of the block.
;; Uses: A
RD300 = $FB76

;; Adds bits to the I/O status.
;; In: A = the bits
;; Out: A = CQSTAT
UDST = $FB7F

;; Resets the tape's bit state for a new byte: 8 bits to come, parity and error flags clear.
;; Out: A = 0
NEWCH = $FB84

;; Writes the next pulse of a bit to tape: medium for a 1 in bit 0 of <TAPE_BYTE>, short for a 0.
;; Out: zero = clear after the first half of the pulse
;; Uses: A, X
;; Entry: WRTW = writes a medium pulse, WRT1 = a pulse of the length in A
WRITE = $FB93

WRTW = $FB9A

WRT1 = $FB9C

;; Writes half of a tape pulse: sets the VIA's timer 2 to its length and toggles the write line.
;; In: A = the length's low byte, X = its high byte
;; Out: zero = set when the write line went low, the end of a pulse
WRTX = $FB9E

;; Marks the end of a block's data, the checksum sent, by setting bit 7 of <SAL>'s high byte.
WRTL3 = $FBAF

;; Writes a tape block's bytes, as the interrupt handler while a block is written.
;;
;; Each byte is a byte marker, a long then a medium pulse, then its eight bits and the parity bit, two pulses each.
;; The bytes are the nine sync bytes, the data from <SAL> to <EAL>, and the checksum. At the block's end
;; <WRNC> goes on to the second copy or stops the tape.
WRTN = $FBB4

WRTN_1 = $FBCA

WRTN_2 = $FBD7

WRTN_3 = $FBF0

WRTN_4 = $FBF3

;; Picks the next byte to write: a sync byte, the next data byte (adding it to the checksum), or the checksum.
WRTS = $FBFD

WRTS_1 = $FC13

WRTS_2 = $FC17

WRTS_3 = $FC26

WRTS_4 = $FC38

WRTS_5 = $FC3E

;; Ends a copy of a block: stops the motor after the second, and writes the gap's leader before the next.
WRNC = $FC41

WRNC_1 = $FC48

;; Writes a leader of short pulses, as the interrupt handler before each copy of a block.
;;
;; It counts pulses down in <PASSES>, a group ending as the count reaches zero, so each group after the first is 256
;; pulses; only <WRNC> seeds a first group of 80, the gap after a copy. Groups go on until <CHECKSUM>, counted down
;; through zero, goes negative; then <WRTN> writes the copy. A header's first leader is 27,136 pulses, about 9.5
;; seconds, and a data block's 5,376.
WRTZ = $FC54

;; Stops the tape: motors off, the VIA's interrupts off, cassette 1's read interrupt off and the retrace interrupt
;; on, and <CINV> back to the editor's handler.
;; Keeps: interrupt
TNIF = $FC7B

;; Stops the tape after the last copy of a block and leaves the interrupt.
STKY = $FC96

;; Sets the interrupt handler.
;; In: X = its index in <IRQ_VECTORS>
;; Uses: A
BSIV = $FC9B

;; Stops both cassettes' motors and the retrace interrupt.
;; Uses: A
TNOF = $FCA6

;; Adds <SAL> up to <EAL> into <CHECKSUM> with exclusive or.
;; In: Y = 0
;; Uses: A
VPRTY = $FCB4

VPRTY_1 = $FCC0

;; Compares <SAL> with <EAL>.
;; Out: zero = set when equal, carry = set when SAL is at or past EAL
;; Uses: A
WRT62 = $FCC6

WRT62_1 = $FCD0

;; Starts the PET at power-up and reset.
;;
;; It sets up the I/O and the screen (<CINT>), the NMI vector to BASIC's <READY>, the BRK vector to the
;; monitor, and the monitor's vector for unknown commands, then starts BASIC (<INIT>), or the monitor when the
;; diagnostic sense line is low.
START = $FCD1

START_1 = $FCFB

;; Handles NMI through <NMINV>.
NMI = $FCFE

;; The interrupt handlers <BSIV> loads into <CINV>, at the indexes <IRQV_LEADER>, <IRQV_WRITE>, <IRQV_NORMAL>
;; and <IRQV_READ> from 8 bytes before this table.
IRQ_VECTORS = $FD09

;; Enters the monitor at reset, showing "C*" and the registers.
CALLE = $FD11

;; Enters the monitor from BRK, showing "B*" and the registers.
;;
;; It saves the registers the interrupt pushed, the program counter less one (after BRK, the address of its
;; padding byte), <CINV> and the stack pointer, from <MON_PCH> up.
;; Entry: B3 = saves from the program counter on
BRKE = $FD17

B3 = $FD2D

;; Inherit: <STRT>
;; With zero clear, runs the command in A instead of prompting.
MON_RESUME = $FD54

;; Prompts for and runs monitor commands: prints "." on a new line, skips dots and spaces, and runs the command
;; letter typed; one it doesn't know goes through <USRCMD>.
;;
;; It stores 2 in the low byte of BASIC's <TXTPTR>.
;; Entry: S0 = runs the command in A
STRT = $FD56

STRT_1 = $FD65

S0 = $FD70

STRT_2 = $FD72

STRT_3 = $FD82

;; Makes <STAL> the program counter G and the registers return to.
;; Uses: A
PUTP = $FD88

;; Shows bytes from <STAL>, each after a space.
;; In: A = the count
;; Out: STAL = past them
;; Uses: A, X, Y
DM = $FD93

DM_1 = $FD97

;; Reads a hexadecimal byte typed and stores it at <STAL>, which then moves on; two spaces leave the byte as it is.
;; Errors: ? when the byte doesn't read back as stored
;; Uses: A, X
BYTE = $FDA7

BYTE_1 = $FDB9

;; Points <STAL> at the saved registers, <MON_SR> on, and returns their count.
;; Out: A = 5
SETR = $FDBF

;; Prints two spaces.
;; Uses: A
SPAC2 = $FDCA

;; Prints a space.
;; Uses: A
SPACE = $FDCD

;; Prints a carriage return.
;; Uses: A
CRLF = $FDD0

;; Moves <STAL> to the next address, setting <FSBLK> when it wraps past $FFFF.
INCTMP = $FDD5

INCTMP_1 = $FDDF

;; The monitor's command letters, searched from the end: : alters memory, ; the registers, R shows the registers,
;; M memory, G runs a program, X returns to BASIC, and L and S load and save.
CMDS = $FDE0

;; The high bytes of each command's routine less one, for an RTS to jump to.
ADRH = $FDE8

;; The low bytes of each command's routine less one.
ADRL = $FDF0

;; The heading <DSPLYR> prints over the registers.
REGK = $FDF8

;; Starts a line the monitor can read back: a carriage return, ".", the command letter and two spaces.
;; In: Y = the letter
;; Uses: A, X
ALTRIT = $FE15

MON_HEADER_END = $FE15

;; Shows the registers: the R command, and what BRK shows.
DSPLYR = $FE23

DSPLYR_1 = $FE25

;; Shows memory, eight bytes a line from the first address typed to the second: the M command.
;;
;; Each line starts with ".:" so that changes typed over it and RETURN store them. STOP ends it.
DSPLYM = $FE58

DSPLYM_1 = $FE6E

;; Ends a command, returning to the prompt.
BEQS1 = $FE91

;; Ends a command that couldn't be read, printing "?".
ERRS1 = $FE94

;; Changes the saved registers from a line the R command showed: the ; command.
ALTR = $FE97

ALTR_1 = $FEA2

ALTR_2 = $FEB4

;; Stores eight bytes typed at the address typed: the : command, a line the M command showed.
ALTM = $FEB9

ALTM_1 = $FEC3

ALTM_2 = $FEC5

;; Runs a program, from the address typed or the saved program counter, with the saved registers: the G command.
GO = $FECF

GO_1 = $FEE2

;; Returns to BASIC: the X command.
EXIT = $FF07

;; Ends an L or S command that couldn't be read, printing "?".
ERRL = $FF0E

;; Loads or saves memory: the L and S commands.
;;
;; L "NAME",D loads from device D (1 by default) to the program's own address; S "NAME",D,START,END saves START up
;; to END. The name may be left out for L.
LD = $FF11

LD_1 = $FF22

LD_2 = $FF2F

LD_3 = $FF31

LD_4 = $FF43

LD_5 = $FF47

LD_6 = $FF4B

LD_7 = $FF57

LD_8 = $FF5C

LD_9 = $FF65

LD_10 = $FF6C

LD_11 = $FF7D

LD_12 = $FF8A

LD_13 = $FF9A

LD_14 = $FFA3

;; Commodore's mark, which nothing reads.
SIGNATURE = $FFB1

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

