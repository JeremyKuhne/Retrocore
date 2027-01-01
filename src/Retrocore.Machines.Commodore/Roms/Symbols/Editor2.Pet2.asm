; rom: $E1DE-$E7FF sha256=a9599d6f25c711d9596b7399c1d34099e8b975fef40c36f08eebe62d7aa57160
; data: $E6F8-$E769
; data: $E7FF-$E7FF
; location: PIA1_CRA, PIA1_CRB, PIA1_PA, PIA1_PB
; location: PIA2_CRA, PIA2_CRB, PIA2_PB, SCREEN
; location: VIA_DDRB, VIA_IER, VIA_IFR, VIA_ORB
; location: VIA_PCR, VIA_T1CH
;; The names of the PET's screen editor of BASIC 2, $E1DE-$E7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../PetEquates.asm"

;; No device took a byte from the IEEE-488 bus in time.
ST_WRITE_TIMEOUT = 1

;; A header for a program, whose data block follows.
TAPE_PROGRAM = 1

;; No device put a byte on the IEEE-488 bus in time.
ST_READ_TIMEOUT = 2

;; A block of a data file.
TAPE_DATA = 2

;; A header for a data file, whose blocks follow.
TAPE_DATA_HEADER = 4

;; A header that marks the end of the tape.
TAPE_END_OF_TAPE = 5

;; The break bit of the status register the interrupt pushed: set for BRK.
STATUS_BREAK = 16

;; BASIC's integer result, two bytes: SYS jumps through it.
LINNUM = 17

;; The start of the BASIC program, two bytes: where LOAD and SAVE begin.
TXTTAB = 40

;; The end of the BASIC program (its variables' start), two bytes: where SAVE stops.
VARTAB = 42

;; The end of the file: EOI on the IEEE-488 bus, or a zero after a tape file's data.
ST_EOI = 64

;; The places in the keyboard's matrix: 10 rows of 8.
KEY_COUNT = 80

;; BASIC's routine in page zero that rereads the current character of the program text.
CHRGOT = 118

;; The program-text pointer inside CHRGET, two bytes; its high byte is 2 in direct mode.
TXTPTR = 119

;; Added to a key typed with SHIFT.
KEY_SHIFTED = 128

;; No device answered on the IEEE-488 bus.
ST_NOT_PRESENT = 128

;; The jiffy clock TI, three bytes, high byte first: sixtieths of a second since midnight.
CQTIMR = 141

;; The NMI vector, two bytes: BASIC's <READY> after reset.
NMINV = 148

;; The I/O status ST: the ST_ bits of the last operation.
CQSTAT = 150

;; Keyboard row 9 as last read, low bits for keys down: $EF when only STOP is.
STKEY = 155

;; 0 to load, 1 to verify: whether tape and disk data is stored or compared.
VERCK = 157

;; The byte waiting to go out on the IEEE-488 bus.
BSOUR = 165

;; Reading tape, the copies of the block left (2, 1); writing, the pulses left in the leader's group.
PASSES = 189

;; Reading tape, the block's checksum; writing, the leader's groups still to go, counted down until negative.
CHECKSUM = 195

;; The end of the memory a tape block or a SAVE covers, two bytes.
EAL = 201

;; While reading tape, the timing base the pulse lengths are compared with.
TAPE_SPEED = 203

;; The length of the file name at <FNADR>.
FNLEN = 209

;; The current logical file number.
LA = 210

;; The current secondary address, with $60 added once the file is open.
SA = 211

;; The current device: 0 the keyboard, 1-2 a cassette, 3 the screen, 4 up the bus.
FA = 212

;; The address of the current cassette's buffer, <TBUFFR1> or <TBUFFR2>, two bytes.
TAPE1 = 214

;; The address of the file name, two bytes.
FNADR = 218

;; The tape byte being written, or the byte just read.
TAPE_BYTE = 221

;; The copies of a tape block left to read or write; in the monitor, set once an address wraps.
FSBLK = 222

;; The monitor's second address, the last one a command covers, two bytes.
MEMUSS = 253

;; The tape read's error log: the address of each bad byte of a block's first copy, up to 31.
BAD = 256

;; The 6502's stack page.
STACK = 256

;; BASIC's input buffer, where TXTPTR points in direct mode.
BUF = 512

;; The monitor's copy of the program counter's high byte.
MON_PCH = 512

;; The monitor's copy of the status register; SR, AC, XR, YR and SP follow in order.
MON_SR = 514

;; The open files' logical numbers, 10 bytes.
LAT = 593

;; The open files' devices, 10 bytes.
FAT = 603

;; The open files' secondary addresses, 10 bytes.
SAT = 613

;; Cassette 1's buffer, 192 bytes.
TBUFFR1 = 634

;; Cassette 2's buffer, 192 bytes.
TBUFFR2 = 826

;; The monitor's vector for commands it doesn't know, two bytes: <Editor2:ERROPR> normally.
USRCMD = 1018

;; Resets the stack and prints " ERROR", the line number in a program, then READY.
TYPERR = 50039

;; Prints READY. and enters BASIC's direct mode, the main loop.
READY = 50057

;; Clears the variables, relinks the program and enters the main loop, after a direct LOAD.
FINI = 50233

;; Restores DATA and resets the stack, continuing a program after a LOAD from it.
FLOAD = 50576

;; Zero and carry set, as <Kernal2:STOP1> leaves them for the STOP key, end the program with BREAK; zero set and carry clear end it as END does; zero clear returns.
STOP = 51007

;; Frees the string just evaluated: A = its length, INDEX = its address.
FRESTR = 54653

;; Evaluates an expression into a byte in X.
GETBYT = 54904

;; BASIC's cold start: sets up page zero, sizes memory and prints the sign-on message.
INIT = 57622

;; The IRQ vector, two bytes: <Editor2:KEY> normally, a tape handler while the tape runs.
CINV = $90

;; The BRK vector, two bytes: <Kernal2:BRKE>, the monitor.
CBINV = $92

;; The key-table index of the key found down at the last scan, or $FF for none.
LSTX = $97

;; 1 while a SHIFT key is down during a keyboard scan.
SHFLAG = $98

;; The number of keys waiting in <KEYD>.
NDX = $9E

;; Nonzero while the screen prints reversed characters.
RVS = $9F

;; The column just past the last nonblank character of the logical line being read.
INDX = $A1

;; The row where the current INPUT began, or negative when none did.
INPUT_ROW = $A3

;; The column where the current INPUT began, just past its prompt.
INPUT_COLUMN = $A4

;; The key-table index of the key the current scan found down, or $FF.
SFDX = $A6

;; Zero while the cursor blinks, that is, while no key is waiting.
BLNSW = $A7

;; Jiffies until the cursor next blinks.
BLNCT = $A8

;; The character under the cursor, as it is when not reversed by the blink.
GDBLN = $A9

;; Nonzero while the blink has the cursor's character reversed.
BLNON = $AA

;; Nonzero while input comes from the line on the screen instead of the keyboard.
CRSW = $AC

;; The output device: 3 the screen, 1-2 a cassette, 4 up the bus.
DFLTO = $B0

;; The address of the cursor's line in video RAM, two bytes.
PNT = $C4

;; The cursor's column in its logical line, 0-79.
PNTR = $C6

;; A pointer, two bytes: the byte the tape reads or writes, or the source when scrolling.
SAL = $C7

;; Bit 0 set inside quotes, where cursor keys print as reversed characters.
QTSW = $CD

;; The last column of the cursor's logical line: 39, or 79 for a line of two rows.
LNMX = $D5

;; The cursor's row, 0-24: the first row of its logical line.
TBLX = $D8

;; The character being printed or read; reading tape, a bit's first pulse; writing, the checksum.
CHAR_TEMP = $D9

;; The number of characters INST has made room for that are still to be typed.
INSRT = $DC

;; The screen line link table, 25 bytes: each row's video RAM page, bit 7 clear for a row continuing the row above.
LDTB1 = $E0

;; Nonzero while the kernal runs cassette 1's motor, so the keys don't stop it.
CAS1 = $F9

;; Nonzero while the kernal runs cassette 2's motor, so the keys don't stop it.
CAS2 = $FA

;; The start address of a load or save, or the monitor's current address, two bytes.
STAL = $FB

;; The high digit of the hexadecimal byte the monitor is reading.
HEX_TEMP = $0100

;; The keyboard buffer, 10 keys.
KEYD = $026F

;; Sets up the I/O chips, the editor's page zero and the screen, at reset.
;;
;; It clears page zero from <CQTIMR> to <CAS2>, points <CINV> at <KEY>, makes the screen the output device,
;; sets each chip's port directions and lines (the keyboard row select and the bus outputs, the motors off, the
;; retrace interrupt on, the uppercase and graphics characters), then clears the screen.
;; Uses: A, X, Y
CINT = $E1DE

CINT_1 = $E1E7

;; Clears the screen: links every row as a line of its own, fills video RAM with spaces and homes the cursor.
;; Uses: A, X, Y
CLSR = $E229

CLSR_1 = $E22D

CLSR_2 = $E23B

CLSR_3 = $E23C

CLSR_4 = $E248

;; Moves the cursor to the top left of the screen.
;; Uses: A, X, Y
NXTD = $E257

;; Points <PNT> at the cursor's line and sets <LNMX> for its length, 40 or 80 columns.
;;
;; A column past the first row's end is moved back by 40, whatever the line's length; a caller that keeps the column
;; in a second row saves <PNTR> around the call, as <JSTS2> does.
;; In: TBLX = the line's first row
;; Uses: A, X
STUPT = $E25D

STUPT_1 = $E27A

STUPT_2 = $E284

;; Takes the first key from the keyboard buffer, moving the others up.
;; Out: A = the key
;; Uses: X, Y
LP2 = $E285

LP2_1 = $E28A

;; Echoes a key typed and waits for the next, while a line is typed.
;;
;; The cursor blinks while the buffer is empty. Shifted RUN types <RUNTB>; RETURN ends the line: the logical
;; line the cursor is on is then read from its first column, or from where the INPUT began when that was on this
;; line, up to its last nonblank character.
LOOP4 = $E29A

;; Waits for a key while a line is typed, then as <LOOP4>.
LOOP3 = $E29D

LOOP3_1 = $E2B1

LOOP3_2 = $E2BD

LOOP3_3 = $E2C8

LOOP3_4 = $E2D0

LOOP3_5 = $E2D9

;; Reads a character from the screen for the kernal's BASIN.
;;
;; Reading from the keyboard, it waits for a line (<LOOP3>) first. It reads the cursor's logical line from
;; video RAM, turning each screen code back into the character code that prints it (reversed characters inside
;; quotes giving the cursor keys), and ends with a carriage return.
;; Out: A = the character
;; Keeps: X, Y
LOOP5 = $E2F4

LOOP5_1 = $E2FC

LOOP5_2 = $E30C

LOOP5_3 = $E312

LOOP5_4 = $E316

LOOP5_5 = $E31F

LOOP5_6 = $E32E

LOOP5_7 = $E330

LOOP5_8 = $E33E

;; Turns quote mode on or off for a quotation mark.
;; In: A = the character
;; Out: A = the character, QTSW = toggled for a quotation mark
QTSWC = $E33F

QTSWC_1 = $E34B

;; Prints a shifted character (bit 6 added), then as <NXT3>.
;; In: A = the screen code
NXT33 = $E34C

;; Prints a screen code at the cursor, reversed while <RVS> is on, and moves the cursor right.
;;
;; Running off the end of the logical line's first row makes the line two rows long, scrolling first at the
;; bottom; off the second, it goes to the next line. Then it returns from <PRT>.
;; In: A = the screen code
NXT3 = $E34E

;; Prints a screen code reversed at the cursor.
;; Inherit: <NXT3> In
NC3 = $E352

NC3_1 = $E354

NC3_2 = $E35A

NC3_3 = $E377

;; Ends <PRT>: pulls Y, X and A, which it pushed, ends quote mode when inserts are pending, and enables
;; interrupts.
LOOP2 = $E37E

LOOP2_1 = $E386

;; Marks the row two below a row as starting a logical line, when there is one.
;; In: X = the row
;; Uses: A
JSTSX = $E38B

JSTSX_1 = $E395

;; Makes the cursor's line two rows long and ends <PRT>, for <NXT3> running off a line's first row.
JTS2 = $E396

;; Scrolls the screen up, then makes the cursor's line (now a row higher) two rows long.
SCRL = $E39C

;; Makes a logical line two rows long: links the row below it, and starts a line at the row after.
;; In: X = the line's row
;; Uses: A, X
JSTS2 = $E3A3

;; Moves the cursor back to the last column of the logical line above, for DEL and cursor left at a line's start.
;;
;; On the top row it leaves the cursor in column 0 and returns from <PRT>.
;; Uses: A, X, Y
BKLN = $E3B4

BKLN_1 = $E3C0

BKLN_2 = $E3C9

;; Prints a character on the screen at the cursor: the kernal's BSOUT for the screen.
;;
;; Printable characters are stored as their screen codes. RETURN (or shifted RETURN) moves to the next line and
;; ends quote mode, inserts and reversing. The cursor keys, HOME, CLR, RVS, DEL and INST do their jobs, except in
;; quote mode or while inserts are pending, where they print as reversed characters instead. Two keys differ: DEL
;; deletes in quote mode too, printing reversed only while inserts are pending, and INST inserts while inserts are
;; pending, printing reversed only in quote mode.
;; In: A = the character
;; Keeps: A, X, Y
PRT = $E3D8

PRT_1 = $E3EC

PRT_2 = $E3F3

PRT_3 = $E3FF

PRT_4 = $E406

PRT_5 = $E415

PRT_6 = $E420

PRT_7 = $E426

PRT_8 = $E42D

PRT_9 = $E433

PRT_10 = $E43A

PRT_11 = $E44B

PRT_12 = $E44D

PRT_13 = $E450

;; Inherit: <LOOP2>
JPL3 = $E462

;; Inherit: <PRT>
;; Prints a character with bit 7 set: the shifted characters, cursor up and left, CLR, RVS off and INST.
NXTX = $E47A

NXTX_1 = $E482

NXTX_2 = $E489

NXTX_3 = $E490

NXTX_4 = $E4A4

NXTX_5 = $E4AB

NXTX_6 = $E4AD

NXTX_7 = $E4C0

NXTX_8 = $E4C4

NXTX_9 = $E4C9

NXTX_10 = $E4D9

NXTX_11 = $E4E8

NXTX_12 = $E4F8

NXTX_13 = $E500

NXTX_14 = $E50F

NXTX_15 = $E516

;; Moves the cursor down to the next logical line, scrolling at the bottom, and clears <INPUT_ROW>'s top bit.
;; Uses: A, X, Y
NXLN = $E519

NXLN_1 = $E51E

NXLN_2 = $E526

;; Prints RETURN: ends quote mode, inserts and reversing, and moves to the start of the next line.
NXT1 = $E52F

;; Scrolls the screen up by the top logical line, one row or two, and clears the rows it opens at the bottom.
;;
;; The screen is blanked while video RAM moves. With RVS down (the only key down in row 9), it then waits about
;; half a second and empties the keyboard buffer, so holding RVS slows a listing.
;; Out: X = TBLX
;; Uses: A, Y
SCROL = $E53F

SCROL_1 = $E552

SCROL_2 = $E559

SCROL_3 = $E572

SCROL_4 = $E57E

SCROL_5 = $E582

SCROL_6 = $E58C

SCROL_7 = $E5AA

SCROL_8 = $E5AD

SCROL_9 = $E5B7

;; Opens a row below the cursor's line, for INST when the line is full, moving the rows below down one.
;;
;; The row becomes the line's second row. On the last rows it scrolls instead.
;; Uses: A, X, Y
NEWLN = $E5BA

NEWLN_1 = $E5CC

NEWLN_2 = $E5CE

NEWLN_3 = $E5DA

NEWLN_4 = $E5ED

NEWLN_5 = $E5FA

NEWLN_6 = $E60D

;; Takes the IRQ and BRK: pushes A, X and Y, then goes through <CBINV> for BRK or <CINV> for an interrupt.
PULS = $E61B

PULS_1 = $E62B

;; Handles the retrace interrupt, sixty times a second.
;;
;; It updates the jiffy clock (<JUDTIM>), blinks the cursor every 20 jiffies while <BLNSW> is zero, starts each
;; cassette's motor while its PLAY key is down (unless the kernal runs it), and scans the keyboard: a key found
;; down that wasn't at the last scan goes into <KEYD>, shifted with SHIFT. A key held down doesn't repeat.
KEY = $E62E

KEY_1 = $E649

KEY_2 = $E64D

KEY_3 = $E66E

KEY_4 = $E674

KEY_5 = $E677

KEY_6 = $E682

KEY_7 = $E68B

KEY_8 = $E68E

KEY_9 = $E698

KEY_10 = $E6A7

KEY_11 = $E6B4

KEY_12 = $E6B6

KEY_13 = $E6B7

KEY_14 = $E6C2

KEY_15 = $E6D6

KEY_16 = $E6E2

;; Ends an interrupt: pulls Y, X and A, which <PULS> pushed, and returns.
PREND = $E6E4

;; Stores a screen code at the cursor, waiting for the retrace so the 2001's screen doesn't flicker.
;; In: A = the screen code
;; Keeps: A, X
DSPP = $E6EA

DSPP_1 = $E6EB

;; The keyboard's matrix, from the last place scanned to the first: each row from column 7 (PB7) down to column 0
;; (PB0), from row 9 up to row 0. <KEY> counts an index down from <KEY_COUNT> as it scans, and reads the
;; key at the index less one, so the table's first byte is index 1. A key typed with SHIFT gets <KEY_SHIFTED> added.
CHAR = $E6F8

;; The low byte of each screen row's address in video RAM; <LDTB1> holds the high bytes.
LDTB2 = $E748

;; What SHIFT and RUN type: LOAD, then RUN, each with RETURN.
RUNTB = $E761

RUN_TEXT_END = $E76A

;; Prints <STAL> as four hexadecimal digits.
;; Uses: A, X
WROA = $E76A

;; Prints a byte as two hexadecimal digits.
;; In: A = the byte
;; Uses: A, X
WROB = $E775

;; Prints two characters: the one in X, then the one in A.
;; In: A = the second, X = the first
;; Keeps: A
WRTWO = $E784

;; Turns a number from 0 to 15 into its hexadecimal digit.
;; In: A = the number
;; Out: A = the digit
ASCII = $E78D

ASCII_1 = $E794

;; Swaps <STAL> with <MEMUSS>.
;; Uses: A, X
T2T2 = $E797

T2T2_1 = $E799

;; Reads a hexadecimal address typed, four digits, into <STAL>.
;; Out: carry = set when read
;; Uses: A
RDOA = $E7A7

RDOA_1 = $E7AE

RDOA_2 = $E7B5

;; Reads a hexadecimal byte typed: two digits, or a space and one digit; two spaces read nothing.
;; Out: A = the byte, carry = set when read
;; Uses: A
RDOB = $E7B6

RDOB_1 = $E7CB

RDOB_2 = $E7D8

;; Turns a hexadecimal digit into its value.
;; In: A = the digit
;; Out: A = its value
HEXIT = $E7E0

HEXIT_1 = $E7EA

;; Reads a character typed for the monitor; RETURN ends the command, back to the prompt.
;; Out: A = the character
RDOC = $E7EB

;; Prints "?" and returns to the monitor's prompt, for a command it couldn't read.
ERROPR = $E7F7

;; Inherit: <Kernal2:MON_RESUME>
MON_RESUME = $FD54

;; Inherit: <Kernal2:STRT>
STRT = $FD56

;; Inherit: <Kernal2:CQINCH>
CQINCH = $FFCF

;; Inherit: <Kernal2:OUTCH>
OUTCH = $FFD2

;; Inherit: <Kernal2:JUDTIM>
JUDTIM = $FFEA

