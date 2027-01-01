; rom: $E1E1-$E7FF sha256=4a8f83b8bea7cee14a87c6a13d9af83245987cd92508781bf44196836538ce8c
; data: $E75C-$E7AB
; data: $E7BC-$E7DD
; data: $E7EC-$E7FF
; location: PIA1_CRA, PIA1_CRB, PIA1_PA, PIA1_PB
; location: PIA2_CRA, PIA2_CRB, PIA2_PB, VIA_DDRB
; location: VIA_IER, VIA_IFR, VIA_ORB, VIA_PCR
; location: VIA_T1CH
;; The names of the PET's screen editor of BASIC 1, $E1E1-$E7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../PetEquates.asm"

;; a program's header, which <Kernal1:LOAD> and <Kernal1:VER> look for
TAPE_PROGRAM = 1

;; a block of a data file
TAPE_DATA = 2

;; BASIC's line number, or an address: <Kernal1:SYS> jumps through it.
;;
;; The byte after it, at <BUF>-1, holds a comma, which BASIC's INPUT expects before the data it reads.
LINNUM = 8

;; The first byte of BASIC's input buffer, 80 bytes in page zero at $0A-$59.
;;
;; The two bytes before it at <BUF>-4 and <BUF>-3 must not be zero, so that BASIC's line linking stops there; the
;; kernal's reset (<Editor1:CINT>) sets them to $7F.
BUF = 10

;; the keys in the keyboard matrix: 10 rows of 8
KEY_COUNT = 80

;; The first of BASIC's page-zero flags, the delimiter its string scanner looks for. BASIC's other page-zero
;; variables are at their places in Microsoft's 6502 BASIC plus $52 from here on.
CHARAC = 90

;; A pointer BASIC uses for many jobs; <FRESTR> leaves the address of a string's text here.
INDEX = 113

;; The address of the start of BASIC's variables, just past the program's end; <Kernal1:LOAD> sets it to the end of
;; what it loaded, and <Kernal1:SAVE> saves up to it.
VARTAB = 124

;; Gets BASIC's next character: increments <TXTPTR> and falls into <CHRGOT>. <INIT> copies it to page zero.
;;
;; Out: A = the character, carry = clear for a digit, zero = set at the end of a statement (a colon or zero byte)
CHRGET = 194

;; Gets BASIC's current character again, at <TXTPTR>, without moving on.
;;
;; Out: A = the character, carry = clear for a digit, zero = set at the end of a statement (a colon or zero byte)
CHRGOT = 200

;; BASIC's text pointer: the operand of the LDA in <CHRGOT>.
;;
;; In direct mode it points into <BUF> in page zero, so its high byte, <TXTPTR>+1, is zero; the kernal tests that to
;; print its messages only in direct mode.
TXTPTR = 201

;; The address just past the end of what is loaded, saved or written to tape, and of a cassette buffer while one
;; is read or written.
EAL = 229

;; The tape read's timing constant: the interrupt (<Kernal1:READ>) adds it to its pulse length thresholds, and
;; moves it a step at a time to follow the speed of the tape.
CMP0 = 231

;; Nonzero when the byte just read had a bad pulse or a parity error, or did not match in a verify.
BYTERR = 237

;; The length of the current file name, at <FNADR>.
FNLEN = 238

;; The current logical file number, from OPEN, CLOSE, CMD and the like.
LA = 239

;; The current secondary address. Bit 7 set means none was given.
SA = 240

;; The current device: 0 the keyboard, 1 and 2 the cassettes, 3 the screen, 4 and up the IEEE-488 bus.
;;
;; <Kernal1:UNTLK> and <Kernal1:UNLSN> leave their command here.
FA = 241

;; The address of the current cassette's buffer: <TBUFFR1> or <TBUFFR2>.
TAPE1 = 243

;; The address a load or save starts at.
STAL = 247

;; The address of the current file name.
FNADR = 249

;; The byte the tape write is sending, a bit at a time from bit 0, or the byte the tape read has just finished.
TBYTE = 252

;; While a tape block is read, the bottom of page 1 logs the addresses of the bytes the first copy read badly, a
;; low and high byte each, up to 31 of them, for the second copy to put right.
BADLOG = 256

;; The 6502's stack page. The interrupt entry reads the stacked status at <STACK>+4,x to tell BRK from IRQ.
STACK = 256

;; Counts interrupts for the jiffy clock's correction: <Kernal1:JUDTIM> skips one tick of <TIME> in every 623.
TIMADJ = 517

;; The keyboard row the last scan ended on, read each jiffy: $EF while STOP is down.
STKEY = 521

;; Nonzero while verifying instead of loading.
VERCK = 523

;; The I/O status, which BASIC reads as ST: $01 a write timed out, $02 a read timed out, $04 a short block, $08 a
;; long block, $10 a read or verify error, $20 a checksum error, $40 the end of a file, $80 no device.
STATUS = 524

;; The byte the IEEE-488 routines send next.
BSOUR = 546

;; The logical file table: the file numbers of the open files, 10 at most.
LAT = 578

;; The device table: each open file's device, in step with <LAT>.
FAT = 588

;; The secondary address table: each open file's secondary address, in step with <LAT>.
SAT = 598

;; Counts the cursor-right characters sent to a cassette; <Kernal1:CHKOUT> sets it to $FF, so the first one after
;; it wraps the count to zero and is not written (<Kernal1:BO21>).
RIGHTS = 618

;; The cassette buffer pointers: <BUFPT>+1 for cassette 1 and <BUFPT>+2 for cassette 2, indexed by <FA>, each the
;; offset of the last byte used in its buffer: <Kernal1:JTP20> adds one before each byte, so OPEN's 0 puts the first
;; byte at offset 1.
;;
;; The tape write counts the sync bytes down in <BUFPT> itself.
BUFPT = 624

;; A tape counter: the leader pulses still to write, or the copy of the block the read is on.
TCOUNT = 627

;; The checksum of a tape block, the exclusive OR of its bytes; before a block the tape write counts its leaders
;; down here.
CHKSUM = 633

;; Cassette 1's buffer: 192 bytes, holding a header or a block of a data file.
TBUFFR1 = 634

;; Cassette 2's buffer: 192 bytes, as <TBUFFR1> is for cassette 1.
TBUFFR2 = 826

;; Ends an error: resets BASIC's stack, prints " ERROR" and the line number in a program, and goes to READY.
;;
;; The kernal prints its own message, after a question mark, then jumps here.
TYPERR = 50041

;; Finishes a change to the program: clears the variables, links the program's lines and goes to BASIC's main loop.
FINI = 50224

;; Restores the DATA pointer and resets BASIC's stack, keeping the variables.
FLOAD = 50561

;; BASIC's STOP check: with zero and carry set, as <Kernal1:STOP1> leaves them when the STOP key is down, it
;; ends the program with BREAK; with zero set and carry clear, it ends it as END does; with zero clear, it returns.
STOP = 50972

;; Where the NMI vector points: an instruction in BASIC's character output. Nothing on the PET 2001 drives NMI.
NMIENT = 51808

;; Frees the string in BASIC's floating accumulator.
;;
;; Out: A = its length, INDEX = its address
FRESTR = 54651

;; Evaluates an expression into a byte, with an ?ILLEGAL QUANTITY error for anything outside 0-255.
;;
;; Out: X = the byte
GETBYT = 54902

;; BASIC's cold start: sets up page zero and <CHRGET>, finds the top of RAM, prints the sign-on and the bytes free,
;; and goes to READY.
INIT = 57554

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

;; Quote mode: bit 0 set while the cursor is inside quotes, so that cursor keys print as reversed characters.
QTSW = $EA

;; The last column of the cursor's logical line: 39 for one row, 79 for two.
LNMX = $F2

;; The cursor's row on the screen, 0-24.
TBLX = $F5

;; A character in hand. The editor keeps the one it is printing or has just read here; the tape write keeps its
;; checksum here, and the tape read the kind of the first pulse of a bit.
DATAX = $F6

;; The number of characters still to insert: set by INST, and while it is nonzero, control characters print
;; reversed instead of acting.
INSRT = $FB

;; The jiffy clock: 3 bytes, high byte first, counting sixtieths of a second since midnight, which BASIC reads as
;; TI and TI$. <Kernal1:JUDTIM> keeps it and wraps it at 24 hours.
TIME = $0200

;; The key down at the last scan, as its 1-80 number in <Editor1:CHAR>, or $FF for none: a key is entered only
;; when it changes.
LSTX = $0203

;; Bit 0 set while a SHIFT key is down, during a keyboard scan.
SHFLAG = $0204

;; Nonzero while the kernal runs cassette 1's motor: the interrupt leaves the motor alone until PLAY is let go.
CAS1 = $0207

;; Nonzero while the kernal runs cassette 2's motor, as <CAS1> is for cassette 1.
CAS2 = $0208

;; The number of keys in the keyboard buffer, <KEYD>.
NDX = $020D

;; Nonzero while reverse is on: characters print with bit 7 set.
RVS = $020E

;; The keyboard buffer: 10 keys, the oldest first.
KEYD = $020F

;; The IRQ vector: the interrupt entry jumps through it. It is <Editor1:KEY> normally, and one of the tape or test
;; handlers in <Kernal1:BSIT> while the kernal uses the cassettes.
CINV = $0219

;; The BRK vector: the interrupt entry jumps through it for a BRK instruction. BASIC 1 does not set it.
CBINV = $021B

;; The end of the line being read from the screen: one past its last character that is not a space.
INDX = $021E

;; Where input started: the cursor's row, then its column (<LXSP>+1), when the keyboard read began, so that a line
;; is read from there and not from the prompt before it.
LXSP = $0220

;; The key found down by the current scan, as its 1-80 number, or $FF.
SFDX = $0223

;; Zero while the cursor blinks: <Editor1:LOOP5> sets it to the number of keys waiting.
BLNSW = $0224

;; Counts down the jiffies to the cursor's next blink.
BLNCT = $0225

;; The character under the cursor, as it was before the blink reversed it.
GDBLN = $0226

;; Bit 0 set while the cursor is shown, its character reversed.
BLNON = $0227

;; The screen line link table: 25 bytes, one for each row, holding the high byte of the row's address in video RAM,
;; with bit 7 set when the row starts a logical line and clear when it continues the row above.
LDTB1 = $0229

;; Nonzero while a line is being read from the screen: <Editor1:LOOP5> returns its characters one at a time.
CRSW = $0260

;; The output device, 3 (the screen) normally.
DFLTO = $0264

;; Starts the hardware and the editor at reset: clears page 2, points <CINV> at <KEY>, makes the screen the output
;; device, sets up both PIAs and the VIA, stops the cursor, and clears the screen (<CLSR>).
;;
;; The VIA's interrupts are turned off, PIA 1's port A drives the keyboard rows, and PIA 1 interrupts on the retrace
;; through CB1; both cassette motors are stopped and the IEEE-488 lines are let go. It also sets <BUF>-4 and <BUF>-3 for
;; BASIC.
;;
;; Out: X = 0, Y = 0, from homing the cursor
;; Uses: A
;; Entry: CINT_PAGE2 = the kernal's test enters here with X = the bytes of page 2 to clear plus one
CINT = $E1E1

CINT_1 = $E1ED

CINT_PAGE2 = $E1F0

;; Clears the screen to spaces, turns reverse off, makes every row a logical line of its own in <LDTB1>, and homes the
;; cursor (<NXTD>).
;;
;; Uses: A, X, Y
CLSR = $E236

CLSR_1 = $E241

CLSR_2 = $E245

CLSR_3 = $E254

;; Puts the cursor in the top left corner.
;;
;; Out: X = 0, the row from <STUPT>, Y = 0
;; Uses: A
NXTD = $E269

;; Adds one to the page in the last entries of <LDTB1>, for the rows that start in a later page of video RAM.
;;
;; In: Y = the number of rows
;; Out: X = the row before them, Y = 0
LDTBINC = $E273

LDTBINC_1 = $E275

;; Takes the oldest key out of the keyboard buffer, moving the others down, and enables interrupts.
;;
;; The caller disables interrupts and checks that <NDX> is not zero.
;;
;; Out: A = the key
;; Uses: X, Y
LP2 = $E27D

LP2_1 = $E282

;; Prints the key in A, then waits for more (<LOOP3>).
;;
;; In: A = the key
LOOP4 = $E294

;; Lets the user type: blinks the cursor while the keyboard buffer is empty, and prints each key, until RETURN; then
;; reads the line the cursor is on, from the column input started at (<LXSP>) when that is on this row, and returns
;; its first character (<LOOP5>).
;;
;; SHIFT and STOP, RUN, puts "LOAD", RETURN, "RUN", RETURN in the keyboard buffer. The line ends at its last character
;; that is not a space (<INDX>).
;;
;; Out: A = the first character, or RETURN for an empty line
LOOP3 = $E297

LOOP3_1 = $E2B0

LOOP3_2 = $E2BD

LOOP3_3 = $E2C8

LOOP3_4 = $E2D1

LOOP3_5 = $E2DA

;; Reads a character from the screen: the next one of the line <CRSW> says is being read, or when none is, the first
;; of a line the user types (<LOOP3>).
;;
;; Each screen code becomes the PET's ASCII again, keeping reversed characters inside quotes and turning screen code
;; $5E back into pi. After the line's last character it returns RETURN, printing one too when the output device is not
;; the screen.
;;
;; Out: A = the character
;; Keeps: X, Y
LOOP5 = $E2FA

LOOP5_1 = $E303

LOOP5_2 = $E313

LOOP5_3 = $E319

LOOP5_4 = $E31D

LOOP5_5 = $E327

LOOP5_6 = $E338

LOOP5_7 = $E33A

LOOP5_8 = $E348

;; Toggles quote mode when the character is a quotation mark.
;;
;; In: A = the character
;; Keeps: A, X, Y
QTSWC = $E349

QTSWC_1 = $E355

;; Prints a character from the shifted half of the PET's ASCII, $A0-$FE, with bit 7 cleared: setting bit 6 makes it its
;; screen code.
;;
;; Puts the screen code at the cursor, reversed while reverse is on, and moves the cursor right, joining the next row
;; onto the line, or starting a new line or scrolling, as the line fills. Inserts pending count down. It ends through
;; <LOOP2>, so the caller has pushed A, X and Y as <PRT> does.
;;
;; In: A = the character, bit 7 cleared
;; Entry: NXT3 = A is the screen code, NC3 = prints it reversed whatever reverse is
NXT33 = $E356

NXT3 = $E358

NC3 = $E35D

NXT33_1 = $E35F

NXT33_2 = $E365

NXT33_3 = $E383

;; The end of <PRT>: restores Y and X from the stack, leaves quote mode while inserts are pending, pulls the
;; character back into A, and enables interrupts.
;;
;; Out: A = the character printed
LOOP2 = $E38A

LOOP2_1 = $E392

;; Makes the row two below the given one start a logical line, unless it is past the bottom.
;;
;; In: X = the row
;; Keeps: X, Y
JSTSX = $E397

JSTSX_1 = $E3A3

;; Joins the row below onto the cursor's line (<JSTS2>), then ends <PRT>.
JTS2 = $E3A4

;; Scrolls the screen up a row and moves the cursor up with it, then joins the row below onto the cursor's line.
;;
;; Entry: JSTS2 = joins the row after the cursor's onto its line, without scrolling
;; Uses: A, X, Y
SCRL = $E3AA

JSTS2 = $E3B1

;; Moves the cursor to the end of the logical line above, for a cursor left or DEL in the line's first column.
;;
;; On the top row it leaves the cursor in column 0 and ends <PRT> (<LOOP2>), dropping its caller.
;;
;; Out: Y = the new column
;; Uses: A, X
BKLN = $E3C4

BKLN_1 = $E3D0

BKLN_2 = $E3DB

;; Prints a character on the screen at the cursor, acting on the cursor and editing keys.
;;
;; RETURN starts a new line and ends reverse, quote and insert modes; DEL, INST, the cursor keys, HOME, CLR and
;; reverse on and off do their work, except in quote mode or while inserts are pending, when they print as reversed
;; characters. Two keys differ: DEL deletes in quote mode too, printing reversed only while inserts are pending, and
;; INST inserts while inserts are pending, printing reversed only in quote mode. A quotation mark toggles quote mode.
;; The kernal's <Kernal1:BSOUT> calls it for the screen.
;;
;; In: A = the character
;; Keeps: A, X, Y
PRT = $E3EA

PRT_1 = $E3FF

PRT_2 = $E406

PRT_3 = $E412

PRT_4 = $E419

PRT_5 = $E428

PRT_6 = $E433

PRT_7 = $E439

PRT_8 = $E440

PRT_9 = $E447

PRT_10 = $E44E

PRT_11 = $E45F

PRT_12 = $E461

PRT_13 = $E464

PRT_14 = $E476

;; Prints a character from $80-$FF, the shifted keys: their graphics, and shifted RETURN, INST, cursor up and left, CLR
;; and reverse off. The rest of <PRT>.
;;
;; In: A = the character, Y = <PNTR>
NXTX = $E48F

NXTX_1 = $E497

NXTX_2 = $E49E

NXTX_3 = $E4A5

NXTX_4 = $E4B9

NXTX_5 = $E4C0

NXTX_6 = $E4C2

NXTX_7 = $E4D5

NXTX_8 = $E4D9

NXTX_9 = $E4DE

NXTX_10 = $E4EE

NXTX_11 = $E4FE

NXTX_12 = $E50E

NXTX_13 = $E517

NXTX_14 = $E526

NXTX_15 = $E52D

;; Moves the cursor down to the next logical line, keeping its column, scrolling when it is on the last one; RETURN
;; (<NXT1>) clears the column first.
;;
;; The SEC before its shift of <LXSP> does nothing: the shift always clears bit 7.
;;
;; Uses: A, X, Y
NXLN = $E530

NXLN_1 = $E536

NXLN_2 = $E53E

;; Ends the line for RETURN: leaves insert, reverse and quote modes and moves the cursor to the start of the next
;; line, then ends <PRT>.
NXT1 = $E548

;; Scrolls the screen up a logical line, one or two rows, with the screen blanked while the text moves, and moves the
;; links in <LDTB1> up with it.
;;
;; While RVS is held, the key the last scan's row reads as $FE, it waits about half a second after each scroll, and
;; empties the keyboard buffer.
;;
;; Out: X = <TBLX>, moved up with the text
;; Uses: A, Y, SAL
SCROL = $E559

SCROL_1 = $E56D

SCROL_2 = $E574

SCROL_3 = $E58D

SCROL_4 = $E599

SCROL_5 = $E59D

SCROL_6 = $E5A9

SCROL_7 = $E5CA

SCROL_8 = $E5CD

SCROL_9 = $E5D8

;; Sets <PNT> and <LNMX> for the cursor's row, and brings <PNTR> back inside one row's width when it is past it.
;;
;; Out: X = <TBLX>
;; Uses: A
STUPT = $E5DB

STUPT_1 = $E5FA

STUPT_2 = $E604

;; Opens a blank row below the cursor's line for an insert that runs off its end: moves the rows below down one,
;; links the new row onto the line, and blanks it, with the screen blanked while the text moves. Near the bottom it
;; scrolls instead (<SCRL>).
;;
;; Uses: A, X, Y, SAL
NEWLN = $E605

NEWLN_1 = $E617

NEWLN_2 = $E619

NEWLN_3 = $E627

NEWLN_4 = $E63B

NEWLN_5 = $E648

NEWLN_6 = $E65D

;; The IRQ entry, where the 6502's IRQ vector points: saves A, X and Y on the stack and goes through <CBINV> for a BRK
;; instruction or <CINV> for an interrupt.
PULS = $E66B

PULS_1 = $E67B

;; Ends an interrupt: restores Y, X and A from the stack and returns from it.
PREND = $E67E

;; The 60 Hz interrupt, from the retrace: counts the jiffy clock (<Kernal1:JUDTIM>), blinks the cursor, runs the cassette
;; motors for the PLAY keys, and scans the keyboard, putting a new key in the keyboard buffer.
;;
;; The motor of a cassette whose PLAY key is down runs, and stops when the key is let go, unless the kernal has the
;; motor (<CAS1>, <CAS2>). Of several keys down, the last the scan finds counts, and only when it changes: holding a key
;; gives it once. When the buffer is full, a new key starts it again from the first place.
KEY = $E685

KEY_1 = $E6A6

KEY_2 = $E6AC

KEY_3 = $E6AD

KEY_4 = $E6B0

KEY_5 = $E6D4

KEY_6 = $E6DB

KEY_7 = $E6DE

KEY_8 = $E6EA

KEY_9 = $E6F4

KEY_10 = $E6F7

KEY_11 = $E701

KEY_12 = $E709

KEY_13 = $E714

KEY_14 = $E72C

KEY_15 = $E739

KEY_16 = $E73C

;; Notes a key the scan found down: SHIFT sets <SHFLAG>, a key that does nothing is skipped, the < key is skipped while
;; PIA 1's CA1 flag is set, and any other key's number goes into <SFDX>.
;;
;; In: X = the key's number, 1-80
;; Keeps: X, Y
KEYCHK = $E73F

KEYCHK_1 = $E74B

KEYCHK_2 = $E758

KEYCHK_END = $E75B

;; The keyboard: the character each key gives, by its number less one. The scan counts the keys down from 80 at row 0's
;; bit 0, so the table starts at row 9's bit 7. A zero is SHIFT, and $FF a key that gives nothing. <KEYCHK> and <KEY>
;; index it from the RTS just before it, since key numbers start at 1.
CHAR = $E75C

;; Stores a screen code at the cursor, waiting for vertical blanking first.
;;
;; In: A = the screen code
;; Out: Y = <PNTR>
;; Keeps: A, X
DSPP = $E7AC

DSPP_1 = $E7AD

;; The low byte of each row's address in video RAM, from the top. <LDTB1> holds the high bytes.
LDTB2 = $E7BC

;; What SHIFT and STOP type: LOAD and RUN, each with RETURN, put in the keyboard buffer.
RUNTB = $E7D5

;; Prints one of the kernal's messages on the screen.
;;
;; In: Y = the message's offset in <Kernal1:MSG1>
;; Out: Y = the offset just past it
;; Uses: A
MSG = $E7DE

;; Inherit: <Kernal1:MSG1>
MSG1 = $F000

;; Inherit: <Kernal1:JUDTIM>
JUDTIM = $FFEA

