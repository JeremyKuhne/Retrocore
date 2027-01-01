; rom: $E000-$E7FF sha256=d3b7b8fd3405055df62b265e01141464532fd0500b907bb9b9164740b2210bac
; data: $E535-$E535
; data: $E5D0-$E5FF
; data: $E60B-$E7FF
; location: PIA1_CRA, PIA1_CRB, PIA1_PA, PIA1_PB
; location: PIA2_CRA, PIA2_CRB, PIA2_PB, SCREEN
; location: VIA_DDRB, VIA_IER, VIA_IFR, VIA_ORB
; location: VIA_PCR, VIA_T1CH
;; The names of the PET's screen editor of BASIC 4, for the business keyboard, $E000-$E7FF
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

;; In the business keyboard's <CHAR>, added to a key that SHIFT doesn't change.
KEY_FIXED = 128

;; Added to a key typed with SHIFT.
KEY_SHIFTED = 128

;; No device answered on the IEEE-488 bus.
ST_NOT_PRESENT = 128

;; The jiffy clock TI, three bytes, high byte first: sixtieths of a second since midnight.
CQTIMR = 141

;; The NMI vector, two bytes: BASIC's `READY` after reset.
NMINV = 148

;; The I/O status ST: the ST_ bits of the last operation.
CQSTAT = 150

;; The byte that makes the chip's checksum $E0, its page: the sum of its bytes, adding each carry back in.
CHECKSUM_BYTE = 152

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

;; The copies of a tape block left to read or write.
FSBLK = 222

;; The start address of a load or save, two bytes.
STAL = 251

;; The tape read's error log: the address of each bad byte of a block's first copy, up to 31.
BAD = 256

;; The 6502's stack page.
STACK = 256

;; BASIC's input buffer, where TXTPTR points in direct mode.
BUF = 512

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

;; The monitor's vector for commands it doesn't know, two bytes: BASIC's `ERROPR` normally.
USRCMD = 1018

;; With bit 7 set, the IEEE-488 handshake waits for a slow device until STOP instead of timing out.
BOB = 1020

;; The IRQ vector, two bytes: <Editor4:KEY> normally, a tape handler while the tape runs.
CINV = $90

;; The BRK vector, two bytes: the monitor's `BRKE`, in BASIC's ROM.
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

;; The input device: 0 the keyboard, 1-2 a cassette, 3 the screen, 4 up the bus.
DFLTN = $AF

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

;; The keyboard buffer, 10 keys.
KEYD = $026F

;; The business editor's work byte in cassette 2's buffer: a column while it finds a tab stop.
TAB_COLUMN = $033A

;; The business editor's work byte in cassette 2's buffer: a column's bit in its byte of <TAB_STOPS>.
TAB_BIT = $033E

;; The business editor's tab stops, 10 bytes: a bit for each of 80 columns, column 0 in bit 0 of the first.
TAB_STOPS = $03EE

;; The business editor's REPEAT flag: 3 once a scan finds REPEAT down, shifted right as it is tested.
REPEAT_KEY = $03F8

;; The business editor's jiffies since a held key last repeated.
REPEAT_COUNT = $03F9

;; Sets up the I/O chips, the editor's page zero and the screen, at reset.
;;
;; It clears page zero from <CQTIMR> to <CAS2>, points <CINV> at <KEY>, makes the screen the output device,
;; sets each chip's port directions and lines (the keyboard row select and the bus outputs, the motors off, the
;; retrace interrupt on, the character set), then clears the screen. The graphics editor picks the uppercase and
;; graphics characters, the business editor the set with lowercase, and clears the tab stops.
;; Uses: A, X, Y
CINT = $E000

CINT_1 = $E009

;; Clears the screen: links every row as a line of its own, fills video RAM with spaces and homes the cursor.
;; Uses: A, X, Y
CLSR = $E04B

CLSR_1 = $E04F

CLSR_2 = $E05D

CLSR_3 = $E05E

CLSR_4 = $E06A

;; Moves the cursor to the top left of the screen.
;; Uses: A, X, Y
NXTD = $E079

;; Points <PNT> at the cursor's line and sets <LNMX> for its length, 40 or 80 columns.
;;
;; A column past the first row's end is moved back by 40, whatever the line's length; a caller that keeps the column
;; in a second row saves <PNTR> around the call, as <JSTS2> does.
;; In: TBLX = the line's first row
;; Uses: A, X
STUPT = $E07F

STUPT_1 = $E09C

STUPT_2 = $E0A6

;; Takes the first key from the keyboard buffer, moving the others up.
;; Out: A = the key
;; Uses: X, Y
LP2 = $E0A7

LP2_1 = $E0AC

;; Echoes a key typed and waits for the next, while a line is typed.
;;
;; The cursor blinks while the buffer is empty. Shifted RUN types <RUNTB>; RETURN ends the line: the logical
;; line the cursor is on is then read from its first column, or from where the INPUT began when that was on this
;; line, up to its last nonblank character.
LOOP4 = $E0BC

;; Waits for a key while a line is typed, then as <LOOP4>.
LOOP3 = $E0BF

LOOP3_1 = $E0D3

LOOP3_2 = $E0DF

LOOP3_3 = $E0EA

LOOP3_4 = $E0F2

LOOP3_5 = $E0FB

;; Reads a character from the screen for the kernal's BASIN.
;;
;; Reading from the keyboard, it waits for a line (<LOOP3>) first. It reads the cursor's logical line from
;; video RAM, turning each screen code back into the character code that prints it (reversed characters inside
;; quotes giving the cursor keys), and ends with a carriage return, which it also prints, moving the cursor to
;; the next line, when the output goes elsewhere or the input comes from the screen as a file.
;; Out: A = the character
;; Keeps: X, Y
LOOP5 = $E116

LOOP5_1 = $E11E

LOOP5_2 = $E12E

LOOP5_3 = $E134

LOOP5_4 = $E138

LOOP5_5 = $E141

LOOP5_6 = $E153

LOOP5_7 = $E156

LOOP5_8 = $E158

LOOP5_9 = $E166

;; Turns quote mode on or off for a quotation mark.
;; In: A = the character
;; Out: A = the character, QTSW = toggled for a quotation mark
QTSWC = $E167

QTSWC_1 = $E173

;; Prints a shifted character (bit 6 added), then as <NXT3>.
;; In: A = the screen code
NXT33 = $E174

;; Prints a screen code at the cursor, reversed while <RVS> is on, and moves the cursor right.
;;
;; Running off the end of the logical line's first row makes the line two rows long, scrolling first at the
;; bottom; off the second, it goes to the next line. Then it returns from <PRT>.
;; In: A = the screen code
NXT3 = $E176

;; Prints a screen code reversed at the cursor.
;; Inherit: <NXT3> In
NC3 = $E17A

NC3_1 = $E17C

NC3_2 = $E182

NC3_3 = $E19F

;; Ends <PRT>: pulls Y, X and A, which it pushed, ends quote mode when inserts are pending, and enables
;; interrupts.
LOOP2 = $E1A6

LOOP2_1 = $E1AE

;; Marks the row two below a row as starting a logical line, when there is one.
;; In: X = the row
;; Uses: A
JSTSX = $E1B3

JSTSX_1 = $E1BD

;; Makes the cursor's line two rows long and ends <PRT>, for <NXT3> running off a line's first row.
JTS2 = $E1BE

;; Scrolls the screen up, then makes the cursor's line (now a row higher) two rows long.
;;
;; The row where the current INPUT began moves up with the screen.
SCRL = $E1C4

;; Makes a logical line two rows long: links the row below it, and starts a line at the row after.
;; In: X = the line's row
;; Uses: A, X
JSTS2 = $E1CD

;; Moves the cursor back to the last column of the logical line above, for DEL and cursor left at a line's start.
;;
;; On the top row it leaves the cursor in column 0 and returns from <PRT>.
;; Uses: A, X, Y
BKLN = $E1DE

BKLN_1 = $E1EA

BKLN_2 = $E1F3

;; Prints a character on the screen at the cursor: the kernal's BSOUT for the screen.
;;
;; Printable characters are stored as their screen codes. RETURN (or shifted RETURN) moves to the next line and
;; ends quote mode, inserts and reversing. The cursor keys, HOME, CLR, RVS, DEL and INST do their jobs, except in
;; quote mode or while inserts are pending, where they print as reversed characters instead. Two keys differ: DEL
;; deletes in quote mode too, printing reversed only while inserts are pending, and INST inserts while inserts are
;; pending, printing reversed only in quote mode. The business editor also takes TAB, which moves to the next tab
;; stop, and shifted TAB, which sets or clears one at the cursor.
;; In: A = the character
;; Keeps: A, X, Y
PRT = $E202

PRT_1 = $E216

PRT_2 = $E21D

PRT_3 = $E229

PRT_4 = $E230

PRT_5 = $E23F

PRT_6 = $E24A

PRT_7 = $E250

PRT_8 = $E257

PRT_9 = $E25D

PRT_10 = $E264

PRT_11 = $E275

PRT_12 = $E277

PRT_13 = $E27A

PRT_14 = $E27E

;; Inherit: <LOOP2>
JPL3 = $E28C

;; Inherit: <PRT>
;; Prints a character with bit 7 set: the shifted characters, cursor up and left, CLR, RVS off and INST.
NXTX = $E2A4

NXTX_1 = $E2AC

NXTX_2 = $E2B3

NXTX_3 = $E2BA

NXTX_4 = $E2CE

NXTX_5 = $E2D5

NXTX_6 = $E2D7

NXTX_7 = $E2EA

NXTX_8 = $E2EE

NXTX_9 = $E2F3

NXTX_10 = $E303

NXTX_11 = $E312

NXTX_12 = $E322

NXTX_13 = $E32A

NXTX_14 = $E339

NXTX_15 = $E33D

NXTX_16 = $E340

;; Moves the cursor down to the next logical line, scrolling at the bottom, and clears <INPUT_ROW>'s top bit.
;; Uses: A, X, Y
NXLN = $E343

NXLN_1 = $E348

NXLN_2 = $E350

;; Prints RETURN: ends quote mode, inserts and reversing, and moves to the start of the next line.
NXT1 = $E359

;; Scrolls the screen up by the top logical line, one row or two, and clears the rows it opens at the bottom.
;;
;; PIA 1's CA2 is low while video RAM moves, which blanked the 2001's screen. With the key in row 9, column 0 down
;; and no other in its row (RVS on the graphics keyboard, the left arrow on the business keyboard), it then waits
;; about half a second and empties the keyboard buffer, so holding the key slows a listing.
;; Out: X = TBLX
;; Uses: A, Y
SCROL = $E369

SCROL_1 = $E37B

SCROL_2 = $E382

SCROL_3 = $E39B

SCROL_4 = $E3A7

SCROL_5 = $E3AB

SCROL_6 = $E3B5

SCROL_7 = $E3D2

SCROL_8 = $E3D5

SCROL_9 = $E3DF

;; Opens a row below the cursor's line, for INST when the line is full, moving the rows below down one.
;;
;; The row becomes the line's second row. On the last rows it scrolls instead. It ends by enabling interrupts.
;; Uses: A, X, Y
NEWLN = $E3E2

NEWLN_1 = $E3F3

NEWLN_2 = $E3F5

NEWLN_3 = $E401

NEWLN_4 = $E414

NEWLN_5 = $E421

NEWLN_6 = $E434

;; Takes the IRQ and BRK: pushes A, X and Y, then goes through <CBINV> for BRK or <CINV> for an interrupt.
PULS = $E442

PULS_1 = $E452

;; Handles the retrace interrupt, sixty times a second.
;;
;; It updates the jiffy clock (<UDTIM>), blinks the cursor every 20 jiffies while <BLNSW> is zero, starts each
;; cassette's motor while its PLAY key is down (unless the kernal runs it), and scans the keyboard: a key found
;; down that wasn't at the last scan goes into <KEYD>, shifted with SHIFT. On the graphics keyboard a key held
;; down doesn't repeat. On the business keyboard, a key held with REPEAT goes in again every 4 jiffies, the cursor
;; blinks every 2 while REPEAT is down, and SHIFT turns the digits, ":", ";", ",", "-", "." and "/" into the
;; symbols above them (the digits, ":" and ";" less $10; the others plus $10) and adds bit 7 to the other keys,
;; except those with <KEY_FIXED> in <CHAR>.
KEY = $E455

KEY_1 = $E469

KEY_2 = $E46B

KEY_3 = $E479

KEY_4 = $E47D

KEY_5 = $E49E

KEY_6 = $E4A4

KEY_7 = $E4A7

KEY_8 = $E4B2

KEY_9 = $E4BB

KEY_10 = $E4C3

KEY_11 = $E4CD

KEY_12 = $E4DD

KEY_13 = $E4E9

KEY_14 = $E4EB

KEY_15 = $E4EC

KEY_16 = $E4F7

KEY_17 = $E513

KEY_18 = $E536

KEY_19 = $E538

KEY_20 = $E544

KEY_21 = $E546

;; Prints cursor down, or TAB, for <PRT> on the business keyboard.
;;
;; TAB moves the cursor right to the next tab stop in its logical line, or to the line's last column when there
;; is none. Other characters print nothing.
;; In: A = the character, Y = PNTR
TABKEY = $E549

TABKEY_1 = $E550

TABKEY_2 = $E557

TABKEY_3 = $E56A

TABKEY_4 = $E579

TABKEY_5 = $E584

;; Prints CLR, or shifted TAB, for <NXTX> on the business keyboard.
;;
;; Shifted TAB sets a tab stop at the cursor's column, or clears the one there. Other characters print nothing.
;; In: A = the character less bit 7
SETTAB = $E587

SETTAB_1 = $E58E

SETTAB_2 = $E59E

;; Finds the cursor's column in <TAB_STOPS>.
;; Out: X = the byte, TAB_BIT = the column's bit in it, TAB_COLUMN = the column, Y = PNTR
;; Uses: A
TABPOS = $E5A1

TABPOS_1 = $E5B3

TABPOS_2 = $E5C1

;; Disables the VIA's interrupts and clears the tab stops and REPEAT, for <CINT>.
;;
;; It clears a byte past <TAB_STOPS>: <REPEAT_KEY>.
;; In: A = VIA_IRQ_ALL
;; Uses: A, X
CLRTAB = $E5C2

CLRTAB_1 = $E5C9

;; Ends an interrupt: pulls Y, X and A, which <PULS> pushed, and returns.
PREND = $E600

;; Stores a screen code at the cursor.
;; In: A = the screen code
;; Out: Y = PNTR
;; Keeps: A, X
DSPP = $E606

;; The keyboard's matrix, from the last place scanned to the first: each row from column 7 (PB7) down to column 0
;; (PB0), from row 9 up to row 0. <KEY> counts an index down from <KEY_COUNT> as it scans, and reads the
;; key at the index less one, so the table's first byte is index 1. On the graphics keyboard a key typed with
;; SHIFT gets <KEY_SHIFTED> added; on the business keyboard <KEY> works out the shifted key itself.
CHAR = $E60B

;; The low byte of each screen row's address in video RAM; <LDTB1> holds the high bytes.
LDTB2 = $E65B

;; What SHIFT and RUN type: DLOAD "*" (its abbreviation, D and shifted L), then RUN, each with RETURN.
RUNTB = $E674

;; <CHECKSUM_BYTE>, which makes the chip's checksum come out to its page.
CKSUME = $E67D

RUN_TEXT_END = $E67D

;; Inherit: <Kernal4:UDTIM>
UDTIM = $F768

