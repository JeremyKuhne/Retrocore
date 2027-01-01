; rom: $F000-$FFFF sha256=397b8ca539372d6e731ebd426077976c00e714cd140dc00e66b6af7e0fc0b3de
; data: $F000-$F0B5
; data: $F304-$F306
; data: $F788-$F78A
; data: $FD28-$FD37
; data: $FD7B-$FD7B
; data: $FFB2-$FFBF
; data: $FFFB-$FFFF
; location: PIA1_CRA, PIA1_CRB, PIA1_PA, PIA1_PB
; location: PIA2_CRA, PIA2_CRB, PIA2_PA, PIA2_PB
; location: VIA_DDRA, VIA_IER, VIA_IFR, VIA_ORA
; location: VIA_ORANH, VIA_ORB, VIA_T1CH, VIA_T1CL
; location: VIA_T2CH, VIA_T2CL
;; The names of the PET's kernal of BASIC 1, $F000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../PetEquates.asm"

;; the test's check of the retrace's rate, <BSYI1>
IRQ_TIMETEST = 0

;; a program's header, which <Kernal1:LOAD> and <Kernal1:VER> look for
TAPE_PROGRAM = 1

;; a block of a data file
TAPE_DATA = 2

;; The first byte of BASIC's input buffer, 80 bytes in page zero at $0A-$59.
;;
;; The two bytes before it at <BUF>-4 and <BUF>-3 must not be zero, so that BASIC's line linking stops there; the
;; kernal's reset (<Editor1:CINT>) sets them to $7F.
BUF = 10

;; the tape read, <READ>
IRQ_READ = 14

;; The first of BASIC's page-zero flags, the delimiter its string scanner looks for. BASIC's other page-zero
;; variables are at their places in Microsoft's 6502 BASIC plus $52 from here on.
CHARAC = 90

;; Gets BASIC's next character: increments <TXTPTR> and falls into <CHRGOT>. <INIT> copies it to page zero.
;;
;; Out: A = the character, carry = clear for a digit, zero = set at the end of a statement (a colon or zero byte)
CHRGET = 194

;; BASIC's text pointer: the operand of the LDA in <CHRGOT>.
;;
;; In direct mode it points into <BUF> in page zero, so its high byte, <TXTPTR>+1, is zero; the kernal tests that to
;; print its messages only in direct mode.
TXTPTR = 201

;; Quote mode: bit 0 set while the cursor is inside quotes, so that cursor keys print as reversed characters.
QTSW = 234

;; The number of characters still to insert: set by INST, and while it is nonzero, control characters print
;; reversed instead of acting.
INSRT = 251

;; The 6502's stack page. The interrupt entry reads the stacked status at <STACK>+4,x to tell BRK from IRQ.
STACK = 256

;; The key down at the last scan, as its 1-80 number in <Editor1:CHAR>, or $FF for none: a key is entered only
;; when it changes.
LSTX = 515

;; Bit 0 set while a SHIFT key is down, during a keyboard scan.
SHFLAG = 516

;; Nonzero while reverse is on: characters print with bit 7 set.
RVS = 526

;; The keyboard buffer: 10 keys, the oldest first.
KEYD = 527

;; The BRK vector: the interrupt entry jumps through it for a BRK instruction. BASIC 1 does not set it.
CBINV = 539

;; The key found down by the current scan, as its 1-80 number, or $FF.
SFDX = 547

;; Zero while the cursor blinks: <Editor1:LOOP5> sets it to the number of keys waiting.
BLNSW = 548

;; The screen line link table: 25 bytes, one for each row, holding the high byte of the row's address in video RAM,
;; with bit 7 set when the row starts a logical line and clear when it continues the row above.
LDTB1 = 553

;; Cassette 1's buffer: 192 bytes, holding a header or a block of a data file.
TBUFFR1 = 634

;; Cassette 2's buffer: 192 bytes, as <TBUFFR1> is for cassette 1.
TBUFFR2 = 826

;; Where the NMI vector points: an instruction in BASIC's character output. Nothing on the PET 2001 drives NMI.
NMIENT = 51808

;; Inherit: <Editor1:PULS>
PULS = 58987

;; Inherit: <Editor1:KEY>
KEY = 59013

;; the factory test's pointer into the RAM it checks, over BASIC's page zero
DIAG_PTR = $00

;; the factory test's pattern, exclusive-ORed into each byte it writes
DIAG_PATTERN = $02

;; BASIC's line number, or an address: <Kernal1:SYS> jumps through it.
;;
;; The byte after it, at <BUF>-1, holds a comma, which BASIC's INPUT expects before the data it reads.
LINNUM = $08

;; A pointer BASIC uses for many jobs; <FRESTR> leaves the address of a string's text here.
INDEX = $71

;; The address of the start of BASIC's variables, just past the program's end; <Kernal1:LOAD> sets it to the end of
;; what it loaded, and <Kernal1:SAVE> saves up to it.
VARTAB = $7C

;; Gets BASIC's current character again, at <TXTPTR>, without moving on.
;;
;; Out: A = the character, carry = clear for a digit, zero = set at the end of a statement (a colon or zero byte)
CHRGOT = $C8

;; The address of the screen line the cursor is on, in video RAM.
;;
;; <Editor1:STUPT> sets it from <TBLX>; for a logical line two rows long it is the first row's address.
PNT = $E0

;; The cursor's column in its logical line: 0-39 on a one-row line, 0-79 on a two-row one.
PNTR = $E2

;; A pointer to the byte a load, save or verify is at.
;;
;; The tape routines step it from <STAL> to <EAL>; <Editor1:SCROL> uses it for the line it copies from.
SAL = $E3

;; The address just past the end of what is loaded, saved or written to tape, and of a cassette buffer while one
;; is read or written.
EAL = $E5

;; The tape read's timing constant: the interrupt (<Kernal1:READ>) adds it to its pulse length thresholds, and
;; moves it a step at a time to follow the speed of the tape.
CMP0 = $E7

;; The tape timing's scratch byte: a pulse's length, a quarter of timer 2's count, as <Kernal1:READ> measures it,
;; or the low byte <Kernal1:STT1> adds to timer 1.
TIMTMP = $E8

;; The kernal's scratch byte: the character <Kernal1:BSOUT> is sending, a header's block type, or an index into a
;; file name.
KTEMP = $E9

;; Nonzero while the tape read is inside a byte, with timer 1 armed to catch a byte that stops short.
RDBYTE = $EB

;; Set when the byte just read followed a leader, which starts a block.
NEWBLK = $EC

;; Nonzero when the byte just read had a bad pulse or a parity error, or did not match in a verify.
BYTERR = $ED

;; The length of the current file name, at <FNADR>.
FNLEN = $EE

;; The current logical file number, from OPEN, CLOSE, CMD and the like.
LA = $EF

;; The current secondary address. Bit 7 set means none was given.
SA = $F0

;; The current device: 0 the keyboard, 1 and 2 the cassettes, 3 the screen, 4 and up the IEEE-488 bus.
;;
;; <Kernal1:UNTLK> and <Kernal1:UNLSN> leave their command here.
FA = $F1

;; The last column of the cursor's logical line: 39 for one row, 79 for two.
LNMX = $F2

;; The address of the current cassette's buffer: <TBUFFR1> or <TBUFFR2>.
TAPE1 = $F3

;; The cursor's row on the screen, 0-24.
TBLX = $F5

;; A character in hand. The editor keeps the one it is printing or has just read here; the tape write keeps its
;; checksum here, and the tape read the kind of the first pulse of a bit.
DATAX = $F6

;; The address a load or save starts at.
STAL = $F7

;; The address of the current file name.
FNADR = $F9

;; The byte the tape write is sending, a bit at a time from bit 0, or the byte the tape read has just finished.
TBYTE = $FC

;; The copies of the block still to write or read: 2 for the first, 1 for the second, 0 when done.
BLKCNT = $FD

;; The byte the tape read is shifting its bits into.
RDBITS = $FE

;; While a tape block is read, the bottom of page 1 logs the addresses of the bytes the first copy read badly, a
;; low and high byte each, up to 31 of them, for the second copy to put right.
BADLOG = $0100

;; The jiffy clock: 3 bytes, high byte first, counting sixtieths of a second since midnight, which BASIC reads as
;; TI and TI$. <Kernal1:JUDTIM> keeps it and wraps it at 24 hours.
TIME = $0200

;; Counts interrupts for the jiffy clock's correction: <Kernal1:JUDTIM> skips one tick of <TIME> in every 623.
TIMADJ = $0205

;; Nonzero while the kernal runs cassette 1's motor: the interrupt leaves the motor alone until PLAY is let go.
CAS1 = $0207

;; Nonzero while the kernal runs cassette 2's motor, as <CAS1> is for cassette 1.
CAS2 = $0208

;; The keyboard row the last scan ended on, read each jiffy: $EF while STOP is down.
STKEY = $0209

;; The tape read's drift: how far the last bits' pulses ran from their expected lengths, which moves <CMP0>.
TDRIFT = $020A

;; Nonzero while verifying instead of loading.
VERCK = $020B

;; The I/O status, which BASIC reads as ST: $01 a write timed out, $02 a read timed out, $04 a short block, $08 a
;; long block, $10 a read or verify error, $20 a checksum error, $40 the end of a file, $80 no device.
STATUS = $020C

;; The number of keys in the keyboard buffer, <KEYD>.
NDX = $020D

;; The IRQ vector: the interrupt entry jumps through it. It is <Editor1:KEY> normally, and one of the tape or test
;; handlers in <Kernal1:BSIT> while the kernal uses the cassettes.
CINV = $0219

;; The IEEE-488 output's buffered character: nonzero while <BSOUR> holds one not yet sent, $FF once
;; <Kernal1:CIOUT> has buffered it.
C3PO = $021D

;; The end of the line being read from the screen: one past its last character that is not a space.
INDX = $021E

;; Where input started: the cursor's row, then its column (<LXSP>+1), when the keyboard read began, so that a line
;; is read from there and not from the prompt before it.
LXSP = $0220

;; The byte the IEEE-488 routines send next.
BSOUR = $0222

;; The tape read's leader detector: the count of short pulses over medium ones, saved when it passes 16.
;;
;; The editor reads the same byte as the link table's entry for the row above the screen, <LDTB1>-1, which nothing
;; else sets.
LDRCNT = $0228

;; The logical file table: the file numbers of the open files, 10 at most.
LAT = $0242

;; The device table: each open file's device, in step with <LAT>.
FAT = $024C

;; The secondary address table: each open file's secondary address, in step with <LAT>.
SAT = $0256

;; Nonzero while a line is being read from the screen: <Editor1:LOOP5> returns its characters one at a time.
CRSW = $0260

;; Keeps X while <Kernal1:BASIN> reads a cassette.
XSAV = $0261

;; The number of open files.
LDTND = $0262

;; The input device, 0 (the keyboard) normally.
DFLTN = $0263

;; The output device, 3 (the screen) normally.
DFLTO = $0264

;; The parity of the tape byte so far: the bits read or written, exclusive-ORed.
PRTY = $0265

;; Set when the tape read has seen a byte's long marker pulse, so that the next pulses are its data.
MARKER = $0266

;; An index into the cassette buffer, where a header's file name is compared or copied.
HDRIDX = $0268

;; Counts the cursor-right characters sent to a cassette; <Kernal1:CHKOUT> sets it to $FF, so the first one after
;; it wraps the count to zero and is not written (<Kernal1:BO21>).
RIGHTS = $026A

;; The bits of the tape byte still to go: 8, counted down, then the parity bit.
BITCNT = $026C

;; Which pulse of a bit the tape routines are on: 0 for the first, 1 for the second.
PHASE = $026F

;; The cassette buffer pointers: <BUFPT>+1 for cassette 1 and <BUFPT>+2 for cassette 2, indexed by <FA>, each the
;; offset of the last byte used in its buffer: <Kernal1:JTP20> adds one before each byte, so OPEN's 0 puts the first
;; byte at offset 1.
;;
;; The tape write counts the sync bytes down in <BUFPT> itself.
BUFPT = $0270

;; A tape counter: the leader pulses still to write, or the copy of the block the read is on.
TCOUNT = $0273

;; The tape write: set once a byte's long marker pulse is written. The tape read: nonzero when the byte just
;; finished is not good data, because a long pulse came among its bits or it is the noise before a block's first
;; marker.
TMARK1 = $0274

;; The tape write: set once a byte's medium marker pulse is written. The tape read: the count of short pulses
;; less medium ones, which a leader drives up and a good bit leaves even.
TMARK2 = $0275

;; The end of the log of bad bytes in <BADLOG>: twice the number logged.
PTR1 = $0276

;; How far the second copy of a block has got through the log in <BADLOG>.
PTR2 = $0277

;; The tape read's state: bit 7 set to look for the sync bytes before a block, bit 6 set while in the data, and
;; the low four bits the sync count expected next.
RDSTATE = $0278

;; The checksum of a tape block, the exclusive OR of its bytes; before a block the tape write counts its leaders
;; down here.
CHKSUM = $0279

;; Ends an error: resets BASIC's stack, prints " ERROR" and the line number in a program, and goes to READY.
;;
;; The kernal prints its own message, after a question mark, then jumps here.
TYPERR = $C379

;; Finishes a change to the program: clears the variables, links the program's lines and goes to BASIC's main loop.
FINI = $C430

;; Restores the DATA pointer and resets BASIC's stack, keeping the variables.
FLOAD = $C581

;; Points <TXTPTR> just before the start of the program.
STXTPT = $C59A

;; BASIC's STOP check: with zero and carry set, as <Kernal1:STOP1> leaves them when the STOP key is down, it
;; ends the program with BREAK; with zero set and carry clear, it ends it as END does; with zero clear, it returns.
STOP = $C71C

;; Evaluates a numeric expression into BASIC's floating accumulator, with a ?TYPE MISMATCH error for a string.
FRMNUM = $CCA4

;; Evaluates an expression at <TXTPTR> into BASIC's floating accumulator.
FRMEVL = $CCB8

;; Checks that the character at <TXTPTR> is the one in A and moves past it, or gives a ?SYNTAX ERROR.
;;
;; In: A = the character
SYNCHR = $CE13

;; Gives a ?SYNTAX ERROR.
SNERR = $CE1C

;; Frees the string in BASIC's floating accumulator.
;;
;; Out: A = its length, INDEX = its address
FRESTR = $D57B

;; Evaluates an expression into a byte, with an ?ILLEGAL QUANTITY error for anything outside 0-255.
;;
;; Out: X = the byte
GETBYT = $D676

;; Converts BASIC's floating accumulator to an address in <LINNUM>.
GETADR = $D6D0

;; BASIC's cold start: sets up page zero and <CHRGET>, finds the top of RAM, prints the sign-on and the bytes free,
;; and goes to READY.
INIT = $E0D2

;; Inherit: <Editor1:CINT>
CINT = $E1E1

;; <CINT> with X the bytes of page 2 to clear plus one, for the factory test
CINT_PAGE2 = $E1F0

;; Inherit: <Editor1:LP2>
LP2 = $E27D

;; Inherit: <Editor1:LOOP5>
LOOP5 = $E2FA

;; Inherit: <Editor1:PRT>
PRT = $E3EA

;; Inherit: <Editor1:PREND>
PREND = $E67E

;; Inherit: <Editor1:MSG>
MSG = $E7DE

MS1 = $F000

;; The kernal's messages, each with bit 7 set on its last character, which <Editor1:MSG> prints by their
;; offsets from here. Some start with RETURN; the errors follow a question mark, and end with " ERROR" from
;; BASIC's <TYPERR>. Some are printed from inside others: "ING " from <MS5> makes LOADING and
;; VERIFYING, and <MS10> and <MS21> without their RETURN name the errors.
MSG1 = $F000

MS2 = $F00E

MS3 = $F017

MS4 = $F024

MS5 = $F032

MS6 = $F03D

MS7 = $F041

MS8 = $F04D

MS9 = $F056

MS10 = $F05F

MS11 = $F064

MS21 = $F06D

MS13 = $F074

MS15 = $F086

MS16 = $F094

MS17 = $F0A3

MS18 = $F0AA

MS19 = $F0AE

;; Sends TALK and the device number in <FA> on the IEEE-488 bus, with ATN held low after it (<LIST1>).
;;
;; Uses: A
TALK = $F0B6

;; Sends LISTEN and the device number in <FA> on the IEEE-488 bus, with ATN held low after it (<LIST1>).
;;
;; Uses: A
LISTN = $F0BA

;; Sends a command on the IEEE-488 bus: lets NRFD and NDAC go, sends a character still buffered by <CIOUT> with EOI,
;; then waits for DAV to be free, pulls ATN low and sends the command with the device number in <FA> (<ISOUR>).
;;
;; In: A = the command
;; Uses: A
LIST1 = $F0BC

LIST1_1 = $F0E1

LIST1_2 = $F0E7

;; Sends the byte in <BSOUR> on the IEEE-488 bus with the three-wire handshake: when NRFD and NDAC are both high, no
;; device is there, and the status gets $80; otherwise it puts the byte on the data lines, waits for NRFD, pulls DAV
;; low, and waits for NDAC, with timer 1 timing out after about 65 ms ($01 in the status).
;;
;; Uses: A
ISOUR = $F0F1

ISOUR_1 = $F107

ISOUR_2 = $F116

ISOUR_3 = $F121

;; Sends a secondary address after LISTEN, and lets ATN go.
;;
;; In: A = the secondary address, with $60 or a CLOSE or OPEN command
;; Entry: SCATN = only lets ATN go
;; Uses: A
SECND = $F12C

SCATN = $F132

;; Ends <ISOUR> when the device does not answer: sets $01 in the status (or $80 for no device) and lets the
;; bus go.
;;
;; Entry: ERR01 = with the status bit in A, ERRP7 = for no device
ERRP0 = $F13B

ERR01 = $F13D

ERRP7 = $F142

;; Ends <ACPTR> when the talker sends nothing: sets $02 in the status, holds the bus (<ER001>) and returns RETURN.
;;
;; Out: A = RETURN
ERRP1 = $F146

;; Holds the IEEE-488 bus between bytes: pulls NRFD and NDAC low.
;;
;; Out: A = RETURN
ER001 = $F14B

;; Sends a secondary address after TALK, then turns the bus round so that the device can talk (<TKATN>).
;;
;; In: A = the secondary address, with $60
;; Entry: TKATN = only turns the bus round: holds NRFD and NDAC low and lets ATN go
;; Uses: A
TKSA = $F15B

TKATN = $F161

;; Sends a byte to the IEEE-488 device that is listening, one byte late: it keeps the byte in <BSOUR> and sends the
;; one before, so that <LIST1> can send the last with EOI.
;;
;; In: A = the byte
;; Keeps: A
CIOUT = $F167

CIOUT_1 = $F171

CIOUT_2 = $F176

;; Sends UNTALK on the IEEE-488 bus and lets ATN go.
;;
;; Out: FA = the command
;; Uses: A
UNTLK = $F17A

;; Sends UNLISTEN on the IEEE-488 bus, after any byte <CIOUT> still holds, and lets ATN go.
;;
;; Out: FA = the command
;; Uses: A
UNLSN = $F17E

UNLSN_1 = $F180

;; Reads a byte from the IEEE-488 device that is talking: lets NRFD go, waits for DAV with timer 1 timing out
;; (<ERRP1>), notes EOI as $40 in the status, and takes the byte from PIA 2 with NDAC.
;;
;; Out: A = the byte
ACPTR = $F187

ACPTR_1 = $F199

ACPTR_2 = $F1B5

ACPTR_3 = $F1C0

;; Gets a character without waiting: from the keyboard buffer, or 0 when it is empty, while the keyboard is the input
;; device; otherwise as <BASIN> reads it.
;;
;; Out: A = the character, or 0
GETIN = $F1CC

;; Reads a character from the input device: a line typed on the screen for the keyboard (<Editor1:LOOP5>), the screen
;; line the cursor is on for the screen, the next byte of a cassette buffer, reading the next block when it is used up,
;; or a byte from the IEEE-488 bus while the status is clear.
;;
;; A zero byte on tape ends a record: it sets $40 in the status and is passed over.
;;
;; Out: A = the character
;; Keeps: X
BASIN = $F1DF

BASIN_1 = $F1F1

BASIN_2 = $F200

BASIN_3 = $F205

BASIN_4 = $F218

BASIN_5 = $F223

BASIN_6 = $F227

BASIN_7 = $F22C

BASIN_8 = $F22D

;; Writes a character to the output device: the screen (<Editor1:PRT>), a cassette buffer (<BO21>) or the IEEE-488
;; bus (<CIOUT>). Output to the keyboard ends in BASIC's error (<TYPERR>).
;;
;; In: A = the character
;; Keeps: A, X, Y
BSOUT = $F230

BSOUT_1 = $F239

BSOUT_2 = $F241

BSOUT_3 = $F247

;; Puts a character in the current cassette's buffer, writing the buffer as a block when it is full and starting a new
;; one, which begins with <TAPE_DATA>. Line feed is not written. A cursor right counts in <RIGHTS>, and is not written
;; when the count wraps to zero, as the first one after <CHKOUT> does; any other is written.
;;
;; In: A = the character
;; Keeps: A, X, Y
BO21 = $F248

BO21_1 = $F253

BO21_2 = $F273

;; Restores Y, X and A from the stack, as <BO21>, <CHKIN> and <CHKOUT> pushed them, and returns.
RSTOR = $F277

;; Ends the files that are input and output: sends UNLISTEN or UNTALK to a device on the IEEE-488 bus, and makes the
;; keyboard and screen the input and output again.
;;
;; Entry: JX770 = only resets the devices
;; Uses: A
CLRCHN = $F27D

CLRCHN_1 = $F28B

JX770 = $F299

;; Forgets every open file, without closing them, and goes back to the keyboard and screen (<CLRCHN>).
;;
;; Uses: A
CLALL = $F2A4

;; Finds a logical file in the file table.
;;
;; In: A = the file number
;; Out: X = its place in <LAT>, zero = set when it is open
JLTLK = $F2AB

JLTLK_1 = $F2AE

;; Makes a file of the file table the current one: copies its number, device and secondary address to <LA>, <FA> and
;; <SA>.
;;
;; In: X = its place in <LAT>
;; Uses: A
JZ100 = $F2B8

JZ100_1 = $F2C7

;; BASIC's CLOSE: finishes the file the statement names and takes it out of the file table.
;;
;; A cassette file being written gets its last block, and with secondary address 2 an end-of-tape header after it; a
;; device on the IEEE-488 bus is sent CLOSE (<CLSE1>). Closing a file that is not open does nothing.
CLOSE = $F2C8

CLOSE_1 = $F2EA

;; What <CLOSE> writes to a cassette file before its last block, from the end: a zero, a 1 and RETURN.
CLOSTX = $F304

JX120 = $F307

JX150 = $F30A

JX120_1 = $F329

;; Tests the STOP key, as the last keyboard scan left it in <STKEY>, emptying the keyboard buffer when it is down.
;;
;; Out: zero = set when STOP is down, carry = set then
;; Uses: A
STOP1 = $F32A

STOP1_1 = $F338

;; Stops the program when the STOP key is down: tests it (<STOP1>) and goes to BASIC's <STOP>, which breaks or
;; returns.
CHKSTOP = $F339

;; Prints one of the kernal's messages (<Editor1:MSG>), but only in direct mode.
;;
;; In: Y = the message's offset in <MSG1>
;; Uses: A, Y
SPMSG = $F33F

;; BASIC's LOAD: loads a program from a cassette or the IEEE-488 bus to $0400, then starts BASIC on it.
;;
;; It takes the name, device and secondary address after the statement (<PARS1>), waits for STOP to be let go, and
;; from tape finds the program's header, by name when one is given, and reads it to the addresses the header gives.
;; In direct mode it prints what it does and READY., sets <VARTAB> to the program's end, and relinks the program
;; (<FINI>); in a program it goes on from the program's start with the variables kept (<FLOAD>). A read error gives
;; ?LOAD ERROR. The keyboard and the screen give ?SYNTAX ERROR.
;;
;; Entry: LD10 = for LOAD and VERIFY both, with VERCK set
LOAD = $F346

LD10 = $F34B

LOAD_1 = $F350

LOAD_2 = $F366

LOAD_3 = $F369

LOAD_4 = $F37E

LOAD_5 = $F39A

LOAD_6 = $F39C

LOAD_7 = $F3A5

LOAD_8 = $F3AE

LOAD_9 = $F3B7

LOAD_10 = $F3BA

LOAD_11 = $F3BF

LOAD_12 = $F3CC

LOAD_13 = $F3E5

LOAD_14 = $F3F9

;; Prints SEARCHING, then FOR and the file name when there is one, in direct mode.
;;
;; Entry: LD105 = prints only the file name
;; Uses: A, Y
LD300 = $F3FF

LD105 = $F411

LD300_1 = $F417

LD300_2 = $F421

;; Prints LOADING, or VERIFYING while verifying, in direct mode.
;;
;; Uses: A, Y
LD400 = $F422

LD400_1 = $F42B

;; Takes the parameters of LOAD, SAVE and VERIFY after the statement: a file name, a device (1 if none) and a secondary
;; address (0 if none), each after a comma, stopping where the statement ends. It clears the status.
;;
;; Its store meant for <EAL>+1 stores the 1 in X instead of the 4 in A.
PARS1 = $F433

PARS1_1 = $F45B

;; Takes a comma and a byte after it (<GETBYT>), giving a ?SYNTAX ERROR for a comma at the statement's end.
;;
;; Out: X = the byte
PR070 = $F45C

;; Opens a file on an IEEE-488 device: sends LISTEN, then OPEN with the secondary address, then the file name, and
;; UNLISTEN. Without a name or a secondary address it does nothing; without the device it is ?DEVICE NOT PRESENT.
;;
;; Uses: A, Y
OPENI = $F462

;; Gives the ?DEVICE NOT PRESENT error.
OP37 = $F47D

OP37_1 = $F482

OP37_2 = $F488

OP37_3 = $F492

;; Reads headers from the tape until one has the file name at <FNADR> at the start of its name.
;;
;; Out: zero = set when the end-of-tape header came first, X = the header's kind
FAF = $F495

FAF_1 = $F4A3

FAF_2 = $F4B9

FAF_3 = $F4BA

;; BASIC's VERIFY: compares a program on a cassette or the IEEE-488 bus with memory, as <LOAD> would read it, and prints
;; OK, or gives ?VERIFY ERROR.
VER = $F4BB

VER_1 = $F4CF

;; Takes the parameters of OPEN and CLOSE after the statement: the file number, then after commas a device (1 if none),
;; a secondary address (none for the bus or the screen and keyboard, 0 for a cassette) and a file name.
PARS2 = $F4D4

PARS2_1 = $F4F6

;; Evaluates the file name's string, and makes it the current file name.
;;
;; Out: FNLEN = its length, FNADR = its address
PR200 = $F504

;; Returns from its caller's caller when the statement ends here, so that the parameters after are left as they are.
PR140 = $F515

PR140_1 = $F51C

;; Takes a comma, which must not end the statement.
;;
;; Entry: PR130 = only checks that the statement does not end here
PR150 = $F51D

PR130 = $F522

;; BASIC's OPEN: puts a file in the file table, and opens it on its device.
;;
;; On the IEEE-488 bus it sends the name (<OPENI>). On a cassette, secondary address 0 opens a file to read: it waits
;; for PLAY and finds the file's header, by name when one is given; any other opens one to write, with a data file's
;; header written first. ?FILE OPEN is a number already open. With ten files open it does not give ?TOO MANY FILES:
;; the branch to it is taken only with zero clear, so it goes round its check for ever.
OPEN = $F52A

OPEN_1 = $F534

OPEN_2 = $F53B

OPEN_3 = $F53D

OPEN_4 = $F566

;; Gives the ?FILE NOT FOUND error.
OP160 = $F579

;; Gives a kernal error: prints RETURN, a question mark and the message, then ends through BASIC's <TYPERR>, which adds
;; " ERROR".
;;
;; In: Y = the message's offset in <MSG1>
ERMSG = $F57B

;; The rest of <OPEN>.
OP170 = $F58B

OP200 = $F592

OP171 = $F59A

OP170_1 = $F5AA

OP175 = $F5AD

;; Reads blocks from the tape until a header: a program's, a data file's or the end of the tape, and in direct mode
;; prints FOUND and the name of the first two.
;;
;; Out: zero = set at the end of the tape, X = the header's kind
;; Keeps: VERCK
FAH = $F5AE

FAH_1 = $F5B2

FAH_2 = $F5C5

FAH_3 = $F5D1

FAH_4 = $F5DB

FAH_5 = $F5DD

;; Fills bytes 1-191 of the current cassette buffer with spaces.
;;
;; Out: Y = 0
;; Uses: A
BLNKBUF = $F5E3

BLNKBUF_1 = $F5E7

;; Writes a header to the current cassette: its kind, the addresses at <STAL> and <EAL>, and the file name, with a long
;; leader before it.
;;
;; In: A = the header's kind
;; Keeps: STAL, EAL
TAPEH = $F5ED

TAPEH_1 = $F61E

TAPEH_2 = $F632

;; Takes the start and end addresses from the header just read, into <SAL>, <EAL> and <STAL>.
;;
;; Uses: A, X, Y
LDAD2 = $F64D

LDAD2_1 = $F654

;; Points <TAPE1> at the buffer for the cassette in <FA>.
;;
;; Uses: A
ZZZ = $F667

ZZZ_1 = $F67C

;; Makes the current cassette buffer what is read or written: points <STAL> at it and <EAL> just past it, once the
;; tape is idle.
;;
;; Uses: A
LDAD1 = $F67D

;; BASIC's SYS: evaluates the address and jumps to it.
SYS = $F695

;; BASIC's SAVE: saves the program, from $0400 to <VARTAB>, to a cassette or the IEEE-488 bus.
;;
;; To tape it writes a program's header and the program, and after them an end-of-tape header when the secondary address
;; is 2 or more. The keyboard and the screen give ?DEVICE NOT PRESENT.
SAVE = $F69E

SAVE_1 = $F6B5

SAVE_2 = $F6BA

SAVE_3 = $F6CE

SAVE_4 = $F6E3

;; Sends CLOSE for the secondary address to the IEEE-488 device, when there is a secondary address.
;;
;; Uses: A
CLSE1 = $F6E6

;; The rest of <SAVE>, for a cassette.
SV100 = $F6F6

SV100_1 = $F708

;; Picks a secondary address no open file uses, from 1 up.
;;
;; Out: SA = the address
;; Uses: A, X
NEWSA = $F71C

NEWSA_1 = $F720

NEWSA_2 = $F724

NEWSA_3 = $F735

;; Counts a jiffy: adds one to the clock in <TIME>, but for one tick in about 623 (<TIMADJ>), wraps it to zero at 24
;; hours, and reads the STOP key's row into <STKEY>.
;;
;; Uses: A, X
UDTIM = $F736

UDTIM_1 = $F743

UDTIM_2 = $F74E

UDTIM_3 = $F75B

UDTIM_4 = $F75D

UDTIM_5 = $F76C

UDTIM_6 = $F774

UD60 = $F77C

UDTIM_7 = $F787

;; The jiffy clock at 24 hours, 5,184,000 sixtieths, plus one, high byte first.
UD70 = $F788

;; Makes a logical file the input: on the IEEE-488 bus it sends TALK and the secondary address. ?FILE NOT OPEN is a
;; number not open, and ?NOT INPUT FILE a cassette file being written.
;;
;; In: X = the file number
;; Keeps: A, X, Y
;; Entry: JX300 = gives ?FILE NOT OPEN, JX305 = gives the error at Y, for CHKIN and CHKOUT
CHKIN = $F78B

JX300 = $F79B

JX305 = $F79D

CHKIN_1 = $F7A0

CHKIN_2 = $F7B5

CHKIN_3 = $F7BB

CHKIN_4 = $F7C9

CHKIN_5 = $F7D0

CHKIN_6 = $F7D8

;; Makes a logical file the output: on the IEEE-488 bus it sends LISTEN and the secondary address. ?FILE NOT OPEN is a
;; number not open or the keyboard, and ?NOT OUTPUT FILE a cassette file being read.
;;
;; In: X = the file number
;; Keeps: A, X, Y
CHKOUT = $F7DC

CHKOUT_1 = $F806

CHKOUT_2 = $F80C

CHKOUT_3 = $F81A

CHKOUT_4 = $F821

CHKOUT_5 = $F829

;; Moves to the next byte of the current cassette's buffer.
;;
;; Out: Y = its offset, zero = set when the buffer is used up
;; Uses: A, X
JTP20 = $F82D

;; Waits for the current cassette's PLAY key: when it is not down, prints PRESS PLAY ON TAPE # and the cassette's
;; number, waits for it, checking STOP, and prints OK.
;;
;; Entry: CS30 = prints the message at Y, then ON TAPE # and waits
;; Uses: A, X, Y
CSTE1 = $F83B

CS30 = $F842

CSTE1_1 = $F851

;; Tests the current cassette's PLAY key.
;;
;; Out: zero = set while it is down
CS10 = $F85E

CS10_1 = $F868

CS10_2 = $F870

;; Waits for the current cassette's keys before writing: as <CSTE1>, asking for PLAY & RECORD.
;;
;; Uses: A, X, Y
CSTE2 = $F871

;; Reads a block from the current cassette into its buffer, clearing the status and the verify flag first.
;;
;; Entry: TRD = reads to the addresses at <STAL> and <EAL>
RBLK = $F87F

TRD = $F88A

RBLK_1 = $F8B4

;; Writes the current cassette's buffer as a block, with the short leader of data.
;;
;; Entry: TWRT = writes from <STAL> to <EAL>, TWRT2 = with the leader count already in <CHKSUM>
WBLK = $F8B9

TWRT = $F8BC

TWRT2 = $F8C4

;; Runs the cassette for a read or write the tape interrupts do: two copies of the block, the retrace interrupt off,
;; the motor on and held (<CAS1>, <CAS2>), and timer 2 started; then waits for the interrupts to finish, counting the
;; jiffy clock from the retrace by hand and checking STOP.
TAPE = $F8D2

TAPE_1 = $F8EB

TAPE_2 = $F8F6

TAPE_3 = $F8FA

TAPE_4 = $F912

;; Waits for a tape read or write to finish, when <CINV> is back at the editor's <Editor1:KEY>, checking STOP.
;;
;; Uses: A
TWAIT = $F913

;; Checks STOP during tape work: when it is down, stops the tape (<TNIF>) and goes back to the keyboard and screen,
;; then BASIC breaks (<STOP>); otherwise it returns.
TSTOP = $F91E

TSTOP_1 = $F92B

;; Sets timer 1 to time out a pulse: to timer 2's count now, plus four times the sum of X and five times <CMP0>, and
;; enables interrupts.
;;
;; In: X = the base length
;; Uses: A, X
STT1 = $F92E

STT1_1 = $F943

STT1_2 = $F94A

;; The tape read's interrupt, at each pulse: measures the pulse with timer 2, sorts it as short, medium or long against
;; lengths set by <CMP0>, and builds bits, then bytes, from the pulse pairs.
;;
;; A long and a medium pulse mark each byte; a parity error, a pulse of the wrong length, or timer 1 timing out marks
;; it bad (<BYTERR>). It finds the countdown of sync bytes before each copy of a block, then stores each byte, or in a
;; verify compares it. A bad byte in the first copy is logged in <BADLOG>, and the second copy stores only the logged
;; bytes; more than 31 bad, or one bad in both copies, sets $10 in the status. At the end of the second copy it checks
;; the checksum ($20 in the status), stops the tape and puts <Editor1:KEY> back. The drift of the pulses moves <CMP0>
;; to follow the tape's speed.
READ = $F95F

READ_1 = $F998

READ_2 = $F9B8

READ_3 = $F9BB

READ_4 = $F9BC

READ_5 = $F9C5

READ_6 = $F9CA

READ_7 = $F9CB

READ_8 = $F9CE

READ_9 = $F9E5

READ_10 = $F9FA

READ_11 = $FA04

READ_12 = $FA07

READ_13 = $FA12

READ_14 = $FA14

READ_15 = $FA2E

READ_16 = $FA4A

READ_17 = $FA53

READ_18 = $FA5B

READ_19 = $FA84

READ_20 = $FA94

READ_21 = $FAA0

READ_22 = $FAA3

READ_23 = $FAB5

READ_24 = $FACC

READ_25 = $FAD1

READ_26 = $FAD4

READ_27 = $FAEB

READ_28 = $FAF2

READ_29 = $FB06

READ_30 = $FB0D

READ_31 = $FB1B

READ_32 = $FB23

READ_33 = $FB3A

READ_34 = $FB5A

READ_35 = $FB87

READ_36 = $FB8B

READ_37 = $FB92

READ_38 = $FB9D

READ_39 = $FBA5

READ_40 = $FBA7

READ_41 = $FBB1

READ_42 = $FBBF

READ_43 = $FBD9

;; Points <SAL> at the start, <STAL>.
;;
;; Uses: A
RD300 = $FBDC

;; Sets bits in the I/O status.
;;
;; In: A = the bits
;; Out: A = the status
UDST = $FBE5

;; Readies the tape routines for a new byte: eight bits to go, the first pulse of a bit, and the parity and marker flags
;; cleared.
;;
;; Uses: A
NEWCH = $FBEC

;; Writes the next pulse of a bit: short for a zero in bit 0 of <TBYTE>, medium for a one.
;;
;; Entry: WRTW = a medium pulse, WRT1 = a pulse of A's length, WRTX = one of A and X's length, X the high byte
;; Out: zero = set when the write line went low
WRITE = $FC00

WRTW = $FC07

WRT1 = $FC09

WRTX = $FC0B

;; Marks the end of the block's data in the tape write, with bit 7 of <SAL>+1, and goes on to its end.
WRTL3 = $FC1C

;; The tape write's interrupt for a block's bytes, at each timer 2 timeout: writes each byte's long and medium marker,
;; its eight bits and parity, first a countdown of sync bytes, then the bytes from <SAL> to <EAL>, then the checksum;
;; then the block's end and the gap after it, through <WRTZ>.
WRTN = $FC21

WRTN_1 = $FC39

WRTN_2 = $FC48

WRT3 = $FC65

WRTN_3 = $FC68

WRTN_4 = $FC74

WRTN_5 = $FC8C

WRTN_6 = $FC90

WRTN_7 = $FC9F

WRTN_8 = $FCB1

WRTN_9 = $FCB8

WRTN_10 = $FCBB

WRTN_11 = $FCC2

;; The tape write's interrupt for a leader: writes short pulses, <TCOUNT> of them for each count of <CHKSUM>, then hands
;; over to <WRTN> for the block's bytes; after the last copy it stops the tape (<STKY>).
WRTZ = $FCCF

;; Stops the tape: both motors off, the VIA's interrupts off, PIA 1's cassette interrupt off and its retrace interrupt
;; on, and <CINV> back at the editor's <Editor1:KEY>.
;;
;; Keeps: interrupt
TNIF = $FCFB

;; Ends the tape write: stops the tape, and returns from the interrupt.
STKY = $FD16

;; Points <CINV> at one of the interrupt handlers in <BSIT>.
;;
;; In: X = its offset in the table
;; Uses: A
BSIV = $FD1B

;; The interrupt handlers <BSIV> puts in <CINV>, by the offsets <IRQ_TIMETEST> to <IRQ_READ>.
BSIT = $FD28

;; The reset: starts the hardware and the editor (<Editor1:CINT>), then BASIC's cold start (<INIT>), or the factory
;; test (<DIAG>) when the diagnostic jumper holds PIA 1's PA7 low.
START = $FD38

;; The factory test's RAM check: fills $0003 up to page X with a pattern from each byte's place and <DIAG_PATTERN>,
;; then checks it, stopping in a loop on a byte that differs. It runs twice (<RAMPASS>).
;;
;; In: X = the page past the RAM, Y = 0
RAMTEST = $FD48

RAMTEST_1 = $FD4E

RAMTEST_2 = $FD65

RAMTEST_3 = $FD6D

;; Adds the bytes from <SAL> to <EAL> into the checksum: exclusive-ORs each into <CHKSUM>.
;;
;; In: Y = 0
;; Out: SAL = EAL
;; Uses: A
VPRTY = $FD7C

VPRTY_1 = $FD8A

;; Compares <SAL> with <EAL>.
;;
;; Out: zero = set when they are equal, carry = set when SAL is at or past EAL
;; Uses: A
WRT62 = $FD90

WRT62_1 = $FD9A

;; The factory test, which the diagnostic jumper starts: it times the retrace interrupt with timer 1 (<BSYI1>), and
;; waits.
DIAG = $FD9B

DIAG_1 = $FDB3

DIAG_2 = $FDBF

;; The factory test's first interrupt: checks that a retrace came a frame after the last, then that the ROMs'
;; exclusive OR (<VPRTY>) is zero, sizes and checks the RAM (<RAMTEST>), and goes on to the keyboard (<RAMPASS>).
;; Each check that fails stops in a loop.
BSYI1 = $FDC2

BSYI1_1 = $FDCB

BSYI1_2 = $FDD1

BSYI1_3 = $FDD5

BSYI1_4 = $FDFE

BSYI1_5 = $FE0D

BSYI1_6 = $FE18

BSYI1_7 = $FE24

BSYI1_8 = $FE2A

;; The factory test after a RAM pass: runs the RAM check again with the pattern's next value, then checks the keyboard
;; lines through the test plug, row by row, and loops the cassette write line back to cassette 1's read line for an
;; interrupt (<BCI1>).
RAMPASS = $FE2D

RAMPASS_1 = $FE44

RAMPASS_2 = $FE4A

RAMPASS_3 = $FE51

RAMPASS_4 = $FE5A

RAMPASS_5 = $FE7E

;; The factory test's interrupt from cassette 1's read line: then loops the write line back to cassette 2's, for
;; <BCI2>.
BCI1 = $FE80

BCI1_1 = $FE83

BCI1_2 = $FE9C

;; The factory test's interrupt from cassette 2's read line: then checks the user port (<DIAGUSR>).
BCI2 = $FE9E

BCI2_1 = $FEA1

;; The factory test's user port handshake: waits for PA6 to go low, then for a pulse on CA1.
;;
;; Out: A = the VIA's CA1 flag, zero = clear when it was set again
USRWAIT = $FEAE

USRWAIT_1 = $FEB3

USRWAIT_2 = $FEB8

;; The factory test's last checks: the user port's lines, the screen (stepping a reversed space over every place, then
;; filling it), the IEEE-488 data lines and handshake looped back through the test plug, and PIA 1's lines. It ends in
;; a loop, as every failed check does.
DIAGUSR = $FEC3

DIAGUSR_1 = $FEC5

DIAGUSR_2 = $FECA

DIAGUSR_3 = $FECF

DIAGUSR_4 = $FED7

DIAGUSR_5 = $FED9

DIAGUSR_6 = $FEDF

DIAGUSR_7 = $FEE1

DIAGUSR_8 = $FEE6

DIAGUSR_9 = $FEEB

DIAGUSR_10 = $FEF0

DIAGUSR_11 = $FEFB

DIAGUSR_12 = $FEFF

DIAGUSR_13 = $FF06

DIAGUSR_14 = $FF0F

DIAGUSR_15 = $FF1B

DIAGUSR_16 = $FF22

DIAGUSR_17 = $FF24

DIAGUSR_18 = $FF3C

DIAGUSR_19 = $FF45

DIAGUSR_20 = $FF4B

DIAGUSR_21 = $FF5B

DIAGUSR_22 = $FF60

DIAGUSR_23 = $FF69

DIAGUSR_24 = $FF6B

DIAGUSR_25 = $FF75

DIAGUSR_26 = $FF78

DIAGUSR_27 = $FF82

DIAGUSR_28 = $FF8F

DIAGUSR_29 = $FF9B

DIAGUSR_30 = $FF9E

DIAGUSR_31 = $FFAF

;; A byte that makes the exclusive OR of all the ROMs zero, for the factory test, then the unused bytes before the jump
;; table.
CKFIX = $FFB2

;; Inherit: <OPEN>
CQOPEN = $FFC0

;; Inherit: <CLOSE>
CQCLOS = $FFC3

;; Inherit: <CHKIN>
CQOIN = $FFC6

;; Inherit: <CHKOUT>
CQOOUT = $FFC9

;; Inherit: <CLRCHN>
CQCCHN = $FFCC

;; Inherit: <BASIN>
CQINCH = $FFCF

;; Inherit: <BSOUT>
OUTCH = $FFD2

;; Inherit: <LOAD>
CQLOAD = $FFD5

;; Inherit: <SAVE>
CQSAVE = $FFD8

;; Inherit: <VER>
CQVERF = $FFDB

;; Inherit: <SYS>
CQSYS = $FFDE

;; Inherit: <CHKSTOP>
ISCNTC = $FFE1

;; Inherit: <GETIN>
CZGETL = $FFE4

;; Inherit: <CLALL>
CQCALL = $FFE7

;; Inherit: <UDTIM>
JUDTIM = $FFEA

;; Stops both cassette motors, and turns PIA 1's retrace interrupt off.
;;
;; Its RTS is also the low byte of the 6502's NMI vector, which so points into BASIC (<NMIENT>).
;;
;; Uses: A
TNOF = $FFED

;; The 6502's reset vector.
RESVEC = $FFFC

;; The 6502's IRQ and BRK vector.
IRQVEC = $FFFE

